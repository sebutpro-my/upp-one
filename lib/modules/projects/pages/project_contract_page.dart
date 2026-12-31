import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/services/guarded_rpc_client.dart';
import '../../../core/theme/app_typography.dart';
import '../../../widgets/app_alert.dart';
import '../../../widgets/app_button.dart';
import '../../../widgets/app_dropdown.dart';
import '../../../widgets/app_form_section.dart';
import '../../../widgets/app_text_field.dart';
import '../../correspondence/widgets/correspondence_calendar_field.dart';
import '../models/project_models.dart';
import '../repositories/projects_repository.dart';
import 'project_form_page.dart';

class ProjectContractPage extends StatefulWidget {
  final ProjectsRepository repository;
  final ProjectDetail project;
  final bool Function() allowsAccess;
  final VoidCallback onSaved;
  final VoidCallback onCancel;

  const ProjectContractPage({
    super.key,
    required this.repository,
    required this.project,
    required this.allowsAccess,
    required this.onSaved,
    required this.onCancel,
  });

  @override
  State<ProjectContractPage> createState() => _ProjectContractPageState();
}

class _ProjectContractPageState extends State<ProjectContractPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _quotation;
  late final TextEditingController _contractor;
  late final TextEditingController _price;
  ProcurementMethod? _method;
  String _award = '';
  String _start = '';
  String _end = '';
  String _extended = '';
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final project = widget.project;
    _quotation = TextEditingController(text: project.record.quotationNo ?? '');
    _contractor = TextEditingController(text: project.contractorName ?? '');
    _price = TextEditingController(text: project.contractPrice ?? '');
    _method = project.procurementMethod;
    _award = project.awardDate ?? '';
    _start = project.startDate ?? '';
    _end = project.plannedEndDate ?? '';
    _extended = project.extendedEndDate ?? '';
  }

  @override
  void dispose() {
    _quotation.dispose();
    _contractor.dispose();
    _price.dispose();
    super.dispose();
  }

  static String? _optional(String value) =>
      value.trim().isEmpty ? null : value.trim();

  Future<void> _save() async {
    if (_saving || !widget.allowsAccess() ||
        _formKey.currentState?.validate() != true) {
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final result = await widget.repository
          .updateContract(widget.project.record, {
        'quotation_no': _optional(_quotation.text),
        'procurement_method': _method?.code,
        'contractor_name': _optional(_contractor.text),
        'contract_price': ProjectMoney.normalize(_price.text),
        'award_date': _optional(_award),
        'start_date': _optional(_start),
        'end_date': _optional(_end),
        'extended_end_date': _optional(_extended),
      });
      if (!mounted) return;
      if (!result.isConflict) {
        widget.onSaved();
        return;
      }
      setState(() {
        _saving = false;
        _error = 'Projek ini telah diubah oleh pengguna lain. '
            'Tekan Batal dan buka semula butiran terkini.';
      });
    } on RpcException catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = error.failure.message;
      });
    }
  }

  Widget _date(String label, String value, ValueChanged<String> onChanged,
      {String? Function(String?)? validator}) => CorrespondenceCalendarField(
    value: value,
    label: label,
    canEdit: () => mounted && !_saving && widget.allowsAccess(),
    onChanged: (selected) => setState(() => onChanged(selected)),
    validator: validator,
  );

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Maklumat Kontrak',
                    style: AppTypography.headingLarge(isDark)),
                const SizedBox(height: 4),
                Text(widget.project.record.title,
                    style: AppTypography.bodyMedium(isDark)),
                const SizedBox(height: 16),
                AppFormSection(
                  title: 'Perolehan dan kontraktor',
                  icon: Icons.handshake_outlined,
                  description: 'Isi apa yang sudah diketahui; selebihnya boleh '
                      'ditambah kemudian.',
                  children: [
                    AppTextField(
                      label: 'No. sebut harga / rujukan',
                      controller: _quotation,
                      enabled: !_saving,
                      maxLength: 100,
                    ),
                    AppDropdown<ProcurementMethod>(
                      label: 'Kaedah perolehan',
                      hint: 'Pilih kaedah',
                      enabled: !_saving,
                      initialValue: _method,
                      items: [
                        for (final item in ProcurementMethod.values)
                          DropdownMenuItem(value: item, child: Text(item.label)),
                      ],
                      onChanged: (value) => _method = value,
                    ),
                    AppTextField(
                      key: const Key('project_contractor'),
                      label: 'Kontraktor',
                      controller: _contractor,
                      enabled: !_saving,
                      maxLength: 300,
                    ),
                    AppTextField(
                      key: const Key('project_contract_price'),
                      label: 'Harga kontrak (RM)',
                      controller: _price,
                      enabled: !_saving,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      validator: (value) =>
                          validateProjectMoney(value, isRequired: false),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                AppFormSection(
                  title: 'Tarikh',
                  icon: Icons.event_outlined,
                  children: [
                    _date('Tarikh SST / pelantikan', _award,
                        (value) => _award = value),
                    _date('Tarikh mula', _start, (value) => _start = value),
                    _date('Tarikh siap', _end, (value) => _end = value,
                        validator: (_) => _end.isNotEmpty &&
                                _start.isNotEmpty && _end.compareTo(_start) < 0
                            ? 'Tarikh siap mesti selepas tarikh mula.' : null),
                    _date('Tarikh siap selepas lanjutan masa (EOT)', _extended,
                        (value) => _extended = value,
                        validator: (_) {
                          if (_extended.isEmpty) return null;
                          if (_end.isEmpty) return 'Isi tarikh siap asal dahulu.';
                          return _extended.compareTo(_end) < 0
                              ? 'Tarikh lanjutan mesti selepas tarikh siap asal.'
                              : null;
                        }),
                  ],
                ),
                if (_error != null) ...[
                  const SizedBox(height: 16),
                  AppAlert(title: 'Belum disimpan', message: _error!,
                      type: AppAlertType.error),
                ],
                const SizedBox(height: 20),
                AppButton(
                  key: const Key('project_contract_save'),
                  label: 'Simpan maklumat kontrak',
                  icon: Icons.save_outlined,
                  isLoading: _saving,
                  onPressed: () => unawaited(_save()),
                ),
                const SizedBox(height: 12),
                AppButton(
                  label: 'Batal',
                  type: AppButtonType.secondary,
                  onPressed: _saving ? null : widget.onCancel,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
