import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/services/guarded_rpc_client.dart';
import '../../../widgets/app_alert.dart';
import '../../../widgets/app_button.dart';
import '../../../widgets/app_dropdown.dart';
import '../../../widgets/app_form_section.dart';
import '../../../widgets/app_text_field.dart';
import '../../correspondence/widgets/correspondence_calendar_field.dart';
import '../../projects/models/project_models.dart';
import '../../projects/pages/project_form_page.dart' show validateProjectMoney;
import '../../tasks/models/task_models.dart' show taskToday;
import '../models/finance_models.dart';

enum FinanceFieldType { text, money, date, choice, note }

class FinanceField {
  final String name;
  final String label;
  final FinanceFieldType type;
  final bool isRequired;
  final Map<String, String> options;
  final String? helper;
  final bool Function(FinanceForm form)? isVisible;

  const FinanceField(this.name, this.label, this.type, {
    this.isRequired = true,
    this.options = const {},
    this.helper,
    this.isVisible,
  });
}

/// Every finance form: shared validation, saving, retry and error handling.
class FinanceFormPanel extends StatefulWidget {
  final String title;
  final String? description;
  final FinanceForm form;
  final List<FinanceField> fields;

  /// Cross-field check; returns a message when the form must not be sent.
  final String? Function()? check;

  /// Likely reasons when the server refuses the values.
  final String rejection;

  /// Clearer wording when the record already exists.
  final String? duplicate;
  final Future<ProjectMutationResult> Function() onSubmit;
  final bool Function() allowsAccess;
  final VoidCallback onSaved;
  final VoidCallback onCancel;

  const FinanceFormPanel({
    super.key,
    required this.title,
    required this.form,
    required this.fields,
    required this.rejection,
    required this.onSubmit,
    required this.allowsAccess,
    required this.onSaved,
    required this.onCancel,
    this.description,
    this.check,
    this.duplicate,
  });

  @override
  State<FinanceFormPanel> createState() => _FinanceFormPanelState();
}

class _FinanceFormPanelState extends State<FinanceFormPanel> {
  final _formKey = GlobalKey<FormState>();
  late final Map<String, TextEditingController> _controllers = {
    for (final field in widget.fields)
      if (field.type != FinanceFieldType.date &&
          field.type != FinanceFieldType.choice)
        field.name:
            TextEditingController(text: widget.form.values[field.name] ?? ''),
  };
  bool _saving = false;
  String? _error;

  FinanceForm get _form => widget.form;
  bool get _locked => _saving || _form.outcomeUnknown;

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !widget.allowsAccess()) return;
    if (!_form.outcomeUnknown) {
      if (_formKey.currentState?.validate() != true) return;
      final problem = widget.check?.call();
      if (problem != null) {
        setState(() => _error = problem);
        return;
      }
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    String error;
    try {
      final result = await widget.onSubmit();
      if (!result.isConflict) {
        // The saved form must go even if this screen was rebuilt meanwhile.
        widget.onSaved();
        return;
      }
      error = 'Rekod ini baru diubah oleh pengguna lain. '
          'Tekan Batal dan semak maklumat terkini.';
    } on RpcException catch (exception) {
      final failure = exception.failure;
      if (_form.kind.isCreate) {
        // Only a definite server refusal resolves an unknown save.
        _form.outcomeUnknown = failure == RpcFailure.outcomeUnknown ||
            (_form.outcomeUnknown && failure != RpcFailure.invalidInput &&
                failure != RpcFailure.duplicate);
      }
      error = _form.outcomeUnknown
          ? 'Sambungan terputus semasa menyimpan. Tekan Sahkan simpanan; '
              'rekod tidak akan disimpan dua kali.'
          : failure == RpcFailure.invalidInput
              ? widget.rejection
              : failure == RpcFailure.duplicate
                  ? widget.duplicate ?? failure.message : failure.message;
    }
    if (!mounted) return;
    setState(() {
      _saving = false;
      _error = error;
    });
  }

  void _set(FinanceField field, String value) =>
      setState(() => _form.values[field.name] = value);

  Widget _field(FinanceField field) {
    final value = _form.values[field.name] ?? '';
    switch (field.type) {
      case FinanceFieldType.date:
        return CorrespondenceCalendarField(
          key: ValueKey('finance_${field.name}'),
          value: value,
          label: field.label,
          requiredField: field.isRequired,
          canEdit: () => mounted && !_locked && widget.allowsAccess(),
          onChanged: (selected) => _set(field, selected),
          validator: (_) {
            final date = _form.values[field.name] ?? '';
            if (date.isEmpty) {
              return field.isRequired ? '${field.label} wajib dipilih.' : null;
            }
            return date.compareTo(taskToday()) > 0
                ? 'Tarikh tidak boleh selepas hari ini.' : null;
          },
        );
      case FinanceFieldType.choice:
        return AppDropdown<String>(
          key: ValueKey('finance_${field.name}'),
          label: field.label,
          hint: 'Pilih',
          helperText: field.helper,
          isRequired: field.isRequired,
          enabled: !_locked,
          initialValue: field.options.containsKey(value) ? value : null,
          items: [
            if (!field.isRequired)
              const DropdownMenuItem(value: '', child: Text('Tiada')),
            for (final option in field.options.entries)
              DropdownMenuItem(
                value: option.key,
                child: Text(option.value, overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: (selected) => _set(field, selected ?? ''),
        );
      case FinanceFieldType.text:
      case FinanceFieldType.money:
      case FinanceFieldType.note:
        final isMoney = field.type == FinanceFieldType.money;
        final isNote = field.type == FinanceFieldType.note;
        return AppTextField(
          key: ValueKey('finance_${field.name}'),
          label: isMoney ? '${field.label} (RM)' : field.label,
          helperText: field.helper,
          controller: _controllers[field.name],
          isRequired: field.isRequired,
          enabled: !_locked,
          maxLines: isNote ? 3 : 1,
          maxLength: isMoney ? null : isNote ? 4000 : 100,
          keyboardType: isMoney
              ? const TextInputType.numberWithOptions(decimal: true)
              : isNote ? TextInputType.multiline : TextInputType.text,
          validator: isMoney
              ? (text) => validateProjectMoney(text,
                  isRequired: field.isRequired)
              : (text) => field.isRequired && (text ?? '').trim().isEmpty
                  ? '${field.label} wajib diisi.' : null,
          onChanged: (text) => _form.values[field.name] = text,
        );
    }
  }

  @override
  Widget build(BuildContext context) => Form(
    key: _formKey,
    child: AppFormSection(
      title: widget.title,
      icon: Icons.edit_note,
      description: widget.description,
      children: [
        for (final field in widget.fields)
          if (field.isVisible?.call(_form) ?? true) _field(field),
        if (_error != null)
          AppAlert(title: 'Belum disimpan', message: _error!,
              type: AppAlertType.error),
        AppButton(
          key: const Key('finance_save'),
          label: _form.outcomeUnknown ? 'Sahkan simpanan' : 'Simpan',
          icon: Icons.save_outlined,
          isLoading: _saving,
          onPressed: () => unawaited(_save()),
        ),
        AppButton(
          label: 'Batal',
          type: AppButtonType.secondary,
          onPressed: _locked ? null : widget.onCancel,
        ),
      ],
    ),
  );
}
