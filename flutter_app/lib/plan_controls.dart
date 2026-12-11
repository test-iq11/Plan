import 'package:flutter/material.dart';

import 'plans.dart';

const controlBlue = Color(0xff284fcb);
const controlInk = Color(0xff132742);
const controlMuted = Color(0xff536581);
const controlLine = Color(0xffdbe4f2);

class PlanPair extends StatelessWidget {
  const PlanPair({super.key, required this.first, required this.second});
  final Widget first, second;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(child: first),
      const SizedBox(width: 8),
      Expanded(child: second),
    ],
  );
}

class PlanPicker<T extends Object> extends StatelessWidget {
  const PlanPicker({
    super.key, required this.label, required this.value, required this.values,
    required this.icon, required this.onChanged, this.displayValue, this.searchable = false,
  });

  final String label;
  final T value;
  final Map<T, String> values;
  final IconData icon;
  final ValueChanged<T> onChanged;
  final String? displayValue;
  final bool searchable;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(label, style: const TextStyle(color: controlMuted, fontSize: 12, fontWeight: FontWeight.w700)),
      const SizedBox(height: 5),
      OutlinedButton(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 46),
          backgroundColor: const Color(0xfff7f9fe),
          foregroundColor: controlInk,
          padding: const EdgeInsets.symmetric(horizontal: 9),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          side: const BorderSide(color: controlLine),
        ),
        onPressed: () async {
          final selection = await showModalBottomSheet<T>(
            context: context,
            useSafeArea: true,
            isScrollControlled: true,
            showDragHandle: true,
            backgroundColor: Colors.white,
            builder: (_) => _ChoiceSheet<T>(
              label: label, value: value, values: values, searchable: searchable,
            ),
          );
          if (selection != null && context.mounted) onChanged(selection);
        },
        child: Row(children: [
          Icon(icon, size: 17, color: controlBlue),
          const SizedBox(width: 6),
          Expanded(child: Text(
            displayValue ?? values[value] ?? '',
            maxLines: 1, overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          )),
          const SizedBox(width: 5),
          const Icon(Icons.keyboard_arrow_down, size: 17, color: controlMuted),
        ]),
      ),
    ],
  );
}

class _ChoiceSheet<T extends Object> extends StatefulWidget {
  const _ChoiceSheet({required this.label, required this.value, required this.values, required this.searchable});
  final String label;
  final T value;
  final Map<T, String> values;
  final bool searchable;

  @override
  State<_ChoiceSheet<T>> createState() => _ChoiceSheetState<T>();
}

class _ChoiceSheetState<T extends Object> extends State<_ChoiceSheet<T>> {
  String query = '';

  @override
  Widget build(BuildContext context) {
    final visible = widget.values.entries.where((item) => item.value.contains(query)).toList();
    final ime = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: ime),
      child: FractionallySizedBox(
        heightFactor: widget.searchable ? .80 : .64,
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 2, 16, 10),
              child: Text('اختر ${widget.label}',
                style: const TextStyle(color: controlInk, fontSize: 18, fontWeight: FontWeight.w700)),
            ),
            if (widget.searchable) Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
              child: TextField(
                onChanged: (value) => setState(() => query = value.trim()),
                decoration: const InputDecoration(
                  labelText: 'ابحث في المواضيع', prefixIcon: Icon(Icons.search),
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
                        selected: selected, selectedTileColor: const Color(0xffeaf0ff),
                        selectedColor: controlBlue, contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        title: Text(item.value),
                        trailing: selected ? const Icon(Icons.check_circle_outline, size: 19) : null,
                        onTap: () => Navigator.pop(context, item.key),
                      );
                    },
                  ),
            ),
          ]),
        ),
      ),
    );
  }
}

class PlanDateCard extends StatelessWidget {
  const PlanDateCard({
    super.key, required this.label, required this.value, required this.onChanged, this.clearable = false,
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
    final selection = await showDatePicker(context: context, initialDate: initial,
      firstDate: DateTime(1900), lastDate: DateTime(2199, 12, 31));
    if (selection != null && context.mounted) {
      onChanged(DateTime.utc(selection.year, selection.month, selection.day));
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasClear = clearable && value != null;
    final radius = BorderRadius.circular(12);
    return SizedBox(
      height: 72,
      child: Material(
        color: const Color(0xfff9fbff),
        shape: RoundedRectangleBorder(borderRadius: radius, side: const BorderSide(color: controlLine)),
        child: Stack(children: [
          Positioned.fill(child: InkWell(
            borderRadius: radius,
            onTap: () => pick(context),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              child: Row(children: [
                const DecoratedBox(
                  decoration: BoxDecoration(color: Color(0xffeaf0ff), borderRadius: BorderRadius.all(Radius.circular(8))),
                  child: Padding(padding: EdgeInsets.all(6), child: Icon(Icons.calendar_today_outlined,
                    size: 15, color: controlBlue)),
                ),
                const SizedBox(width: 7),
                Expanded(child: Column(
                  mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Padding(
                      padding: EdgeInsetsDirectional.only(end: hasClear ? 14 : 0),
                      child: Text(label, maxLines: 2, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 10, height: 1.35, color: controlMuted, fontWeight: FontWeight.w700)),
                    ),
                    const SizedBox(height: 3),
                    Text(value == null ? 'اختيار التاريخ' : fullDate(value!),
                      maxLines: 2, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11, height: 1.35, color: controlInk, fontWeight: FontWeight.w700)),
                  ],
                )),
              ]),
            ),
          )),
          if (hasClear) PositionedDirectional(
            end: 1, top: 0,
            child: IconButton(
              onPressed: () => onChanged(null),
              padding: EdgeInsets.zero, constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
              tooltip: 'مسح $label', icon: const Icon(Icons.close, size: 15, color: controlMuted),
            ),
          ),
        ]),
      ),
    );
  }
}
