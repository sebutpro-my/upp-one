import 'dart:async';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../../core/services/guarded_rpc_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../widgets/app_alert.dart';
import '../../../widgets/app_button.dart';
import '../../../widgets/app_card.dart';
import '../../../widgets/app_dropdown.dart';
import '../../../widgets/app_loading_state.dart';
import '../../../widgets/app_text_field.dart';
import '../../correspondence/controllers/correspondence_transaction_recovery.dart';
import '../../correspondence/widgets/correspondence_calendar_field.dart';
import '../../tasks/models/task_models.dart' show taskTimeLabel, taskToday;
import '../controllers/project_photo_uploads.dart';
import '../models/project_monitoring_models.dart';
import '../repositories/projects_repository.dart';
import '../services/project_photo_service.dart';

/// Document checklist and site visits. The server decides who may edit:
/// the project PIC, or any administration staff.
class ProjectMonitoringSection extends StatefulWidget {
  final String projectId;
  final int refreshToken;
  final ProjectsRepository repository;
  final ProjectPhotoService photos;
  final ProjectPhotoUploads uploads;
  final bool Function() allowsAccess;

  const ProjectMonitoringSection({
    super.key,
    required this.projectId,
    required this.refreshToken,
    required this.repository,
    required this.photos,
    required this.uploads,
    required this.allowsAccess,
  });

  @override
  State<ProjectMonitoringSection> createState() =>
      _ProjectMonitoringSectionState();
}

class _ProjectMonitoringSectionState extends State<ProjectMonitoringSection> {
  static const _photoLimit = 12;
  final _visitForm = GlobalKey<FormState>();
  final _notes = <ProjectDocumentKind, TextEditingController>{
    for (final kind in ProjectDocumentKind.values) kind: TextEditingController(),
  };
  final _attendees = TextEditingController();
  final _visitNote = TextEditingController();
  final _images = <String, Future<Uint8List>>{};
  ProjectMonitoring? _data;
  ProjectVisit? _editing;
  ProjectVisitKind? _kind;
  String? _requestId;
  String _date = '';
  bool _saving = false;
  bool _uploading = false;
  String? _message;
  bool _failed = false;

  bool get _busy => _saving || widget.uploads.isBusy;
  bool get _formOpen => _requestId != null;

  @override
  void initState() {
    super.initState();
    _uploading = widget.uploads.isBusy;
    widget.uploads.addListener(_onUploads);
    unawaited(_load());
  }

  void _onUploads() {
    if (!mounted) return;
    final finished = _uploading && !widget.uploads.isBusy;
    _uploading = widget.uploads.isBusy;
    setState(() {});
    if (finished) unawaited(_load());
  }

  @override
  void didUpdateWidget(covariant ProjectMonitoringSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.uploads != widget.uploads) {
      oldWidget.uploads.removeListener(_onUploads);
      _uploading = widget.uploads.isBusy;
      widget.uploads.addListener(_onUploads);
    }
    if (oldWidget.refreshToken != widget.refreshToken && !_busy) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_load());
      });
    }
  }

  @override
  void dispose() {
    widget.uploads.removeListener(_onUploads);
    for (final controller in _notes.values) {
      controller.dispose();
    }
    _attendees.dispose();
    _visitNote.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (!widget.allowsAccess()) return;
    try {
      final data = await widget.repository.monitoring(widget.projectId);
      if (!mounted) return;
      final previous = _data;
      setState(() {
        for (final item in data.documents) {
          final controller = _notes[item.kind]!;
          final saved = previous?.documents
              .where((old) => old.kind == item.kind).firstOrNull?.note ?? '';
          // Keep a note that is still being typed for another document.
          if (previous == null || controller.text.trim() == saved) {
            controller.text = item.note ?? '';
          }
        }
        _data = data;
      });
    } on RpcException catch (error) {
      if (mounted) _show(error.failure.message, failed: true);
    }
  }

  void _show(String message, {bool failed = false}) => setState(() {
    _message = message;
    _failed = failed;
  });

  /// Runs one change, then always reloads so the screen matches the server.
  Future<void> _run(Future<String> Function() action) async {
    if (_busy || !widget.allowsAccess()) return;
    widget.uploads.clearMessage();
    setState(() {
      _saving = true;
      _message = null;
    });
    String message;
    var failed = false;
    try {
      message = await action();
    } on RpcException catch (error) {
      message = error.failure.message;
      failed = true;
    } catch (_) {
      message = 'Perubahan gagal disimpan. Semak sambungan dan cuba lagi.';
      failed = true;
    }
    if (!mounted) return;
    await _load();
    if (!mounted) return;
    setState(() => _saving = false);
    if (message.isNotEmpty) _show(message, failed: failed);
  }

  static const _conflict =
      'Rekod ini baru diubah oleh pengguna lain. Semak maklumat terkini.';

  Future<void> _saveDocument(ProjectDocument item, bool complete) =>
      _run(() async {
        final controller = _notes[item.kind]!;
        final result = await widget.repository.setDocument(widget.projectId,
            item, complete: complete, note: controller.text);
        if (result.isConflict) return _conflict;
        return '${item.kind.label} dikemas kini.';
      });

  void _openVisit([ProjectVisit? visit]) => setState(() {
    _editing = visit;
    _requestId = CorrespondenceTransactionRecovery.newRequestId();
    _kind = visit?.kind;
    _date = visit?.visitDate ?? taskToday();
    _attendees.text = visit?.attendees ?? '';
    _visitNote.text = visit?.note ?? '';
    _message = null;
  });

  void _closeVisit() => setState(() {
    _editing = null;
    _requestId = null;
  });

  Future<void> _saveVisit() async {
    final requestId = _requestId;
    if (requestId == null || _visitForm.currentState?.validate() != true) {
      return;
    }
    await _run(() async {
      final data = {
        'kind': _kind!.code,
        'visit_date': _date,
        'attendees': _attendees.text.trim().isEmpty
            ? null : _attendees.text.trim(),
        'note': _visitNote.text.trim().isEmpty ? null : _visitNote.text.trim(),
      };
      final editing = _editing;
      final result = editing == null
          ? await widget.repository
              .addVisit(widget.projectId, requestId, data)
          : await widget.repository.updateVisit(editing, data);
      if (result.isConflict) return _conflict;
      _editing = null;
      _requestId = null;
      return editing == null
          ? 'Lawatan direkodkan. Anda boleh menambah gambar sekarang.'
          : 'Lawatan dikemas kini.';
    });
  }

  Future<void> _addPhotos(ProjectVisit visit) async {
    if (_busy || !widget.allowsAccess()) return;
    setState(() => _message = null);
    await widget.uploads.start(
      projectId: widget.projectId,
      visitId: visit.id,
      limit: _photoLimit - visit.photos.length,
      repository: widget.repository,
      photos: widget.photos,
    );
  }

  Future<void> _removePhoto(ProjectPhoto photo) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Buang gambar ini?'),
        content: const Text('Gambar yang dibuang tidak boleh dikembalikan.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Buang'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _run(() async {
      await widget.repository.removePhoto(photo.id);
      _images.remove(photo.path);
      try {
        await widget.photos.delete(photo.path);
      } catch (_) {
        // Already hidden from everyone; only the storage space remains used.
      }
      return 'Gambar dibuang.';
    });
  }

  Future<Uint8List> _image(ProjectPhoto photo) =>
      _images.putIfAbsent(photo.path, () => widget.photos.download(photo.path));

  void _openPhoto(ProjectPhoto photo) {
    unawaited(showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: InteractiveViewer(
                child: FutureBuilder<Uint8List>(
                  future: _image(photo),
                  builder: (context, snapshot) => snapshot.hasData
                      ? Image.memory(snapshot.data!, fit: BoxFit.contain)
                      : const SizedBox(height: 200),
                ),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Tutup'),
            ),
          ],
        ),
      ),
    ));
  }

  Widget _header(bool isDark, String title, String count) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(title, style: AppTypography.headingSmall(isDark)),
      const SizedBox(height: 4),
      Text(count, style: AppTypography.bodySmall(isDark)
          .copyWith(color: AppColors.secondaryText(isDark))),
      const SizedBox(height: 8),
      Divider(color: AppColors.border(isDark)),
    ],
  );

  Widget _document(bool isDark, ProjectDocument item, bool canEdit) {
    final controller = _notes[item.kind]!;
    final completedAt = item.completedAt;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CheckboxListTile(
            key: ValueKey('project_document_${item.kind.name}'),
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: item.isComplete,
            onChanged: canEdit && !_busy
                ? (value) => unawaited(_saveDocument(item, value ?? false))
                : null,
            title: Text(item.kind.label, style: AppTypography.label(isDark)),
            subtitle: Text(
              completedAt == null
                  ? 'Belum ada'
                  : 'Ada · ${taskTimeLabel(completedAt)}'
                      '${item.updatedByName == null ? '' : ' · ${item.updatedByName}'}',
              style: AppTypography.bodySmall(isDark)
                  .copyWith(color: AppColors.secondaryText(isDark)),
            ),
          ),
          if (canEdit) ...[
            AppTextField(
              key: ValueKey('project_document_note_${item.kind.name}'),
              label: 'Catatan',
              controller: controller,
              enabled: !_busy,
              maxLength: 1000,
              onChanged: (_) => setState(() {}),
            ),
            if (controller.text.trim() != (item.note ?? ''))
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: _busy
                      ? null
                      : () => unawaited(_saveDocument(item, item.isComplete)),
                  child: const Text('Simpan catatan'),
                ),
              ),
          ] else if (item.note != null)
            Text(item.note!, style: AppTypography.bodyMedium(isDark)),
        ],
      ),
    );
  }

  Widget _photoTile(bool isDark, ProjectPhoto photo, bool canEdit) => SizedBox(
    width: 104,
    height: 104,
    child: Stack(
      fit: StackFit.expand,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Material(
            color: AppColors.secondarySurface(isDark),
            child: InkWell(
              onTap: () => _openPhoto(photo),
              child: FutureBuilder<Uint8List>(
                future: _image(photo),
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return const Icon(Icons.broken_image_outlined,
                        semanticLabel: 'Gambar gagal dimuatkan');
                  }
                  if (!snapshot.hasData) return const SizedBox.shrink();
                  return Image.memory(snapshot.data!, fit: BoxFit.cover,
                      cacheWidth: 312, semanticLabel: 'Gambar lawatan',
                      errorBuilder: (context, error, stack) =>
                          const Icon(Icons.broken_image_outlined));
                },
              ),
            ),
          ),
        ),
        if (canEdit)
          Align(
            alignment: Alignment.topRight,
            child: IconButton.filledTonal(
              tooltip: 'Buang gambar',
              onPressed: _busy ? null : () => unawaited(_removePhoto(photo)),
              icon: const Icon(Icons.close, size: 18),
            ),
          ),
      ],
    ),
  );

  Widget _visit(bool isDark, ProjectVisit visit, bool canEdit) => Padding(
    padding: const EdgeInsets.only(top: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Divider(color: AppColors.border(isDark)),
        Text(visit.kind.label, style: AppTypography.label(isDark)),
        const SizedBox(height: 2),
        Text('${correspondenceDateDisplay(visit.visitDate)} · '
            '${visit.createdByName}',
            style: AppTypography.bodySmall(isDark)
                .copyWith(color: AppColors.secondaryText(isDark))),
        if (visit.attendees != null)
          Text('Hadir: ${visit.attendees}',
              style: AppTypography.bodyMedium(isDark)),
        if (visit.note != null)
          Text(visit.note!, style: AppTypography.bodyMedium(isDark)),
        if (visit.photos.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final photo in visit.photos)
                _photoTile(isDark, photo, canEdit),
            ],
          ),
        ],
        if (canEdit)
          Wrap(
            spacing: 8,
            children: [
              TextButton.icon(
                key: ValueKey('project_visit_photo_${visit.id}'),
                onPressed: _busy || visit.photos.length >= _photoLimit
                    ? null : () => unawaited(_addPhotos(visit)),
                icon: const Icon(Icons.add_a_photo_outlined),
                label: Text('Tambah gambar (${visit.photos.length}/$_photoLimit)'),
              ),
              TextButton.icon(
                onPressed: _busy ? null : () => _openVisit(visit),
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Kemas kini'),
              ),
            ],
          ),
      ],
    ),
  );

  Widget _visitEditor(bool isDark) => Form(
    key: _visitForm,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 12),
        Text(_editing == null ? 'Rekod lawatan baharu' : 'Kemas kini lawatan',
            style: AppTypography.label(isDark)),
        const SizedBox(height: 12),
        AppDropdown<ProjectVisitKind>(
          key: ValueKey('project_visit_kind_$_requestId'),
          label: 'Jenis',
          hint: 'Pilih jenis',
          isRequired: true,
          enabled: !_busy,
          initialValue: _kind,
          items: [
            for (final kind in ProjectVisitKind.values)
              DropdownMenuItem(value: kind,
                  child: Text(kind.label, overflow: TextOverflow.ellipsis)),
          ],
          onChanged: (value) => _kind = value,
        ),
        const SizedBox(height: 12),
        CorrespondenceCalendarField(
          value: _date,
          label: 'Tarikh lawatan',
          requiredField: true,
          canEdit: () => mounted && !_busy && widget.allowsAccess(),
          onChanged: (value) => setState(() => _date = value),
          validator: (_) => _date.isEmpty
              ? 'Tarikh lawatan wajib dipilih.'
              : _date.compareTo(taskToday()) > 0
                  ? 'Tarikh lawatan tidak boleh selepas hari ini.' : null,
        ),
        const SizedBox(height: 12),
        AppTextField(
          label: 'Yang hadir',
          controller: _attendees,
          enabled: !_busy,
          maxLength: 1000,
        ),
        const SizedBox(height: 12),
        AppTextField(
          key: const Key('project_visit_note'),
          label: 'Catatan lawatan',
          controller: _visitNote,
          enabled: !_busy,
          maxLines: 4,
          maxLength: 4000,
          keyboardType: TextInputType.multiline,
        ),
        const SizedBox(height: 12),
        AppButton(
          key: const Key('project_visit_save'),
          label: 'Simpan lawatan',
          icon: Icons.save_outlined,
          isLoading: _busy,
          onPressed: () => unawaited(_saveVisit()),
        ),
        const SizedBox(height: 8),
        AppButton(
          label: 'Batal',
          type: AppButtonType.secondary,
          onPressed: _busy ? null : _closeVisit,
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    if (!widget.allowsAccess()) return const SizedBox.shrink();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final data = _data;
    final uploads = widget.uploads;
    final uploadMessage = uploads.messageFor(widget.projectId);
    final progress = uploads.progressFor(widget.projectId);
    final message = _message ?? uploadMessage;
    final failed = _message == null ? uploads.failed : _failed;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (message != null) ...[
          AppAlert(
            title: failed ? 'Perlu perhatian' : 'Berjaya',
            message: message,
            type: failed ? AppAlertType.warning : AppAlertType.success,
            actionLabel: failed ? 'Muat semula' : null,
            onAction: failed && !_busy ? () => unawaited(_load()) : null,
          ),
          const SizedBox(height: 16),
        ],
        if (progress != null) ...[
          Text(progress, style: AppTypography.bodyMedium(isDark)),
          const SizedBox(height: 8),
          const LinearProgressIndicator(),
          const SizedBox(height: 16),
        ],
        if (data == null)
          message == null
              ? const AppLoadingState(
                  title: 'Memuatkan senarai semak', compact: true)
              : const SizedBox.shrink()
        else ...[
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _header(isDark, 'Senarai semak dokumen',
                    '${data.completeDocuments} daripada '
                    '${data.documents.length} lengkap'),
                for (final item in data.documents)
                  _document(isDark, item, data.canEdit),
              ],
            ),
          ),
          const SizedBox(height: 16),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _header(isDark, 'Pemantauan projek',
                    '${data.completeStages} daripada '
                    '${ProjectVisitKind.values.length} peringkat direkodkan'),
                for (final kind in ProjectVisitKind.values)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Row(
                      children: [
                        Icon(
                          data.visitCount(kind) > 0
                              ? Icons.check_circle : Icons.circle_outlined,
                          size: 20,
                          color: data.visitCount(kind) > 0
                              ? AppColors.statusSuccess(isDark)
                              : AppColors.secondaryText(isDark),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            data.visitCount(kind) > 1
                                ? '${kind.label} (${data.visitCount(kind)} kali)'
                                : kind.label,
                            style: AppTypography.bodyMedium(isDark),
                          ),
                        ),
                      ],
                    ),
                  ),
                if (data.canEdit && !_formOpen) ...[
                  const SizedBox(height: 16),
                  AppButton(
                    key: const Key('project_visit_add'),
                    label: 'Rekod lawatan',
                    icon: Icons.add,
                    onPressed: _busy ? null : () => _openVisit(),
                  ),
                ],
                if (data.canEdit && _formOpen) _visitEditor(isDark),
                for (final visit in data.visits)
                  _visit(isDark, visit, data.canEdit),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
      ],
    );
  }
}
