import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_typography.dart';
import '../../../widgets/app_card.dart';
import '../models/correspondence_models.dart';

/// Read-only synthetic detail view. No live RPC or fabricated audit events.
class CorrespondenceDetailPage extends StatelessWidget {
  final CorrespondenceRecord? record;
  final bool Function() allowsAccess;
  final VoidCallback onBack;

  const CorrespondenceDetailPage({super.key, required this.record,
    required this.allowsAccess, required this.onBack});

  String _status(LetterStatus value) => switch (value) {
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

  Widget _field(String label, String? value) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label),
      SelectableText(value == null || value.trim().isEmpty ? 'Tidak tersedia' : value),
    ]),
  );

  Widget _section(String title, List<Widget> children) => AppCard(
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(title), const Divider(), ...children,
    ]),
  );

  @override
  Widget build(BuildContext context) {
    final r = record;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final back = Align(alignment: Alignment.centerLeft, child: TextButton.icon(
      onPressed: onBack, icon: const Icon(Icons.arrow_back),
      label: const Text('Kembali'),
    ));
    if (r == null || !allowsAccess()) {
      return Column(children: [back, const Text('Rekod atau akses tidak tersedia.')]);
    }
    return ListView(padding: const EdgeInsets.all(20), children: [
      back,
      Text('Butiran Surat', style: AppTypography.headingLarge(isDark)),
      const Text('MOD SIMULASI — paparan baca sahaja. Tiada RPC sebenar.'),
      const SizedBox(height: 16),
      _section('Maklumat surat', [
        Text(r.subject, style: AppTypography.headingSmall(isDark)),
        const SizedBox(height: 12),
        _field('Jenis surat', r.direction == LetterDirection.incoming ? 'Surat Masuk' : 'Surat Keluar'),
        _field('Status', _status(r.status)),
        _field('Nombor pendaftaran', r.registrationNumber),
        _field('Nombor rujukan', r.referenceNumber),
        _field('Tarikh surat', r.letterDate),
        if (r.direction == LetterDirection.incoming) _field('Tarikh terima', r.receivedDate),
        if (r.direction == LetterDirection.outgoing) _field('Tarikh keluar', r.outgoingDate),
        _field('Pengirim', r.sender),
        _field('Penerima', r.recipient),
        _field('Kategori', r.category),
        _field('Keutamaan', switch (r.priority) {
          LetterPriority.normal => 'Biasa', LetterPriority.urgent => 'Segera',
          LetterPriority.critical => 'Kritikal',
        }),
        _field('Keterlihatan', r.visibility == LetterVisibility.restricted ? 'Terhad' : 'Biasa'),
        _field('Catatan', r.notes),
      ]),
      const SizedBox(height: 12),
      _section('Lampiran dokumen', [const Text('Belum tersedia — Fasa 3.')]),
      const SizedBox(height: 12),
      _section('Minit & PIC', [const Text('Belum tersedia — Modul 2.4H.')]),
      const SizedBox(height: 12),
      _section('Sejarah rekod', [
        _field('Rekod diwujudkan (UTC)', r.createdAt),
        _field('Kemas kini terakhir (UTC)', r.updatedAt),
        _field('Versi rekod', r.version.toString()),
        const Text('Maklumat masa daripada rekod simulasi. Sejarah audit penuh belum tersedia.'),
      ]),
    ]);
  }
}
