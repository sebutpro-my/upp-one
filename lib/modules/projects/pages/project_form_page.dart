import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/services/guarded_rpc_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../widgets/app_alert.dart';
import '../../../widgets/app_button.dart';
import '../../../widgets/app_dropdown.dart';
import '../../../widgets/app_form_section.dart';
import '../../../widgets/app_text_field.dart';
import '../models/project_models.dart';
import '../repositories/projects_repository.dart';

String? validateProjectMoney(String? value, {bool isRequired = true}) {
  if (value == null || value.trim().isEmpty) {
    return isRequired ? 'Amaun wajib diisi.' : null;
  }
  return ProjectMoney.normalize(value) == null
      ? 'Masukkan amaun seperti 250000 atau 250,000.50.' : null;
}

/// Register a project from [draft], or edit [existing] when supplied.
class ProjectFormPage extends StatefulWidget {
  final ProjectsRepository repository;
  final ProjectDraft draft;
  final ProjectDetail? existing;
  final bool Function() allowsAccess;
  final ValueChanged<String> onSaved;
  final VoidCallback onCancel;

  const ProjectFormPage({
    super.key,
    required this.repository,
    required this.draft,
    required this.allowsAccess,
    required this.onSaved,
    required this.onCancel,
    this.existing,
  });

  @override
  State<ProjectFormPage> createState() => _ProjectFormPageState();
}

class _ProjectFormPageState extends State<ProjectFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _controllers = <TextEditingController>[];
  late final _title = _controller(_draft.title);
  late final _quotation = _controller(_draft.quotationNo);
  late final _budgetCode = _controller(_draft.budgetCode);
  late final _owner = _controller(_draft.ownerAgency);
  late final _otherImplementer = _controller(_draft.otherImplementer);
  late final _location = _controller(_draft.location);
  late final _scope = _controller(_draft.scope);
  late final _ceiling = _controller(_draft.ceilingCost);
  late final List<TextEditingController> _amounts = [
    for (final item in _draft.fundings) _controller(item.amount),
  ];
  bool _saving = false;
  String? _error;

  ProjectDraft get _draft => widget.draft;
  bool get _editing => widget.existing != null;
  bool get _locked => _saving || _draft.outcomeUnknown;

  TextEditingController _controller(String text) {
    final controller = TextEditingController(text: text);
    _controllers.add(controller);
    return controller;
  }

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !widget.allowsAccess()) return;
    if (!_draft.outcomeUnknown) {
      if (_formKey.currentState?.validate() != true) return;
      if (_draft.hasDuplicateFunding) {
        setState(() => _error =
            'Sumber yang sama dimasukkan dua kali untuk tahun yang sama.');
        return;
      }
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final existing = widget.existing;
      final result = existing == null
          ? await widget.repository.create(_draft)
          : await widget.repository.update(existing.record, _draft);
      if (!mounted) return;
      if (result.isConflict) {
        setState(() {
          _saving = false;
          _error = 'Projek ini telah diubah oleh pengguna lain. '
              'Tekan Batal dan buka semula butiran terkini.';
        });
        return;
      }
      widget.onSaved(result.id);
    } on RpcException catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        if (!_editing) {
          // Only a definite server rejection resolves an unknown save.
          _draft.outcomeUnknown = error.failure == RpcFailure.outcomeUnknown ||
              (_draft.outcomeUnknown &&
                  error.failure != RpcFailure.invalidInput);
        }
        _error = _draft.outcomeUnknown
            ? 'Sambungan terputus semasa menyimpan. Tekan Sahkan simpanan; '
                'projek tidak akan didaftarkan dua kali.'
            : error.failure.message;
      });
    }
  }

  List<int> _years(int selected) {
    final current = DateTime.now().year;
    return {for (var year = current + 2; year >= current - 6; year--) year,
      selected}.toList()..sort((a, b) => b.compareTo(a));
  }

  List<DropdownMenuItem<T>> _options<T extends ProjectCode>(List<T> values) => [
    for (final item in values)
      DropdownMenuItem(value: item, child: Text(item.label)),
  ];

  List<DropdownMenuItem<String>> _texts(List<String> values) => [
    for (final item in values) DropdownMenuItem(value: item, child: Text(item)),
  ];

  Widget _funding(bool isDark, int index) {
    final item = _draft.fundings[index];
    return Column(
      key: ObjectKey(item),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text('Peruntukan ${index + 1}',
                style: AppTypography.label(isDark))),
            if (_draft.fundings.length > 1)
              IconButton(
                tooltip: 'Buang peruntukan ${index + 1}',
                onPressed: _locked ? null : () => setState(() {
                  _draft.fundings.removeAt(index);
                  _amounts.removeAt(index);
                }),
                icon: const Icon(Icons.delete_outline),
              ),
          ],
        ),
        AppDropdown<FundingSource>(
          key: ValueKey('project_source_$index'),
          label: 'Sumber',
          hint: 'Pilih sumber',
          isRequired: true,
          enabled: !_locked,
          initialValue: item.source,
          items: _options(FundingSource.values),
          onChanged: (value) => item.source = value,
        ),
        const SizedBox(height: 12),
        AppDropdown<int>(
          label: 'Tahun peruntukan',
          enabled: !_locked,
          initialValue: item.year,
          items: [
            for (final year in _years(item.year))
              DropdownMenuItem(value: year, child: Text('$year')),
          ],
          onChanged: (value) {
            if (value != null) item.year = value;
          },
        ),
        const SizedBox(height: 12),
        AppTextField(
          key: ValueKey('project_amount_$index'),
          label: 'Amaun (RM)',
          controller: _amounts[index],
          isRequired: true,
          enabled: !_locked,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          validator: validateProjectMoney,
          onChanged: (value) => setState(() => item.amount = value),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final total = _draft.fundingTotal;
    final ceiling = ProjectMoney.normalize(_draft.ceilingCost);
    final exceeds = total != null && ceiling != null &&
        total > ProjectMoney.sen(ceiling);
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
                Text(_editing ? 'Kemas Kini Projek' : 'Daftar Projek',
                    style: AppTypography.headingLarge(isDark)),
                const SizedBox(height: 8),
                Text('Butiran dan peruntukan akan dihantar kepada Ketua Unit '
                    'dan Pengurusan untuk kelulusan.',
                    style: AppTypography.bodyMedium(isDark)),
                const SizedBox(height: 16),
                AppFormSection(
                  title: 'Maklumat projek',
                  icon: Icons.work_outline,
                  children: [
                    AppTextField(
                      key: const Key('project_title'),
                      label: 'Nama projek',
                      controller: _title,
                      isRequired: true,
                      enabled: !_locked,
                      maxLines: 3,
                      maxLength: 500,
                      validator: (value) => (value ?? '').trim().contains('\n')
                          ? 'Nama projek mesti dalam satu baris.' : null,
                      onChanged: (value) => _draft.title = value,
                    ),
                    if (!_editing)
                      AppDropdown<int>(
                        key: const Key('project_year'),
                        label: 'Tahun daftar',
                        helperText: 'Digunakan dalam nombor rujukan projek.',
                        enabled: !_locked,
                        initialValue: _draft.year,
                        items: [
                          for (final year in _years(_draft.year))
                            DropdownMenuItem(value: year, child: Text('$year')),
                        ],
                        onChanged: (value) {
                          if (value != null) _draft.year = value;
                        },
                      ),
                    AppTextField(
                      key: const Key('project_quotation'),
                      label: 'No. sebut harga / rujukan',
                      helperText: 'Boleh diisi kemudian. Digunakan sebagai '
                          'nombor utama projek.',
                      controller: _quotation,
                      enabled: !_locked,
                      maxLength: 100,
                      onChanged: (value) => _draft.quotationNo = value,
                    ),
                    AppTextField(
                      label: 'Kod projek',
                      hint: 'Contoh: 73002',
                      controller: _budgetCode,
                      enabled: !_locked,
                      maxLength: 50,
                      onChanged: (value) => _draft.budgetCode = value,
                    ),
                    AppDropdown<ProjectKind>(
                      label: 'Baharu / sambungan',
                      enabled: !_locked,
                      initialValue: _draft.kind,
                      items: _options(ProjectKind.values),
                      onChanged: (value) {
                        if (value != null) _draft.kind = value;
                      },
                    ),
                    AppDropdown<ProjectCategory>(
                      label: 'Jenis kategori',
                      enabled: !_locked,
                      initialValue: _draft.category,
                      items: _options(ProjectCategory.values),
                      onChanged: (value) {
                        if (value != null) _draft.category = value;
                      },
                    ),
                    AppTextField(
                      label: 'Skop kerja',
                      controller: _scope,
                      enabled: !_locked,
                      maxLines: 4,
                      maxLength: 4000,
                      keyboardType: TextInputType.multiline,
                      onChanged: (value) => _draft.scope = value,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                AppFormSection(
                  title: 'Agensi dan lokasi',
                  icon: Icons.location_on_outlined,
                  children: [
                    AppTextField(
                      label: 'Pemilik',
                      controller: _owner,
                      isRequired: true,
                      enabled: !_locked,
                      maxLength: 100,
                      onChanged: (value) => _draft.ownerAgency = value,
                    ),
                    AppDropdown<String>(
                      key: const Key('project_implementer'),
                      label: 'Pelaksana',
                      enabled: !_locked,
                      initialValue: _draft.implementer,
                      items: const [
                        DropdownMenuItem(value: 'JAINJ', child: Text('JAINJ')),
                        DropdownMenuItem(value: 'JKR', child: Text('JKR')),
                        DropdownMenuItem(
                          value: ProjectDraft.otherImplementerCode,
                          child: Text('Lain-lain'),
                        ),
                      ],
                      onChanged: (value) {
                        if (value != null) {
                          setState(() => _draft.implementer = value);
                        }
                      },
                    ),
                    if (_draft.implementer == ProjectDraft.otherImplementerCode)
                      AppTextField(
                        label: 'Nama pelaksana',
                        controller: _otherImplementer,
                        isRequired: true,
                        enabled: !_locked,
                        maxLength: 100,
                        onChanged: (value) => _draft.otherImplementer = value,
                      ),
                    AppDropdown<String>(
                      key: const Key('project_district'),
                      label: 'Daerah',
                      hint: 'Pilih daerah',
                      isRequired: true,
                      enabled: !_locked,
                      initialValue: _draft.district,
                      items: _texts(projectDistricts),
                      onChanged: (value) => _draft.district = value,
                    ),
                    AppDropdown<String>(
                      label: 'Parlimen',
                      hint: 'Pilih parlimen',
                      enabled: !_locked,
                      initialValue: _draft.parliament,
                      items: _texts([
                        ...projectParliaments,
                        if (_draft.parliament != null &&
                            !projectParliaments.contains(_draft.parliament))
                          _draft.parliament!,
                      ]),
                      onChanged: (value) => _draft.parliament = value,
                    ),
                    AppTextField(
                      label: 'Bangunan / institusi',
                      controller: _location,
                      enabled: !_locked,
                      maxLength: 300,
                      onChanged: (value) => _draft.location = value,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                AppFormSection(
                  title: 'Kos dan sumber peruntukan',
                  icon: Icons.account_balance_wallet_outlined,
                  description: 'Tambah satu baris bagi setiap sumber dan tahun.',
                  children: [
                    AppTextField(
                      key: const Key('project_ceiling'),
                      label: 'Kos keseluruhan / siling (RM)',
                      controller: _ceiling,
                      isRequired: true,
                      enabled: !_locked,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      validator: validateProjectMoney,
                      onChanged: (value) =>
                          setState(() => _draft.ceilingCost = value),
                    ),
                    for (var i = 0; i < _draft.fundings.length; i++)
                      _funding(isDark, i),
                    OutlinedButton.icon(
                      key: const Key('project_add_funding'),
                      onPressed: _locked || _draft.fundings.length >= 60
                          ? null : () => setState(() {
                        _draft.fundings.add(
                            FundingDraft(year: _draft.fundings.last.year));
                        _amounts.add(_controller(''));
                      }),
                      icon: const Icon(Icons.add),
                      label: const Text('Tambah sumber atau tahun'),
                    ),
                    Text(
                      'Jumlah peruntukan: '
                      '${total == null ? '—' : ProjectMoney.displaySen(total)}',
                      style: AppTypography.label(isDark),
                    ),
                    if (exceeds)
                      Text(
                        'Jumlah peruntukan melebihi siling. Semak sebelum menyimpan.',
                        style: AppTypography.bodySmall(isDark).copyWith(
                            color: AppColors.statusWarning(isDark)),
                      ),
                  ],
                ),
                if (_error != null) ...[
                  const SizedBox(height: 16),
                  AppAlert(
                    title: 'Belum disimpan',
                    message: _error!,
                    type: AppAlertType.error,
                  ),
                ],
                const SizedBox(height: 20),
                AppButton(
                  key: const Key('project_save'),
                  label: _draft.outcomeUnknown
                      ? 'Sahkan simpanan'
                      : 'Hantar untuk kelulusan',
                  icon: Icons.save_outlined,
                  isLoading: _saving,
                  onPressed: () => unawaited(_save()),
                ),
                const SizedBox(height: 12),
                AppButton(
                  label: 'Batal',
                  type: AppButtonType.secondary,
                  onPressed: _locked ? null : widget.onCancel,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
