import 'package:flutter/material.dart';
import 'package:lionia_mobile/l10n/app_strings.dart';
import 'package:lionia_mobile/models/models.dart';
import 'package:lionia_mobile/state/lionia_state.dart';
import 'package:lionia_mobile/theme/lionia_theme.dart';

class TasksScreen extends StatefulWidget {
  final LioniaState state;
  const TasksScreen({super.key, required this.state});

  @override
  State<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends State<TasksScreen> with SingleTickerProviderStateMixin {
  late final TabController _tabCtrl;
  String _search = '';
  String _freqFilter = 'all';
  String _catFilter = '';

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  void _openTaskEditor([TaskItem? existing]) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _TaskEditorSheet(state: widget.state, existing: existing),
    );
  }

  void _completeTask(TaskItem task, bool completed) {
    try {
      widget.state.setTaskCompleted(task.id, completed);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    }
  }

  Color _prioColor(String prio, LioniaPalette p) {
    switch (prio) {
      case 'high':
        return p.danger;
      case 'low':
        return p.success;
      default:
        return p.warning;
    }
  }

  String _prioLabel(String prio, AppStrings s) {
    switch (prio) {
      case 'high':
        return s.tr('prio_high');
      case 'low':
        return s.tr('prio_low');
      default:
        return s.tr('prio_medium');
    }
  }

  String _freqLabel(String f, AppStrings s) {
    switch (f) {
      case 'weekly':
        return s.tr('freq_weekly');
      case 'monthly':
        return s.tr('freq_monthly');
      case 'annual':
        return s.tr('freq_annual');
      default:
        return s.tr('freq_daily');
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state.strings;
    final p = LioniaPalette.of(widget.state.settings.theme);

    final allCategories = <String>{
      ...s.presetCategories,
      for (final t in widget.state.tasks)
        if (t.category.trim().isNotEmpty) t.category.trim(),
    }.toList();

    final q = _search.trim().toLowerCase();
    final activeList = widget.state.activeTasks;
    final filteredTasks = activeList.where((t) {
      if (_freqFilter != 'all' && t.frequency != _freqFilter) return false;
      if (_catFilter.isNotEmpty && t.category != _catFilter) return false;
      if (q.isNotEmpty &&
          !t.title.toLowerCase().contains(q) &&
          !t.description.toLowerCase().contains(q)) {
        return false;
      }
      return true;
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                s.tr('tasks_header'),
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
              ),
              FilledButton(
                onPressed: () => _openTaskEditor(),
                child: Text(s.tr('add_task')),
              ),
            ],
          ),
        ),
        TabBar(
          controller: _tabCtrl,
          isScrollable: true,
          indicatorColor: p.gold,
          labelColor: p.gold,
          unselectedLabelColor: p.textSecondary,
          tabs: [
            Tab(text: '${s.tr('tab_active')} (${activeList.length})'),
            Tab(text: '${s.tr('tab_completed')} (${widget.state.completions.length})'),
            Tab(text: '${s.tr('tab_expired')} (${widget.state.expirations.length})'),
            Tab(text: '${s.tr('tab_subtasks')} (${widget.state.subtasks.length})'),
          ],
        ),
        Expanded(
          child: TabBarView(
            controller: _tabCtrl,
            children: [
              _buildActiveTab(s, p, allCategories, filteredTasks),
              _buildCompletedTab(s, p),
              _buildExpiredTab(s, p),
              _buildSubtasksTab(s, p),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildActiveTab(
    AppStrings s,
    LioniaPalette p,
    List<String> allCategories,
    List<TaskItem> filteredTasks,
  ) {
    final freqs = [
      ('all', s.tr('filter_all')),
      ('daily', s.tr('freq_daily')),
      ('weekly', s.tr('freq_weekly')),
      ('monthly', s.tr('freq_monthly')),
      ('annual', s.tr('freq_annual')),
    ];

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        TextField(
          onChanged: (v) => setState(() => _search = v),
          decoration: InputDecoration(
            hintText: s.tr('search_tasks'),
            prefixIcon: const Icon(Icons.search),
          ),
        ),
        const SizedBox(height: 10),
        DropdownButtonFormField<String>(
          value: _catFilter,
          decoration: InputDecoration(labelText: s.tr('category_label')),
          items: [
            DropdownMenuItem(value: '', child: Text(s.tr('category_all'))),
            ...allCategories.map((c) => DropdownMenuItem(value: c, child: Text('📁 $c'))),
          ],
          onChanged: (v) => setState(() => _catFilter = v ?? ''),
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: freqs.map((pair) {
              final (key, label) = pair;
              return Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  label: Text(label),
                  selected: _freqFilter == key,
                  onSelected: (_) => setState(() => _freqFilter = key),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 12),
        if (filteredTasks.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: Text(s.tr('no_tasks'), style: TextStyle(color: p.textSecondary)),
              ),
            ),
          )
        else
          ...filteredTasks.map((t) {
            final subs = widget.state.subtasksForTask(t.id);
            final subsDone = subs.where((sub) => sub.completed).length;
            final blockedBySubtasks = widget.state.hasIncompleteSubtasks(t.id);
            final completedNow = widget.state.isTaskCompletedCurrentPeriod(t);
            final prioColor = _prioColor(t.priority, p);

            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(t.icon, style: const TextStyle(fontSize: 24)),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  t.title,
                                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                                ),
                                if (t.description.isNotEmpty)
                                  Text(
                                    t.description,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(fontSize: 12, color: p.textSecondary),
                                  ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: () => _openTaskEditor(t),
                            icon: const Icon(Icons.edit_outlined, size: 20),
                          ),
                          IconButton(
                            onPressed: () => widget.state.deleteTask(t.id),
                            icon: Icon(Icons.delete_outline, size: 20, color: p.danger),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          Chip(
                            label: Text(_prioLabel(t.priority, s), style: TextStyle(color: prioColor, fontSize: 11, fontWeight: FontWeight.w700)),
                          ),
                          Chip(
                            label: Text(_freqLabel(t.frequency, s), style: const TextStyle(fontSize: 11)),
                          ),
                          if (t.category.isNotEmpty)
                            Chip(label: Text('📁 ${t.category}', style: const TextStyle(fontSize: 11))),
                          if (t.streakCount > 0)
                            Chip(
                              label: Text('🔥 ${t.streakCount}', style: TextStyle(color: p.gold, fontWeight: FontWeight.w800, fontSize: 11)),
                            ),
                          if (subs.isNotEmpty)
                            Chip(
                              label: Text('☑ $subsDone/${subs.length}', style: const TextStyle(fontSize: 11)),
                            ),
                          if (t.deadlineAt.isNotEmpty)
                            Chip(
                              label: Text('⏰ ${AppStrings.formatDateTime(t.deadlineAt)}', style: const TextStyle(fontSize: 11)),
                            ),
                        ],
                      ),
                      if (subs.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        ...subs.map((sub) => CheckboxListTile(
                              value: sub.completed,
                              onChanged: (v) => widget.state.setSubtaskCompleted(sub.id, v ?? false),
                              title: Text(
                                sub.title,
                                style: TextStyle(
                                  fontSize: 13,
                                  decoration: sub.completed ? TextDecoration.lineThrough : null,
                                ),
                              ),
                              subtitle: sub.deadlineAt.isNotEmpty
                                  ? Text(AppStrings.formatDateTime(sub.deadlineAt), style: const TextStyle(fontSize: 11))
                                  : null,
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              controlAffinity: ListTileControlAffinity.leading,
                            )),
                      ],
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '+${t.points} pts',
                            style: TextStyle(color: p.gold, fontWeight: FontWeight.w800),
                          ),
                          if (blockedBySubtasks && !completedNow)
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 8),
                                child: Text(
                                  s.tr('mandatory_subtasks_hint'),
                                  textAlign: TextAlign.end,
                                  style: TextStyle(fontSize: 11, color: p.warning),
                                ),
                              ),
                            ),
                          FilledButton(
                            onPressed: (!completedNow && blockedBySubtasks)
                                ? null
                                : () => _completeTask(t, !completedNow),
                            child: Text(completedNow ? s.tr('reopen_btn') : s.tr('complete_btn')),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
      ],
    );
  }

  Widget _buildCompletedTab(AppStrings s, LioniaPalette p) {
    final list = widget.state.completions;
    if (list.isEmpty) {
      return Center(child: Text(s.tr('no_completed'), style: TextStyle(color: p.textSecondary)));
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: list.length,
      itemBuilder: (_, i) {
        final c = list[i];
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Card(
            child: ListTile(
              leading: Text(c.taskIcon, style: const TextStyle(fontSize: 22)),
              title: Text(c.taskTitle, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(AppStrings.formatDateTime(c.completedAt)),
              trailing: Text(
                '+${c.pointsAwarded} pts',
                style: TextStyle(color: p.success, fontWeight: FontWeight.w800),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildExpiredTab(AppStrings s, LioniaPalette p) {
    final list = widget.state.expirations;
    if (list.isEmpty) {
      return Center(child: Text(s.tr('no_expired'), style: TextStyle(color: p.textSecondary)));
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: list.length,
      itemBuilder: (_, i) {
        final e = list[i];
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Card(
            child: ListTile(
              leading: Text(e.taskIcon, style: const TextStyle(fontSize: 22)),
              title: Text(e.taskTitle, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(AppStrings.formatDateTime(e.appliedAt)),
              trailing: Text(
                e.pointsDeducted > 0 ? '-${e.pointsDeducted} pts' : s.tr('status_expired'),
                style: TextStyle(color: p.danger, fontWeight: FontWeight.w800),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildSubtasksTab(AppStrings s, LioniaPalette p) {
    final subs = widget.state.subtasks;
    if (subs.isEmpty) {
      return Center(child: Text(s.tr('no_subtasks'), style: TextStyle(color: p.textSecondary)));
    }
    final taskById = {for (final t in widget.state.tasks) t.id: t};
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: subs.length,
      itemBuilder: (_, i) {
        final sub = subs[i];
        final parent = taskById[sub.taskId];
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Card(
            child: CheckboxListTile(
              value: sub.completed,
              onChanged: (v) => widget.state.setSubtaskCompleted(sub.id, v ?? false),
              title: Text(
                sub.title,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  decoration: sub.completed ? TextDecoration.lineThrough : null,
                ),
              ),
              subtitle: Text(
                '${parent?.icon ?? '📝'} ${parent?.title ?? ''}'
                '${sub.deadlineAt.isNotEmpty ? ' • ${AppStrings.formatDateTime(sub.deadlineAt)}' : ''}',
              ),
              controlAffinity: ListTileControlAffinity.leading,
            ),
          ),
        );
      },
    );
  }
}

class _TaskEditorSheet extends StatefulWidget {
  final LioniaState state;
  final TaskItem? existing;
  const _TaskEditorSheet({required this.state, this.existing});

  @override
  State<_TaskEditorSheet> createState() => _TaskEditorSheetState();
}

class _TaskEditorSheetState extends State<_TaskEditorSheet> with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  late final TextEditingController _titleCtrl;
  late final TextEditingController _descCtrl;
  late final TextEditingController _pointsCtrl;
  late final TextEditingController _latePtsCtrl;
  late final TextEditingController _expirePtsCtrl;
  final _subTitleCtrl = TextEditingController();

  late String _icon;
  late String _frequency;
  late String _priority;
  late String _category;
  late bool _isRecurring;
  late bool _latePenaltyEnabled;
  late bool _expirePenaltyEnabled;
  late List<int> _weekdays;
  late String _deadlineAt;
  late List<SubtaskItem> _subtasks;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this);
    final t = widget.existing;
    _titleCtrl = TextEditingController(text: t?.title ?? '');
    _descCtrl = TextEditingController(text: t?.description ?? '');
    _pointsCtrl = TextEditingController(text: '${t?.points ?? 10}');
    _latePtsCtrl = TextEditingController(text: '${t?.latePenaltyPoints ?? 5}');
    _expirePtsCtrl = TextEditingController(text: '${t?.expirePenaltyPoints ?? 5}');

    _icon = t?.icon ?? kTaskIcons.first;
    _frequency = t?.frequency ?? 'daily';
    _priority = t?.priority ?? 'medium';
    _category = t?.category ?? '';
    _isRecurring = t?.isRecurring ?? false;
    _latePenaltyEnabled = t?.latePenaltyEnabled ?? false;
    _expirePenaltyEnabled = t?.expirePenaltyEnabled ?? false;
    _weekdays = List<int>.from(t?.weekdays ?? const []);
    _deadlineAt = t?.deadlineAt ?? '';
    _subtasks = t != null
        ? List<SubtaskItem>.from(widget.state.subtasksForTask(t.id))
        : <SubtaskItem>[];
  }

  @override
  void dispose() {
    _tabs.dispose();
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _pointsCtrl.dispose();
    _latePtsCtrl.dispose();
    _expirePtsCtrl.dispose();
    _subTitleCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDeadline() async {
    final now = DateTime.now();
    final initial = LioniaState.parseIsoDateTime(_deadlineAt) ?? now;
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (!mounted) return;
    final t = time ?? const TimeOfDay(hour: 23, minute: 59);
    final dt = DateTime(date.year, date.month, date.day, t.hour, t.minute);
    setState(() => _deadlineAt = LioniaState.isoDateTimeStr(dt));
  }

  Future<void> _addSubtask() async {
    final title = _subTitleCtrl.text.trim();
    if (title.isEmpty) return;
    setState(() {
      _subtasks.add(SubtaskItem(
        id: '${DateTime.now().microsecondsSinceEpoch}-${_subtasks.length}',
        taskId: widget.existing?.id ?? '',
        title: title,
      ));
      _subTitleCtrl.clear();
    });
  }

  void _save() {
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) return;
    final pts = int.tryParse(_pointsCtrl.text.trim()) ?? 10;
    final latePts = int.tryParse(_latePtsCtrl.text.trim()) ?? 0;
    final expPts = int.tryParse(_expirePtsCtrl.text.trim()) ?? 0;

    if (widget.existing == null) {
      widget.state.createTask(
        title: title,
        description: _descCtrl.text,
        frequency: _frequency,
        priority: _priority,
        icon: _icon,
        points: pts,
        latePenaltyEnabled: _latePenaltyEnabled,
        latePenaltyPoints: latePts,
        expirePenaltyEnabled: _expirePenaltyEnabled,
        expirePenaltyPoints: expPts,
        deadlineAt: _deadlineAt,
        isRecurring: _isRecurring,
        category: _category,
        weekdays: _weekdays,
        initialSubtasks: _subtasks
            .map((s) => (title: s.title, deadlineAt: s.deadlineAt))
            .toList(),
      );
    } else {
      widget.state.updateTask(
        widget.existing!.copyWith(
          title: title,
          description: _descCtrl.text.trim(),
          frequency: _frequency,
          priority: _priority,
          icon: _icon,
          points: pts,
          latePenaltyEnabled: _latePenaltyEnabled,
          latePenaltyPoints: latePts,
          expirePenaltyEnabled: _expirePenaltyEnabled,
          expirePenaltyPoints: expPts,
          deadlineAt: _deadlineAt,
          isRecurring: _isRecurring,
          category: _category,
          weekdays: _weekdays,
        ),
        replaceSubtasks: _subtasks,
      );
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state.strings;
    final p = LioniaPalette.of(widget.state.settings.theme);
    final categories = <String>{
      ...s.presetCategories,
      if (_category.isNotEmpty) _category,
    }.toList();

    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.85,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  widget.existing == null ? s.tr('add_task') : s.tr('edit_task'),
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
                FilledButton(onPressed: _save, child: Text(s.tr('save_btn'))),
              ],
            ),
          ),
          TabBar(
            controller: _tabs,
            indicatorColor: p.gold,
            labelColor: p.gold,
            unselectedLabelColor: p.textSecondary,
            tabs: [
              Tab(text: s.tr('tab_general')),
              Tab(text: s.tr('tab_penalties')),
              Tab(text: s.tr('tab_subtasks')),
            ],
          ),
          Expanded(
            child: TabBarView(
              controller: _tabs,
              children: [
                ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: kTaskIcons
                          .map((ico) => ChoiceChip(
                                label: Text(ico, style: const TextStyle(fontSize: 18)),
                                selected: _icon == ico,
                                onSelected: (_) => setState(() => _icon = ico),
                              ))
                          .toList(),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _titleCtrl,
                      decoration: InputDecoration(labelText: s.tr('title_label')),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _descCtrl,
                      maxLines: 2,
                      decoration: InputDecoration(labelText: s.tr('desc_label')),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            value: _frequency,
                            decoration: InputDecoration(labelText: s.tr('freq_label')),
                            items: [
                              DropdownMenuItem(value: 'daily', child: Text(s.tr('freq_daily'))),
                              DropdownMenuItem(value: 'weekly', child: Text(s.tr('freq_weekly'))),
                              DropdownMenuItem(value: 'monthly', child: Text(s.tr('freq_monthly'))),
                              DropdownMenuItem(value: 'annual', child: Text(s.tr('freq_annual'))),
                            ],
                            onChanged: (v) => setState(() => _frequency = v ?? 'daily'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            value: _priority,
                            decoration: InputDecoration(labelText: s.tr('prio_label')),
                            items: [
                              DropdownMenuItem(value: 'low', child: Text(s.tr('prio_low'))),
                              DropdownMenuItem(value: 'medium', child: Text(s.tr('prio_medium'))),
                              DropdownMenuItem(value: 'high', child: Text(s.tr('prio_high'))),
                            ],
                            onChanged: (v) => setState(() => _priority = v ?? 'medium'),
                          ),
                        ),
                      ],
                    ),
                    if (_frequency == 'weekly') ...[
                      const SizedBox(height: 12),
                      Text(s.tr('weekdays_label'), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        children: List.generate(7, (idx) {
                          final wd = idx + 1;
                          final selected = _weekdays.contains(wd);
                          return FilterChip(
                            label: Text(s.weekdayShortLabels[idx]),
                            selected: selected,
                            onSelected: (v) => setState(() {
                              if (v) {
                                _weekdays.add(wd);
                              } else {
                                _weekdays.remove(wd);
                              }
                            }),
                          );
                        }),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _pointsCtrl,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(labelText: s.tr('points_label')),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            value: _category,
                            decoration: InputDecoration(labelText: s.tr('category_label')),
                            items: [
                              DropdownMenuItem(value: '', child: Text(s.tr('category_none'))),
                              ...categories.map((c) => DropdownMenuItem(value: c, child: Text('📁 $c'))),
                            ],
                            onChanged: (v) => setState(() => _category = v ?? ''),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(s.tr('deadline_label')),
                      subtitle: Text(
                        _deadlineAt.isEmpty ? '-' : AppStrings.formatDateTime(_deadlineAt),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (_deadlineAt.isNotEmpty)
                            IconButton(
                              onPressed: () => setState(() => _deadlineAt = ''),
                              icon: const Icon(Icons.clear),
                            ),
                          IconButton(
                            onPressed: _pickDeadline,
                            icon: const Icon(Icons.calendar_today),
                          ),
                        ],
                      ),
                    ),
                    SwitchListTile(
                      value: _isRecurring,
                      onChanged: (v) => setState(() => _isRecurring = v),
                      title: Text(s.tr('recurring_label')),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ],
                ),
                ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    SwitchListTile(
                      value: _latePenaltyEnabled,
                      onChanged: (v) => setState(() => _latePenaltyEnabled = v),
                      title: Text(s.tr('late_penalty_label')),
                      contentPadding: EdgeInsets.zero,
                    ),
                    TextField(
                      controller: _latePtsCtrl,
                      keyboardType: TextInputType.number,
                      enabled: _latePenaltyEnabled,
                      decoration: InputDecoration(labelText: s.tr('late_penalty_pts')),
                    ),
                    const SizedBox(height: 16),
                    SwitchListTile(
                      value: _expirePenaltyEnabled,
                      onChanged: (v) => setState(() => _expirePenaltyEnabled = v),
                      title: Text(s.tr('expire_penalty_label')),
                      contentPadding: EdgeInsets.zero,
                    ),
                    TextField(
                      controller: _expirePtsCtrl,
                      keyboardType: TextInputType.number,
                      enabled: _expirePenaltyEnabled,
                      decoration: InputDecoration(labelText: s.tr('expire_penalty_pts')),
                    ),
                  ],
                ),
                ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Text(s.tr('subtasks_title'), style: TextStyle(fontWeight: FontWeight.w700, color: p.gold)),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _subTitleCtrl,
                            decoration: InputDecoration(hintText: s.tr('subtask_hint')),
                            onSubmitted: (_) => _addSubtask(),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          onPressed: _addSubtask,
                          child: Text(s.tr('add_subtask')),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ..._subtasks.asMap().entries.map((entry) {
                      final idx = entry.key;
                      final sub = entry.value;
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Checkbox(
                          value: sub.completed,
                          onChanged: (v) => setState(() {
                            _subtasks[idx] = sub.copyWith(completed: v ?? false);
                          }),
                        ),
                        title: Text(sub.title),
                        trailing: IconButton(
                          icon: Icon(Icons.delete_outline, color: p.danger),
                          onPressed: () => setState(() => _subtasks.removeAt(idx)),
                        ),
                      );
                    }),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
