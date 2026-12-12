import 'package:flutter/material.dart';

import 'plans.dart';

const controlBlue = Color(0xff284fcb);
const controlInk = Color(0xff132742);
const controlMuted = Color(0xff536581);
const controlLine = Color(0xffdbe4f2);

class PlanPair extends StatelessWidget {
  const PlanPair({
    super.key,
    required this.first,
    required this.second,
    this.firstFlex = 1,
    this.secondFlex = 1,
  });
  final Widget first, second;
  final int firstFlex, secondFlex;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(flex: firstFlex, child: first),
      const SizedBox(width: 8),
      Expanded(flex: secondFlex, child: second),
    ],
  );
}

class PlanPicker<T extends Object> extends StatelessWidget {
  const PlanPicker({
    super.key,
    required this.label,
    required this.value,
    required this.values,
    required this.icon,
    required this.onChanged,
    this.displayValue,
    this.allValues,
    this.notes,
    this.searchable = false,
  });

  final String label;
  final T value;
  final Map<T, String> values;
  final IconData icon;
  final ValueChanged<T> onChanged;
  final String? displayValue;
  final bool searchable;
  final Map<T, String>? allValues, notes;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        label,
        style: TextStyle(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
      const SizedBox(height: 5),
      OutlinedButton(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 49),
          backgroundColor: Theme.of(context).colorScheme.surface,
          foregroundColor: Theme.of(context).colorScheme.onSurface,
          padding: const EdgeInsets.symmetric(horizontal: 9),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
        ),
        onPressed: () async {
          final selection = await showModalBottomSheet<T>(
            context: context,
            useSafeArea: true,
            isScrollControlled: true,
            showDragHandle: true,
            backgroundColor: Theme.of(context).colorScheme.surface,
            builder: (_) => _ChoiceSheet<T>(
              label: label,
              value: value,
              values: values,
              allValues: allValues,
              notes: notes,
              searchable: searchable,
            ),
          );
          if (selection != null && context.mounted) onChanged(selection);
        },
        child: Row(
          children: [
            Icon(icon, size: 17, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                displayValue ?? values[value] ?? '',
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(width: 5),
            Icon(Icons.keyboard_arrow_down, size: 17, color: Theme.of(context).colorScheme.onSurfaceVariant),
          ],
        ),
      ),
    ],
  );
}

class _ChoiceSheet<T extends Object> extends StatefulWidget {
  const _ChoiceSheet({
    required this.label,
    required this.value,
    required this.values,
    this.allValues,
    this.notes,
    required this.searchable,
  });
  final String label;
  final T value;
  final Map<T, String> values;
  final bool searchable;
  final Map<T, String>? allValues, notes;

  @override
  State<_ChoiceSheet<T>> createState() => _ChoiceSheetState<T>();
}

class _ChoiceSheetState<T extends Object> extends State<_ChoiceSheet<T>> {
  String query = '';

  @override
  Widget build(BuildContext context) {
    String normalize(String v) =>
        v.replaceAll(RegExp('[أآإ]'), 'ا').replaceAll(RegExp('[ً-ْـ]'), '').replaceAll('ة', 'ه');
    final entries = query.isEmpty ? widget.values : widget.allValues ?? widget.values;
    final visible = entries.entries
        .where((item) => normalize(item.value).contains(normalize(query)))
        .toList();
    final ime = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: ime),
      child: FractionallySizedBox(
        heightFactor: widget.searchable ? .80 : .64,
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 2, 16, 10),
                child: Text(
                  'اختر ${widget.label}',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
              ),
              if (widget.searchable)
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
                  child: TextField(
                    onChanged: (value) => setState(() => query = value.trim()),
                    decoration: const InputDecoration(
                      labelText: 'ابحث في جميع فصول الصف',
                      prefixIcon: Icon(Icons.search),
                    ),
                  ),
                ),
              Expanded(
                child: visible.isEmpty
                    ? const Center(child: Text('لا توجد نتائج مطابقة.'))
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(12, 3, 12, 18),
                        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                        itemCount: visible.length,
                        separatorBuilder: (_, _) => const Divider(height: 5, color: controlLine),
                        itemBuilder: (context, index) {
                          final item = visible[index];
                          final selected = item.key == widget.value;
                          return ListTile(
                            selected: selected,
                            selectedTileColor: Theme.of(context).colorScheme.primaryContainer,
                            selectedColor: Theme.of(context).colorScheme.onPrimaryContainer,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            title: Text(
                              item.value,
                              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                            ),
                            subtitle: widget.notes == null
                                ? null
                                : Text(widget.notes![item.key] ?? '', style: const TextStyle(fontSize: 11)),
                            leading: CircleAvatar(
                              radius: 16,
                              child: Text(number(index + 1), style: const TextStyle(fontSize: 12)),
                            ),
                            trailing: selected ? const Icon(Icons.check_circle_outline, size: 19) : null,
                            onTap: () => Navigator.pop(context, item.key),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class PlanDateCard extends StatelessWidget {
  const PlanDateCard({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.clearable = false,
  });
  final String label;
  final DateTime? value;
  final ValueChanged<DateTime?> onChanged;
  final bool clearable;

  Future<void> pick(BuildContext context) async {
    final date = value;
    final initial = date != null && date.year >= 1900 && date.year <= 2199
        ? DateTime(date.year, date.month, date.day)
        : DateTime.now();
    final selection = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(1900),
      lastDate: DateTime(2199, 12, 31),
    );
    if (selection != null && context.mounted) {
      onChanged(DateTime.utc(selection.year, selection.month, selection.day));
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 23,
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: colors.onSurfaceVariant),
                ),
              ),
              if (clearable && value != null)
                Semantics(
                  button: true,
                  label: 'مسح $label',
                  child: InkWell(
                    onTap: () => onChanged(null),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      child: Icon(Icons.close, size: 16, color: colors.onSurfaceVariant),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 5),
        OutlinedButton(
          onPressed: () => pick(context),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, 49),
            padding: const EdgeInsets.symmetric(horizontal: 9),
          ),
          child: Row(
            children: [
              Icon(Icons.calendar_month_outlined, size: 18, color: colors.primary),
              const SizedBox(width: 6),
              Expanded(
                child: FittedBox(
                  alignment: AlignmentDirectional.centerStart,
                  fit: BoxFit.scaleDown,
                  child: Text(
                    value == null ? 'اختيار التاريخ' : fullDate(value!),
                    style: TextStyle(color: colors.onSurface, fontSize: 12.5, fontWeight: FontWeight.w500),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
