import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_typography.dart';
import '../../../widgets/app_card.dart';
import '../controllers/correspondence_read_controllers.dart';
import '../models/correspondence_models.dart';
import '../models/correspondence_result_models.dart';
import '../repositories/supabase_correspondence_repository.dart';

// UPP ONE — Module 3.5B-3. Isolated, read-only live detail.
class CorrespondenceLiveDetailPage extends StatefulWidget {
  final String recordId;
  final CorrespondenceReadScope scope;
  final bool Function() allowsAccess;
  final VoidCallback onBack;

  const CorrespondenceLiveDetailPage({
    super.key,
    required this.recordId,
    required this.scope,
    required this.allowsAccess,
    required this.onBack,
  });

  @override
  State<CorrespondenceLiveDetailPage> createState() =>
      _CorrespondenceLiveDetailPageState();
}

class _CorrespondenceLiveDetailPageState
    extends State<CorrespondenceLiveDetailPage> {
  late final CorrespondenceDetailController _detail;

  @override
  void initState() {
    super.initState();
    final boundScope = widget.scope;
    final boundId = widget.recordId;
    _detail = CorrespondenceDetailController(
      CorrespondenceReadScope(
        identity: boundScope.identity,
        currentIdentity: boundScope.currentIdentity,
        allowsAccess: () => mounted &&
            identical(widget.scope, boundScope) &&
            widget.recordId == boundId &&
            boundScope.isCurrent && widget.allowsAccess(),
      ),
      SupabaseCorrespondenceRepository(),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _detail.canRead) {
        unawaited(_reload());
      }
    });
  }

  @override
  void didUpdateWidget(covariant CorrespondenceLiveDetailPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.scope, widget.scope) ||
        oldWidget.recordId != widget.recordId || !_detail.canRead) {
      _detail.invalidate();
    }
  }

  Future<void> _reload() async {
    if (!mounted || !_detail.canRead ||
        _detail.phase == CorrespondenceReadPhase.loading) {
      return;
    }
    await _detail.open(widget.recordId);
  }

  @override
  void dispose() {
    _detail.dispose();
    super.dispose();
  }

  static String _status(LetterStatus status) => switch (status) {
    LetterStatus.registered => 'Berdaftar',
    LetterStatus.awaitingMinutes => 'Menunggu minit',
    LetterStatus.awaitingAction => 'Menunggu tindakan',
    LetterStatus.inProgress => 'Dalam tindakan',
    LetterStatus.completed => 'Selesai',
    LetterStatus.cancelled => 'Dibatalkan',
    LetterStatus.draft => 'Draf',
    LetterStatus.underReview => 'Dalam semakan',
    LetterStatus.returned => 'Dikembalikan',
    LetterStatus.awaitingSignature => 'Menunggu tandatangan',
    LetterStatus.signed => 'Ditandatangani',
    LetterStatus.sent => 'Dihantar',
  };

  static String _assignmentStatus(AssignmentStatus status) => switch (status) {
    AssignmentStatus.pending => 'Menunggu tindakan',
    AssignmentStatus.inProgress => 'Dalam tindakan',
    AssignmentStatus.completed => 'Selesai',
    AssignmentStatus.revoked => 'Ditarik balik',
  };

  String _errorMessage(CorrespondenceError? error) => switch (error) {
    CorrespondenceError.accessDenied || CorrespondenceError.notFound =>
      'Rekod atau akses tidak tersedia.',
    CorrespondenceError.sessionChanged || CorrespondenceError.unauthenticated ||
      CorrespondenceError.recoveryRestricted => 'Sesi tidak dapat disahkan.',
    CorrespondenceError.timeout => 'Permintaan tamat masa. Sila cuba semula.',
    _ => 'Butiran surat tidak dapat dimuatkan. Sila cuba semula.',
  };

  Widget _field(String label, String? value) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label),
        SelectableText(value == null || value.trim().isEmpty
            ? 'Tidak tersedia' : value),
      ],
    ),
  );

  Widget _section(String title, List<Widget> children) => AppCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [Text(title), const Divider(), ...children],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return AnimatedBuilder(
      animation: _detail,
      builder: (context, _) {
        final active = widget.allowsAccess() && _detail.canRead;
        final record = active ? _detail.record : null;
        final workflow = active ? _detail.workflow : null;
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: widget.onBack,
                icon: const Icon(Icons.arrow_back),
                label: const Text('Kembali ke senarai surat'),
              ),
            ),
            Text('Butiran Surat', style: AppTypography.headingLarge(dark)),
            const SizedBox(height: 8),
            const Text('MOD BACAAN SEBENAR — tiada perubahan data.'),
            const SizedBox(height: 12),
            if (!active)
              const Text('Rekod atau akses tidak tersedia.')
            else if (_detail.phase == CorrespondenceReadPhase.loading ||
                _detail.phase == CorrespondenceReadPhase.idle)
              const Center(child: CircularProgressIndicator())
            else if (_detail.phase != CorrespondenceReadPhase.ready ||
                record == null || workflow == null ||
                record.id != widget.recordId || workflow.id != record.id ||
                workflow.version != record.version || workflow.status != record.status) ...[
              Text(_errorMessage(_detail.error)),
              OutlinedButton(onPressed: _reload, child: const Text('Cuba semula')),
            ] else ...[
              OutlinedButton.icon(
                onPressed: _reload,
                icon: const Icon(Icons.refresh),
                label: const Text('Muat semula'),
              ),
              _section('Maklumat surat', [
                _field('Tajuk', record.subject),
                _field('Jenis surat', record.direction == LetterDirection.incoming
                    ? 'Surat Masuk' : 'Surat Keluar'),
                _field('Status', _status(record.status)),
                _field('Nombor pendaftaran', record.registrationNumber),
                _field('Nombor rujukan', record.referenceNumber),
                _field('Tarikh surat', record.letterDate),
                if (record.direction == LetterDirection.incoming)
                  _field('Tarikh terima', record.receivedDate),
                if (record.direction == LetterDirection.outgoing)
                  _field('Tarikh keluar', record.outgoingDate),
                _field('Kategori', record.category),
                _field('Keutamaan', switch (record.priority) {
                  LetterPriority.normal => 'Biasa',
                  LetterPriority.urgent => 'Segera',
                  LetterPriority.critical => 'Kritikal',
                }),
                _field('Keterlihatan', record.visibility == LetterVisibility.restricted
                    ? 'Terhad' : 'Biasa'),
                if (record.hasDetailAccess) ...[
                  _field('Pengirim', record.sender),
                  _field('Penerima', record.recipient),
                  _field('Catatan', record.notes),
                ] else
                  const Text('Maklumat terperinci tidak tersedia untuk akses ini.'),
                _field('Arkib', record.isArchived ? 'Ya' : 'Tidak'),
                _field('Versi rekod', record.version.toString()),
                _field('Kemas kini (UTC)', record.updatedAt),
              ]),
              const SizedBox(height: 12),
              if (record.hasDetailAccess) ...[
                _section('Minit yang tersedia', [
                  if (workflow.minutes.isEmpty) const Text('Tiada minit tersedia.'),
                  for (final minute in workflow.minutes) ...[
                    _field('Arahan minit', minute.instruction),
                    _field('Masa rekod (UTC)', minute.createdAt),
                    const Divider(),
                  ],
                ]),
                const SizedBox(height: 12),
                _section('Penetapan PIC yang tersedia', [
                  if (workflow.assignments.isEmpty)
                    const Text('Tiada penetapan tersedia.'),
                  for (final assignment in workflow.assignments) ...[
                    _field('ID pengguna PIC', assignment.assigneeUserId),
                    _field('Arahan', assignment.instruction),
                    _field('Status tindakan', _assignmentStatus(assignment.status)),
                    _field('Tarikh sasaran', assignment.dueDate),
                    _field('Catatan tindakan', assignment.resolutionNotes),
                    _field('Versi penetapan', assignment.version.toString()),
                    const Divider(),
                  ],
                ]),
              ] else
                const Text('Maklumat minit dan PIC tidak dipaparkan untuk akses ini.'),
              const SizedBox(height: 12),
              const Text('Akses dokumen dan tindakan workflow sebenar belum diintegrasikan.'),
            ],
          ],
        );
      },
    );
  }
}
