import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lionia_mobile/models/models.dart';
import 'package:lionia_mobile/services/notification_service.dart';
import 'package:lionia_mobile/state/lionia_state.dart';
import 'package:lionia_mobile/theme/lionia_theme.dart';

enum FocusModeType { focus, shortBreak, longBreak }

class FocusScreen extends StatefulWidget {
  final LioniaState state;
  const FocusScreen({super.key, required this.state});

  @override
  State<FocusScreen> createState() => _FocusScreenState();
}

class _FocusScreenState extends State<FocusScreen> {
  FocusModeType _mode = FocusModeType.focus;
  bool _running = false;
  bool _hasStarted = false;
  bool _autoCycle = false;
  bool _soundEnabled = true;
  bool _fullscreen = false;
  String? _linkedTaskId;
  int _remainingSeconds = 25 * 60;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _remainingSeconds = _minutesForMode(_mode) * 60;
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  int _minutesForMode(FocusModeType mode) {
    final cfg = widget.state.settings;
    switch (mode) {
      case FocusModeType.focus:
        return cfg.focusMinutes;
      case FocusModeType.shortBreak:
        return cfg.shortBreakMinutes;
      case FocusModeType.longBreak:
        return cfg.longBreakMinutes;
    }
  }

  void _selectMode(FocusModeType mode) {
    _timer?.cancel();
    setState(() {
      _mode = mode;
      _running = false;
      _hasStarted = false;
      _remainingSeconds = _minutesForMode(mode) * 60;
    });
  }

  int _maxMinutesForMode(FocusModeType mode) {
    switch (mode) {
      case FocusModeType.focus:
        return 180;
      case FocusModeType.shortBreak:
        return 60;
      case FocusModeType.longBreak:
        return 90;
    }
  }

  void _setDurationMinutes(int value) {
    if (_running || _hasStarted) return;
    final next = value.clamp(1, _maxMinutesForMode(_mode));
    final cfg = widget.state.settings;
    final updated = switch (_mode) {
      FocusModeType.focus => cfg.copyWith(focusMinutes: next),
      FocusModeType.shortBreak => cfg.copyWith(shortBreakMinutes: next),
      FocusModeType.longBreak => cfg.copyWith(longBreakMinutes: next),
    };
    widget.state.updateSettings(updated);
    setState(() => _remainingSeconds = next * 60);
  }

  void _updateDurationMinutes(int delta) {
    _setDurationMinutes(_minutesForMode(_mode) + delta);
  }

  void _updateFocusPoints(int delta) {
    if (_running) return;
    final next = (widget.state.settings.focusPoints + delta).clamp(0, 500);
    widget.state.updateSettings(widget.state.settings.copyWith(focusPoints: next));
  }

  void _startOrResume() {
    if (_running) return;
    setState(() {
      _running = true;
      _hasStarted = true;
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_remainingSeconds <= 1) {
        _onTimerFinished();
      } else {
        setState(() => _remainingSeconds--);
      }
    });
  }

  void _pause() {
    _timer?.cancel();
    setState(() => _running = false);
  }

  void _stopEarly() {
    _timer?.cancel();
    setState(() {
      _running = false;
      _hasStarted = false;
      _remainingSeconds = _minutesForMode(_mode) * 60;
    });
  }

  void _onTimerFinished() {
    _timer?.cancel();
    HapticFeedback.heavyImpact();
    final s = widget.state.strings;
    if (_soundEnabled) {
      SystemSound.play(SystemSoundType.alert);
      unawaited(NotificationService.instance.playFocusAlertSound(
        title: s.tr('focus_alert_title'),
        body: _mode == FocusModeType.focus
            ? s.tr('focus_done_msg', {'pts': '${widget.state.settings.focusPoints}'})
            : s.tr('mode_focus'),
      ));
    }

    if (_mode == FocusModeType.focus) {
      final pts = widget.state.settings.focusPoints;
      final linked = widget.state.tasks
          .where((t) => t.id == _linkedTaskId)
          .cast<TaskItem?>()
          .firstOrNull;
      widget.state.completeFocusSession(
        taskId: linked?.id,
        taskTitle: linked?.title ?? '',
        durationMinutes: widget.state.settings.focusMinutes,
        pointsAwarded: pts,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(widget.state.strings.tr('focus_done_msg', {'pts': '$pts'})),
          ),
        );
      }
    }

    if (_autoCycle) {
      final nextMode = _mode == FocusModeType.focus
          ? FocusModeType.shortBreak
          : FocusModeType.focus;
      setState(() {
        _mode = nextMode;
        _running = false;
        _hasStarted = false;
        _remainingSeconds = _minutesForMode(nextMode) * 60;
      });
      _startOrResume();
    } else {
      setState(() {
        _running = false;
        _hasStarted = false;
        _remainingSeconds = _minutesForMode(_mode) * 60;
      });
    }
  }

  String _displayTime(String minutesUnit) {
    if (!_hasStarted) {
      return '${_minutesForMode(_mode)} $minutesUnit';
    }
    final m = _remainingSeconds ~/ 60;
    final sec = _remainingSeconds % 60;
    return '${m}m ${sec.toString().padLeft(2, '0')}s';
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state.strings;
    final p = LioniaPalette.of(widget.state.settings.theme);
    final totalSecs = _minutesForMode(_mode) * 60;
    final progress = totalSecs > 0 ? (_remainingSeconds / totalSecs).clamp(0.0, 1.0) : 1.0;

    if (_fullscreen) {
      return Container(
        color: p.bgPrimary,
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Align(
              alignment: Alignment.topRight,
              child: OutlinedButton.icon(
                onPressed: () => setState(() => _fullscreen = false),
                icon: const Icon(Icons.fullscreen_exit),
                label: Text(s.tr('exit_fullscreen')),
              ),
            ),
            const Spacer(),
            Text(
              _mode == FocusModeType.focus
                  ? s.tr('mode_focus')
                  : (_mode == FocusModeType.shortBreak
                      ? s.tr('mode_short')
                      : s.tr('mode_long')),
              style: TextStyle(color: p.gold, fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: 220,
              height: 220,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox(
                    width: 220,
                    height: 220,
                    child: CircularProgressIndicator(
                      value: progress,
                      strokeWidth: 10,
                      color: p.gold,
                      backgroundColor: p.border,
                    ),
                  ),
                  Text(
                    _displayTime(s.tr('minutes_unit')),
                    style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w900),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 32),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                FilledButton.icon(
                  onPressed: _running ? _pause : _startOrResume,
                  icon: Icon(_running ? Icons.pause : Icons.play_arrow),
                  label: Text(_running
                      ? s.tr('pause_btn')
                      : (_hasStarted ? s.tr('resume_btn') : s.tr('start_btn'))),
                ),
                if (_hasStarted) ...[
                  const SizedBox(width: 12),
                  OutlinedButton.icon(
                    onPressed: _stopEarly,
                    icon: const Icon(Icons.stop),
                    label: Text(s.tr('stop_early_btn')),
                  ),
                ],
              ],
            ),
            const Spacer(),
          ],
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              s.tr('focus_header'),
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
            ),
            IconButton(
              tooltip: s.tr('fullscreen_focus'),
              onPressed: () => setState(() => _fullscreen = true),
              icon: const Icon(Icons.fullscreen),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SegmentedButton<FocusModeType>(
          segments: [
            ButtonSegment(value: FocusModeType.focus, label: Text(s.tr('mode_focus'))),
            ButtonSegment(value: FocusModeType.shortBreak, label: Text(s.tr('mode_short'))),
            ButtonSegment(value: FocusModeType.longBreak, label: Text(s.tr('mode_long'))),
          ],
          selected: {_mode},
          onSelectionChanged: (set) => _selectMode(set.first),
        ),
        const SizedBox(height: 20),
        Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
            child: Column(
              children: [
                SizedBox(
                  width: 190,
                  height: 190,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox(
                        width: 190,
                        height: 190,
                        child: CircularProgressIndicator(
                          value: progress,
                          strokeWidth: 9,
                          color: _mode == FocusModeType.focus ? p.gold : p.blue,
                          backgroundColor: p.border,
                        ),
                      ),
                      Text(
                        _displayTime(s.tr('minutes_unit')),
                        style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton.outlined(
                      onPressed: _hasStarted ? null : () => _updateDurationMinutes(-1),
                      icon: const Icon(Icons.remove),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Text(
                        '${_minutesForMode(_mode)} ${s.tr('minutes_unit')}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    IconButton.outlined(
                      onPressed: _hasStarted ? null : () => _updateDurationMinutes(1),
                      icon: const Icon(Icons.add),
                    ),
                  ],
                ),
                Slider(
                  value: _minutesForMode(_mode).toDouble(),
                  min: 1,
                  max: _maxMinutesForMode(_mode).toDouble(),
                  divisions: _maxMinutesForMode(_mode) - 1,
                  activeColor: p.gold,
                  onChanged: _hasStarted ? null : (v) => _setDurationMinutes(v.round()),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    FilledButton.icon(
                      onPressed: _running ? _pause : _startOrResume,
                      icon: Icon(_running ? Icons.pause : Icons.play_arrow),
                      label: Text(_running
                          ? s.tr('pause_btn')
                          : (_hasStarted ? s.tr('resume_btn') : s.tr('start_btn'))),
                    ),
                    if (_hasStarted) ...[
                      const SizedBox(width: 12),
                      OutlinedButton.icon(
                        onPressed: _stopEarly,
                        icon: const Icon(Icons.stop),
                        label: Text(s.tr('stop_early_btn')),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                DropdownButtonFormField<String?>(
                  value: _linkedTaskId,
                  decoration: InputDecoration(labelText: s.tr('linked_task')),
                  items: [
                    DropdownMenuItem<String?>(
                      value: null,
                      child: Text(s.tr('no_linked_task')),
                    ),
                    ...widget.state.tasks.map((t) => DropdownMenuItem<String?>(
                          value: t.id,
                          child: Text('${t.icon} ${t.title}', overflow: TextOverflow.ellipsis),
                        )),
                  ],
                  onChanged: (v) => setState(() => _linkedTaskId = v),
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(s.tr('focus_points_label')),
                    Row(
                      children: [
                        IconButton(
                          onPressed: () => _updateFocusPoints(-1),
                          icon: const Icon(Icons.remove_circle_outline),
                        ),
                        Text(
                          '+${widget.state.settings.focusPoints} pts',
                          style: TextStyle(fontWeight: FontWeight.w800, color: p.gold),
                        ),
                        IconButton(
                          onPressed: () => _updateFocusPoints(1),
                          icon: const Icon(Icons.add_circle_outline),
                        ),
                      ],
                    ),
                  ],
                ),
                SwitchListTile(
                  value: _autoCycle,
                  onChanged: (v) => setState(() => _autoCycle = v),
                  title: Text(s.tr('auto_cycle')),
                  contentPadding: EdgeInsets.zero,
                ),
                SwitchListTile(
                  value: _soundEnabled,
                  onChanged: (v) => setState(() => _soundEnabled = v),
                  title: Text(s.tr('subtle_alarm_sound')),
                  contentPadding: EdgeInsets.zero,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
