import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/services/guarded_rpc_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../widgets/app_alert.dart';
import '../../../widgets/app_button.dart';
import '../../../widgets/app_card.dart';
import '../../../widgets/app_dropdown.dart';
import '../../../widgets/app_error_state.dart';
import '../../../widgets/app_filter_stats.dart' show revealResults;
import '../../../widgets/app_form_section.dart';
import '../../../widgets/app_loading_state.dart';
import '../../../widgets/app_text_field.dart';
import '../../correspondence/widgets/correspondence_calendar_field.dart';
import '../../finance/models/finance_models.dart' show FinanceForms;
import '../../finance/pages/project_finance_section.dart';
import '../../finance/repositories/finance_repository.dart';
import '../../tasks/models/task_models.dart' show taskTimeLabel, taskToday;
import '../../tasks/pages/task_badges.dart' show TaskProgressBar;
import '../models/project_models.dart';
import '../controllers/project_photo_uploads.dart';
import '../repositories/projects_repository.dart';
import '../services/project_photo_service.dart';
import 'project_badges.dart';
import 'project_monitoring_section.dart';

class ProjectDetailPage extends StatefulWidget {
  final String projectId;
  final ProjectsRepository repository;
  final bool Function() allowsAccess;
  final ProjectPhotoService photos;
  final ProjectPhotoUploads uploads;
  final FinanceRepository? finance;
  final FinanceForms financeForms;
  final VoidCallback onBack;
  final ValueChanged<ProjectDetail> onEdit;
  final ValueChanged<ProjectDetail> onContract;

  const ProjectDetailPage({
    super.key,
    required this.projectId,
    required this.repository,
    required this.allowsAccess,
    required this.photos,
    required this.uploads,
    required this.finance,
    required this.financeForms,
    required this.onBack,
    required this.onEdit,
    required this.onContract,
  });

  @override
  State<ProjectDetailPage> createState() => _ProjectDetailPageState();
}

class _ProjectDetailPageState extends State<ProjectDetailPage> {
  final _formKey = GlobalKey<FormState>();
  final _financeKey = GlobalKey();
  final _planKey = GlobalKey();
  final _variationKey = GlobalKey();
  final _note = TextEditingController();
  ProjectDetail? _detail;
  RpcFailure? _loadError;
  ProjectAction? _action;
  List<ProjectPic>? _pics;
  String? _picId;
  ProjectPhase? _phase;
  double _progress = 0;
  bool _busy = false;
  String? _message;
  bool _messageIsError = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (!widget.allowsAccess()) return;
    setState(() {
      _busy = true;
      _loadError = null;
    });
    try {
      final detail = await widget.repository.get(widget.projectId);
      if (!mounted) return;
      setState(() {
        _busy = false;
        _detail = detail;
        if (!detail.actions.contains(_action)) _action = null;
        if (!detail.phaseOptions.contains(_phase)) _phase = null;
      });
    } on RpcException catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _detail = null;
        _action = null;
        _loadError = error.failure;
      });
    }
  }

  void _open(ProjectAction action) {
    final detail = _detail;
    if (_busy || detail == null || !widget.allowsAccess()) return;
    if (action == ProjectAction.edit) {
      widget.onEdit(detail);
      return;
    }
    if (action == ProjectAction.contract) {
      widget.onContract(detail);
      return;
    }
    setState(() {
      _action = action;
      _message = null;
      _note.clear();
      _picId = null;
      _phase = null;
      _progress = detail.record.progress.toDouble();
    });
    if (action == ProjectAction.pic) unawaited(_loadPics());
  }

  Future<void> _loadPics() async {
    try {
      final items = await widget.repository.pics();
      if (mounted) setState(() => _pics = items);
    } on RpcException catch (error) {
      if (mounted) {
        setState(() {
          _message = error.failure.message;
          _messageIsError = true;
        });
      }
    }
  }

  Future<void> _confirm() async {
    final project = _detail?.record;
    final action = _action;
    if (_busy || project == null || action == null || !widget.allowsAccess() ||
        _formKey.currentState?.validate() != true) {
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    final repository = widget.repository;
    final note = _note.text;
    try {
      final result = await switch (action) {
        ProjectAction.approve =>
          repository.review(project, approve: true, note: note),
        ProjectAction.returnProject =>
          repository.review(project, approve: false, note: note),
        ProjectAction.progress =>
          repository.updateProgress(project, _progress.round(), note),
        ProjectAction.phase => repository.changePhase(project, _phase!, note),
        ProjectAction.pic => repository.assignPic(project, _picId!, note),
        ProjectAction.note || ProjectAction.edit || ProjectAction.contract =>
          repository.addNote(project, note),
      };
      if (!mounted) return;
      if (!result.isConflict) {
        _note.clear();
        _action = null;
      }
      _messageIsError = result.isConflict;
      _message = result.isConflict
          ? 'Projek ini baru diubah oleh pengguna lain. Butiran terkini telah '
              'dimuatkan; sila semak sebelum mencuba lagi.'
          : 'Projek telah dikemas kini.';
      await _load();
    } on RpcException catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _message = error.failure.message;
        _messageIsError = true;
      });
    }
  }

  static IconData _icon(ProjectAction action) => switch (action) {
    ProjectAction.approve => Icons.check_circle_outline,
    ProjectAction.returnProject => Icons.undo,
    ProjectAction.progress => Icons.trending_up,
    ProjectAction.phase => Icons.sync_alt,
    ProjectAction.pic => Icons.person_outline,
    ProjectAction.edit => Icons.edit_outlined,
    ProjectAction.contract => Icons.handshake_outlined,
    ProjectAction.note => Icons.comment_outlined,
  };

  bool _noteRequired(ProjectAction action) =>
      action == ProjectAction.returnProject || action == ProjectAction.note ||
      (action == ProjectAction.phase &&
          (_phase == ProjectPhase.onHold || _phase == ProjectPhase.cancelled));

  Widget _field(bool isDark, String label, String? value) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppTypography.caption(isDark)
            .copyWith(color: AppColors.secondaryText(isDark))),
        const SizedBox(height: 2),
        Text(value == null || value.isEmpty ? '—' : value,
            style: AppTypography.bodyMedium(isDark)),
      ],
    ),
  );

  static String _date(String? value) =>
      value == null ? '' : correspondenceDateDisplay(value);

  static String _money(String? value) =>
      value == null ? '' : ProjectMoney.display(value);

  Widget _actionPanel(bool isDark, ProjectAction action, ProjectDetail detail) {
    final pics = [
      for (final item in _pics ?? const <ProjectPic>[])
        if (item.userId != detail.record.picUserId) item,
    ];
    return AppFormSection(
      key: ValueKey('project_panel_${action.name}'),
      title: action.label,
      icon: _icon(action),
      description: switch (action) {
        ProjectAction.phase when detail.record.progress < 100 =>
          'Status Siap boleh dipilih selepas kemajuan mencapai 100%.',
        ProjectAction.approve =>
          'Pastikan butiran, siling dan sumber peruntukan telah disemak.',
        _ => null,
      },
      children: [
        if (action == ProjectAction.progress)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Kemajuan fizikal: ${_progress.round()}%',
                  style: AppTypography.label(isDark)),
              Slider(
                key: const Key('project_progress_slider'),
                value: _progress,
                max: 100,
                divisions: 100,
                label: '${_progress.round()}%',
                onChanged: _busy
                    ? null : (value) => setState(() => _progress = value),
              ),
            ],
          ),
        if (action == ProjectAction.phase)
          AppDropdown<ProjectPhase>(
            key: const Key('project_phase_choice'),
            label: 'Status baharu',
            hint: 'Pilih status',
            isRequired: true,
            enabled: !_busy,
            initialValue: _phase,
            items: [
              for (final item in detail.phaseOptions)
                DropdownMenuItem(value: item, child: Text(item.label)),
            ],
            onChanged: (value) => setState(() => _phase = value),
          ),
        if (action == ProjectAction.pic)
          AppDropdown<String>(
            key: ValueKey('project_pic_${_pics?.length}'),
            label: 'PIC',
            hint: _pics == null
                ? 'Memuatkan senarai kakitangan...'
                : pics.isEmpty ? 'Tiada kakitangan lain' : 'Pilih PIC',
            helperText: 'PIC Pentadbiran tidak boleh memperakukan tuntutan, '
                'merekod APK/VO atau mengisi unjuran.',
            isRequired: true,
            enabled: !_busy,
            initialValue: _picId,
            items: [
              for (final item in pics)
                DropdownMenuItem(
                  value: item.userId,
                  child: Text('${item.fullName} · ${item.positionLabel}',
                      overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (value) => _picId = value,
          ),
        AppTextField(
          key: const Key('project_note'),
          label: action == ProjectAction.returnProject
              ? 'Perkara yang perlu dibetulkan' : 'Catatan',
          controller: _note,
          isRequired: _noteRequired(action),
          enabled: !_busy,
          maxLines: 4,
          maxLength: 4000,
          keyboardType: TextInputType.multiline,
        ),
        AppButton(
          key: const Key('project_action_confirm'),
          label: action.label,
          icon: _icon(action),
          isLoading: _busy,
          onPressed: () => unawaited(_confirm()),
        ),
        AppButton(
          label: 'Tutup',
          type: AppButtonType.secondary,
          onPressed: _busy ? null : () => setState(() => _action = null),
        ),
      ],
    );
  }

  Widget _section(bool isDark, String title, List<Widget> children) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: AppTypography.headingSmall(isDark)),
          ...children,
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    if (!widget.allowsAccess()) {
      return const Center(child: Text('Akses projek tidak tersedia.'));
    }
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final detail = _detail;
    if (detail == null) {
      final error = _loadError;
      if (error == null) {
        return const AppLoadingState(title: 'Memuatkan projek');
      }
      return SingleChildScrollView(
        child: AppErrorState(
          type: error == RpcFailure.notFound
              ? AppErrorType.notFound : AppErrorType.general,
          message: error.message,
          onRetry: () => unawaited(_load()),
          onBack: widget.onBack,
        ),
      );
    }
    final project = detail.record;
    final action = _action;
    final total = detail.fundings.fold(BigInt.zero,
        (sum, item) => sum + ProjectMoney.sen(item.amount));
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 860),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: widget.onBack,
                  icon: const Icon(Icons.arrow_back),
                  label: const Text('Kembali ke senarai'),
                ),
              ),
              const SizedBox(height: 8),
              if (_message != null) ...[
                AppAlert(
                  title: _messageIsError ? 'Perlu perhatian' : 'Berjaya',
                  message: _message!,
                  type: _messageIsError
                      ? AppAlertType.warning : AppAlertType.success,
                  actionLabel: _messageIsError ? 'Muat semula' : null,
                  onAction: _messageIsError && !_busy
                      ? () => unawaited(_load()) : null,
                ),
                const SizedBox(height: 16),
              ],
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(project.displayNo,
                        style: AppTypography.label(isDark)),
                    const SizedBox(height: 4),
                    Text(project.title,
                        style: AppTypography.headingMedium(isDark)),
                    const SizedBox(height: 12),
                    ProjectBadges(project: project),
                    _field(isDark, 'PIC', project.picName ?? 'Belum ditetapkan'),
                    _field(isDark, 'Tarikh siap semasa',
                        detail.deadlineLabel(taskToday()) ?? 'Belum ditetapkan'),
                    const SizedBox(height: 16),
                    TaskProgressBar(progress: project.progress),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (action != null) ...[
                Form(key: _formKey, child: _actionPanel(isDark, action, detail)),
                const SizedBox(height: 16),
              ] else if (detail.actions.isNotEmpty) ...[
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    for (final item in ProjectAction.values)
                      if (detail.actions.contains(item))
                        AppButton(
                          key: ValueKey('project_action_${item.name}'),
                          label: item.label,
                          icon: _icon(item),
                          fullWidth: false,
                          type: item == ProjectAction.approve
                              ? AppButtonType.primary : AppButtonType.secondary,
                          onPressed: _busy ? null : () => _open(item),
                        ),
                  ],
                ),
                const SizedBox(height: 16),
              ],
              if (widget.finance != null) ...[
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final (label, icon, target) in [
                      ('Ke Kewangan', Icons.account_balance_wallet_outlined,
                          _financeKey),
                      ('Ke Unjuran', Icons.timeline, _planKey),
                      ('Ke APK/VO', Icons.edit_document, _variationKey),
                    ])
                      ActionChip(
                        avatar: Icon(icon, size: 18),
                        label: Text(label),
                        onPressed: () => revealResults(target),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
              ],
              ProjectMonitoringSection(
                key: ValueKey('project_monitoring_${project.id}'),
                projectId: project.id,
                // A new PIC or status can change who may edit.
                refreshToken: project.version,
                repository: widget.repository,
                photos: widget.photos,
                uploads: widget.uploads,
                allowsAccess: widget.allowsAccess,
              ),
              if (widget.finance != null)
                KeyedSubtree(
                  key: _financeKey,
                  child: ProjectFinanceSection(
                  key: ValueKey('project_finance_${project.id}'),
                  planKey: _planKey,
                  variationKey: _variationKey,
                  projectId: project.id,
                  refreshToken: project.version,
                  repository: widget.finance!,
                  forms: widget.financeForms,
                  allowsAccess: widget.allowsAccess,
                  ),
                ),
              _section(isDark, 'Kos dan peruntukan', [
                _field(isDark, 'Kos keseluruhan / siling',
                    ProjectMoney.display(project.ceilingCost)),
                for (final item in detail.fundings)
                  _field(isDark, '${item.source.label} · ${item.year}',
                      ProjectMoney.display(item.amount)),
                _field(isDark, 'Jumlah peruntukan', ProjectMoney.displaySen(total)),
              ]),
              _section(isDark, 'Kontrak', [
                _field(isDark, 'Kaedah perolehan',
                    detail.procurementMethod?.label),
                _field(isDark, 'Kontraktor', detail.contractorName),
                _field(isDark, 'Harga kontrak', _money(detail.contractPrice)),
                _field(isDark, 'Tarikh SST / pelantikan', _date(detail.awardDate)),
                _field(isDark, 'Tarikh mula', _date(detail.startDate)),
                _field(isDark, 'Tarikh siap', _date(detail.plannedEndDate)),
                if (detail.extendedEndDate != null)
                  _field(isDark, 'Tarikh siap selepas EOT',
                      _date(detail.extendedEndDate)),
              ]),
              _section(isDark, 'Butiran projek', [
                _field(isDark, 'No. sebut harga / rujukan',
                    project.quotationNo),
                _field(isDark, 'No. sistem', project.referenceNo),
                _field(isDark, 'Kod projek', project.budgetCode),
                _field(isDark, 'Kategori',
                    '${detail.category.label} · ${detail.kind.label}'),
                _field(isDark, 'Pemilik / pelaksana',
                    '${detail.ownerAgency} / ${project.implementer}'),
                _field(isDark, 'Daerah / parlimen',
                    '${project.district} / ${detail.parliament ?? '—'}'),
                _field(isDark, 'Bangunan / institusi', detail.location),
                _field(isDark, 'Skop kerja', detail.scope),
                _field(isDark, 'Didaftarkan oleh',
                    '${detail.createdByName} · ${taskTimeLabel(project.createdAt)}'),
              ]),
              AppFormSection(
                title: 'Sejarah projek',
                icon: Icons.history,
                description: detail.eventsTotal > detail.events.length
                    ? '${detail.events.length} rekod terkini daripada '
                        '${detail.eventsTotal}' : null,
                children: [
                  for (final event in detail.events)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(event.label, style: AppTypography.label(isDark)),
                        const SizedBox(height: 2),
                        Text('${event.actorName} · '
                            '${taskTimeLabel(event.createdAt)}',
                            style: AppTypography.caption(isDark).copyWith(
                                color: AppColors.secondaryText(isDark))),
                        if (event.note != null) ...[
                          const SizedBox(height: 4),
                          Text(event.note!,
                              style: AppTypography.bodyMedium(isDark)),
                        ],
                      ],
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
