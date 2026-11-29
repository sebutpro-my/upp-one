import 'package:material_ui/material_ui.dart';

import 'app_text_field.dart';

class AppDateField extends StatefulWidget {
  final String label;
  final String? hint;
  final String? helperText;
  final DateTime? value;
  final DateTime? firstDate;
  final DateTime? lastDate;
  final ValueChanged<DateTime?>? onChanged;
  final String? Function(DateTime?)? validator;
  final bool isRequired;
  final bool enabled;
  final bool allowClear;

  const AppDateField({
    super.key,
    required this.label,
    required this.onChanged,
    this.hint,
    this.helperText,
    this.value,
    this.firstDate,
    this.lastDate,
    this.validator,
    this.isRequired = false,
    this.enabled = true,
    this.allowClear = true,
  });

  static String formatDate(DateTime date) {
    final String day =
        date.day.toString().padLeft(2, '0');

    final String month =
        date.month.toString().padLeft(2, '0');

    final String year = date.year.toString();

    return '$day/$month/$year';
  }

  @override
  State<AppDateField> createState() =>
      _AppDateFieldState();
}

class _AppDateFieldState extends State<AppDateField> {
  late final TextEditingController _controller;

  DateTime? _selectedDate;

  @override
  void initState() {
    super.initState();

    _selectedDate = widget.value;

    _controller = TextEditingController(
      text: _selectedDate == null
          ? ''
          : AppDateField.formatDate(_selectedDate!),
    );
  }

  @override
  void didUpdateWidget(
    covariant AppDateField oldWidget,
  ) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.value != widget.value) {
      _selectedDate = widget.value;

      _controller.text = _selectedDate == null
          ? ''
          : AppDateField.formatDate(_selectedDate!);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool get _isEnabled =>
      widget.enabled && widget.onChanged != null;

  Future<void> _pickDate() async {
    if (!_isEnabled) return;

    final DateTime firstDate = DateUtils.dateOnly(
      widget.firstDate ?? DateTime(1900),
    );

    final DateTime lastDate = DateUtils.dateOnly(
      widget.lastDate ?? DateTime(2100, 12, 31),
    );

    if (lastDate.isBefore(firstDate)) return;

    DateTime initialDate = DateUtils.dateOnly(
      _selectedDate ?? DateTime.now(),
    );

    if (initialDate.isBefore(firstDate)) {
      initialDate = firstDate;
    }

    if (initialDate.isAfter(lastDate)) {
      initialDate = lastDate;
    }

    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: lastDate,
      helpText: 'Pilih Tarikh',
      cancelText: 'Batal',
      confirmText: 'OK',
      errorFormatText: 'Format tarikh tidak sah.',
      errorInvalidText: 'Tarikh di luar julat.',
      fieldLabelText: 'Masukkan tarikh',
    );

    if (!mounted || picked == null) return;

    setState(() {
      _selectedDate = picked;

      _controller.text =
          AppDateField.formatDate(picked);
    });

    widget.onChanged?.call(picked);
  }

  void _clearDate() {
    if (!_isEnabled || !widget.allowClear) return;

    setState(() {
      _selectedDate = null;
      _controller.clear();
    });

    widget.onChanged?.call(null);
  }

  @override
  Widget build(BuildContext context) {
    return AppTextField(
      label: widget.label,
      hint: widget.hint ?? 'Pilih tarikh',
      helperText: widget.helperText,
      controller: _controller,
      isRequired: widget.isRequired,
      enabled: _isEnabled,
      readOnly: true,
      prefixIcon: Icons.calendar_today,

      suffixIcon: _isEnabled &&
              widget.allowClear &&
              _selectedDate != null
          ? IconButton(
              tooltip: 'Kosongkan tarikh',
              onPressed: _clearDate,
              icon: const Icon(Icons.close),
            )
          : null,

      onTap: _isEnabled ? _pickDate : null,

      validator: (_) {
        return widget.validator?.call(
          _selectedDate,
        );
      },
    );
  }
}
