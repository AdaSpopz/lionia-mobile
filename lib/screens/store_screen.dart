import 'package:flutter/material.dart';
import 'package:lionia_mobile/l10n/app_strings.dart';
import 'package:lionia_mobile/models/models.dart';
import 'package:lionia_mobile/state/lionia_state.dart';
import 'package:lionia_mobile/theme/lionia_theme.dart';

class StoreScreen extends StatefulWidget {
  final LioniaState state;
  const StoreScreen({super.key, required this.state});

  @override
  State<StoreScreen> createState() => _StoreScreenState();
}

class _StoreScreenState extends State<StoreScreen> {
  bool _showHistory = false;

  void _openItemDialog([StoreItem? existing]) {
    final s = widget.state.strings;
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    final costCtrl = TextEditingController(text: '${existing?.costPoints ?? 20}');
    final maxQtyCtrl = TextEditingController(text: '${existing?.maxQuantity ?? 0}');
    final resetValCtrl = TextEditingController(text: '${existing?.resetIntervalValue ?? 0}');
    var selectedIcon = existing?.icon ?? kStoreIcons.first;
    var resetUnit = existing?.resetIntervalUnit ?? 'days';

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            16,
            16,
            MediaQuery.of(ctx).viewInsets.bottom + 16,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  existing == null ? s.tr('add_reward') : s.tr('edit_reward'),
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: kStoreIcons
                      .map((ico) => ChoiceChip(
                            label: Text(ico, style: const TextStyle(fontSize: 18)),
                            selected: selectedIcon == ico,
                            onSelected: (_) => setSheetState(() => selectedIcon = ico),
                          ))
                      .toList(),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: nameCtrl,
                  decoration: InputDecoration(labelText: s.tr('reward_name')),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: descCtrl,
                  decoration: InputDecoration(labelText: s.tr('desc_label')),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: costCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(labelText: s.tr('reward_cost')),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: maxQtyCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(labelText: s.tr('reward_max_qty')),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: resetValCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(labelText: s.tr('reward_reset_val')),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: resetUnit,
                        decoration: InputDecoration(labelText: s.tr('reward_reset_unit')),
                        items: [
                          DropdownMenuItem(value: 'hours', child: Text(s.tr('unit_hours'))),
                          DropdownMenuItem(value: 'days', child: Text(s.tr('unit_days'))),
                          DropdownMenuItem(value: 'weeks', child: Text(s.tr('unit_weeks'))),
                          DropdownMenuItem(value: 'months', child: Text(s.tr('unit_months'))),
                        ],
                        onChanged: (v) => setSheetState(() => resetUnit = v ?? 'days'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () {
                      final name = nameCtrl.text.trim();
                      if (name.isEmpty) return;
                      final cost = int.tryParse(costCtrl.text.trim()) ?? 20;
                      final maxQ = int.tryParse(maxQtyCtrl.text.trim()) ?? 0;
                      final resetV = int.tryParse(resetValCtrl.text.trim()) ?? 0;
                      if (existing == null) {
                        widget.state.createStoreItem(
                          name: name,
                          description: descCtrl.text,
                          icon: selectedIcon,
                          costPoints: cost,
                          maxQuantity: maxQ,
                          resetIntervalValue: resetV,
                          resetIntervalUnit: resetUnit,
                        );
                      } else {
                        widget.state.updateStoreItem(
                          existing.copyWith(
                            name: name,
                            description: descCtrl.text,
                            icon: selectedIcon,
                            costPoints: cost,
                            maxQuantity: maxQ,
                            remainingQuantity: maxQ > 0 ? maxQ : 0,
                            resetIntervalValue: resetV,
                            resetIntervalUnit: resetUnit,
                          ),
                        );
                      }
                      Navigator.of(ctx).pop();
                    },
                    child: Text(s.tr('save_btn')),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _redeem(StoreItem item) {
    try {
      widget.state.redeemStoreItem(item.id);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${item.icon} ${item.name} (-${item.costPoints} pts)')),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.state.strings;
    final p = LioniaPalette.of(widget.state.settings.theme);
    final items = widget.state.storeItems;
    final purchases = widget.state.purchases;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            Text(
              s.tr('store_header'),
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              ),
              onPressed: () => _openItemDialog(),
              child: Text(s.tr('add_reward')),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (items.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: Text(s.tr('no_rewards'), style: TextStyle(color: p.textSecondary)),
              ),
            ),
          )
        else
          ...items.map((item) {
            final outOfStock = item.maxQuantity > 0 && item.remainingQuantity <= 0;
            final canAfford = widget.state.pointsBalance >= item.costPoints;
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
                          Text(item.icon, style: const TextStyle(fontSize: 26)),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(item.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                                if (item.description.isNotEmpty)
                                  Text(item.description, style: TextStyle(fontSize: 12, color: p.textSecondary)),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: () => _openItemDialog(item),
                            icon: const Icon(Icons.edit_outlined, size: 20),
                          ),
                          IconButton(
                            onPressed: () => widget.state.deleteStoreItem(item.id),
                            icon: Icon(Icons.delete_outline, size: 20, color: p.danger),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Wrap(
                            spacing: 6,
                            children: [
                              Chip(
                                label: Text('${item.costPoints} pts', style: TextStyle(color: p.gold, fontWeight: FontWeight.bold)),
                              ),
                              if (item.maxQuantity > 0)
                                Chip(label: Text('${item.remainingQuantity}/${item.maxQuantity}')),
                            ],
                          ),
                          FilledButton(
                            onPressed: (!outOfStock && canAfford) ? () => _redeem(item) : null,
                            child: Text(
                              outOfStock
                                  ? s.tr('out_of_stock')
                                  : (!canAfford ? s.tr('insufficient_pts') : s.tr('redeem_btn')),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        const SizedBox(height: 12),
        Card(
          child: ExpansionTile(
            initiallyExpanded: _showHistory,
            onExpansionChanged: (v) => setState(() => _showHistory = v),
            title: Text(
              '${s.tr('redemption_history')} (${purchases.length})',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            children: [
              if (purchases.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(s.tr('no_purchases'), style: TextStyle(color: p.textSecondary)),
                )
              else
                ...purchases.take(30).map((rec) => ListTile(
                      title: Text(rec.itemName),
                      subtitle: Text(AppStrings.formatDateTime(rec.purchasedAt)),
                      trailing: Text(
                        '-${rec.costPoints} pts',
                        style: TextStyle(color: p.danger, fontWeight: FontWeight.w700),
                      ),
                    )),
            ],
          ),
        ),
      ],
    );
  }
}
