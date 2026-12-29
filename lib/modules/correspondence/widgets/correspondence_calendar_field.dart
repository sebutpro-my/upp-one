// UPP ONE — E2. Calendar-only input; canonical date strings never shift zones.
import 'package:material_ui/material_ui.dart';

import '../models/correspondence_models.dart';

String correspondenceDateDisplay(String value) {
  if (value.isEmpty) return '';
  try {
    final date = RpcJson.date(value);
    return '${date.substring(8, 10)}/${date.substring(5, 7)}/${date.substring(0, 4)}';
  } catch (_) {
    return 'Tarikh tidak sah';
  }
}

class CorrespondenceCalendarField extends StatelessWidget {
  const CorrespondenceCalendarField({
    super.key, required this.value, required this.label,
    required this.canEdit, required this.onChanged,
    this.requiredField = false, this.withTime = false,
    this.validator,
  });

  final String value;
  final String label;
  final bool Function() canEdit;
  final ValueChanged<String> onChanged;
  final bool requiredField;
  final bool withTime;
  final String? Function(String?)? validator;

  String _display() {
    if (value.isEmpty) return withTime ? 'Masa semasa (MYT)' : 'Pilih tarikh';
    if (!withTime) return correspondenceDateDisplay(value);
    if (value.length != 16) return 'Tarikh / masa tidak sah';
    return '${correspondenceDateDisplay(value.substring(0, 10))} ${value.substring(11)}';
  }

  Future<void> _pick(BuildContext context) async {
    if (!canEdit()) return;
    final now = DateTime.now().toUtc().add(const Duration(hours: 8));
    final today = DateTime(now.year, now.month, now.day);
    DateTime? existing;
    try {
      final date = withTime && value.length < 10 ? '' :
          (withTime ? value.substring(0, 10) : value);
      existing = DateTime.parse(RpcJson.date(date));
    } catch (_) {
      // Empty or invalid legacy draft: start from today's Malaysian date.
    }
    final initial = existing == null || (withTime && existing.isAfter(today))
        ? today : existing;
    final first = initial.isBefore(DateTime(1900)) ? initial : DateTime(1900);
    final last = withTime ? today :
        (initial.isAfter(DateTime(2100, 12, 31)) ? initial : DateTime(2100, 12, 31));
    final date = await showDatePicker(
      context: context, initialDate: initial, firstDate: first, lastDate: last,
      initialEntryMode: DatePickerEntryMode.calendarOnly,
      helpText: 'Pilih tarikh', cancelText: 'Batal', confirmText: 'OK',
    );
    if (!context.mounted || date == null || !canEdit()) return;
    final iso = '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    if (!withTime) {
      onChanged(iso);
      return;
    }
    final hour = value.length == 16 ? int.tryParse(value.substring(11, 13)) : null;
    final minute = value.length == 16 ? int.tryParse(value.substring(14, 16)) : null;
    final time = await showTimePicker(
      context: context,
      initialTime: hour != null && hour >= 0 && hour < 24 &&
          minute != null && minute >= 0 && minute < 60
          ? TimeOfDay(hour: hour, minute: minute)
          : TimeOfDay(hour: now.hour, minute: now.minute),
      initialEntryMode: TimePickerEntryMode.dialOnly,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
      helpText: 'Pilih masa (MYT)', cancelText: 'Batal', confirmText: 'OK',
    );
    if (!context.mounted || time == null || !canEdit()) return;
    final local = DateTime.utc(date.year, date.month, date.day, time.hour, time.minute);
    if (local.subtract(const Duration(hours: 8)).isAfter(DateTime.now().toUtc())) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(content: Text('Masa penghantaran tidak boleh melebihi masa semasa.')),
      );
      return;
    }
    onChanged('$iso ${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}');
  }

  @override
  Widget build(BuildContext context) => FormField<String>(
    key: ValueKey(value),
    initialValue: value,
    validator: validator,
    builder: (state) => InputDecorator(
      decoration: InputDecoration(
        labelText: requiredField ? '$label *' : label,
        border: const OutlineInputBorder(),
        enabled: canEdit(), errorText: state.errorText,
      ),
      child: Row(children: [
        Expanded(child: TextButton(
          onPressed: canEdit() ? () => _pick(context) : null,
          child: Align(alignment: Alignment.centerLeft, child: Text(_display())),
        )),
        if (!requiredField && value.isNotEmpty)
          IconButton(tooltip: 'Kosongkan tarikh',
            onPressed: canEdit() ? () => onChanged('') : null,
            icon: const Icon(Icons.close)),
        IconButton(tooltip: 'Buka kalendar',
          onPressed: canEdit() ? () => _pick(context) : null,
          icon: const Icon(Icons.calendar_today)),
      ]),
    ),
  );
}
