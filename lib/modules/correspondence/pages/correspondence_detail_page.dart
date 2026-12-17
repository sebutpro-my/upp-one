import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_typography.dart';
import '../../../widgets/app_card.dart';
import '../models/correspondence_models.dart';
import '../../../core/services/supabase_access_profile_service.dart';
import '../repositories/correspondence_form_recovery.dart';
import '../widgets/correspondence_pdf_upload_panel.dart';
import '../controllers/correspondence_pdf_preview_controller.dart';
import '../controllers/correspondence_document_access_controller.dart';
import '../widgets/correspondence_document_list_panel.dart';

/// Read-only synthetic detail view. No live RPC or fabricated audit events.
class CorrespondenceDetailPage extends StatelessWidget {
  final CorrespondenceRecord? record;
  final bool Function() allowsAccess;
  final VoidCallback onBack;
  final AccessSessionIdentity? identity;

  final CorrespondencePdfPreviewController? pdfPreviewController;

  final bool Function()? allowsDocumentView;
  final bool Function()? allowsDocumentPreview;

  final bool Function()? allowsAssignment;
  final bool Function()? allowsPicAction;
  final bool Function()? allowsIncomingClosure;

  final String? Function(int, String, String)? onIncomingAction;

  final List<JsonMap> minutes;
  final List<JsonMap> outgoingHistory;

  final bool Function(String)? allowsOutgoingAction;
  final String? Function(int, String, String)? onOutgoingAction;
  final String? Function(int, String, List<String>, String)? onAssign;

  const CorrespondenceDetailPage({
    super.key,
    required this.record,
    required this.allowsAccess,
    required this.onBack,
    this.identity,
    this.pdfPreviewController,
    this.allowsDocumentView,
    this.allowsDocumentPreview,
    this.allowsAssignment,
    this.minutes = const [],
    this.onAssign,
    this.allowsPicAction,
    this.allowsIncomingClosure,
    this.onIncomingAction,
    this.outgoingHistory = const [],
    this.allowsOutgoingAction,
    this.onOutgoingAction,
  });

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
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label),
        SelectableText(
          value == null || value.trim().isEmpty
              ? 'Tidak tersedia'
              : value,
        ),
      ],
    ),
  );

  Widget _section(String title, List<Widget> children) => AppCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title),
        const Divider(),
        ...children,
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final r = record;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final back = Align(
      alignment: Alignment.centerLeft,
      child: TextButton.icon(
        onPressed: onBack,
        icon: const Icon(Icons.arrow_back),
        label: const Text('Kembali'),
      ),
    );

    if (r == null || !allowsAccess()) {
      return Column(
        children: [
          back,
          const Text('Rekod atau akses tidak tersedia.'),
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        back,

        Text(
          'Butiran Surat',
          style: AppTypography.headingLarge(isDark),
        ),

        const Text('MOD SIMULASI — tiada RPC sebenar.'),

        const SizedBox(height: 16),

        _section('Maklumat surat', [
          Text(
            r.subject,
            style: AppTypography.headingSmall(isDark),
          ),

          const SizedBox(height: 12),

          _field(
            'Jenis surat',
            r.direction == LetterDirection.incoming
                ? 'Surat Masuk'
                : 'Surat Keluar',
          ),

          _field('Status', _status(r.status)),
          _field('Nombor pendaftaran', r.registrationNumber),
          _field('Nombor rujukan', r.referenceNumber),
          _field('Tarikh surat', r.letterDate),

          if (r.direction == LetterDirection.incoming)
            _field('Tarikh terima', r.receivedDate),

          if (r.direction == LetterDirection.outgoing)
            _field('Tarikh keluar', r.outgoingDate),

          _field('Pengirim', r.sender),
          _field('Penerima', r.recipient),
          _field('Kategori', r.category),

          _field(
            'Keutamaan',
            switch (r.priority) {
              LetterPriority.normal => 'Biasa',
              LetterPriority.urgent => 'Segera',
              LetterPriority.critical => 'Kritikal',
            },
          ),

          _field(
            'Keterlihatan',
            r.visibility == LetterVisibility.restricted
                ? 'Terhad'
                : 'Biasa',
          ),

          _field('Catatan', r.notes),
        ]),

        const SizedBox(height: 12),

        _section('Lampiran dokumen', [
          if (allowsDocumentView?.call() != true)
            const Text(
              'Akses dokumen tidak tersedia untuk peranan ini.',
            )
          else if (r.isArchived ||
              allowsDocumentPreview?.call() != true)
            const Text(
              'Pemilihan PDF tidak dibenarkan untuk '
              'peranan atau status surat ini.',
            )
          else
            CorrespondencePdfUploadPanel(
              key: ValueKey('pdf-preview-${r.id}'),

              recordId: r.id,

              previewController: pdfPreviewController,

              isSimulation: true,

              allowsAccess: () =>
                  allowsAccess() &&
                  allowsDocumentView?.call() == true &&
                  allowsDocumentPreview?.call() == true,

              allowsUpload: () => false,
            ),
          if (allowsDocumentView?.call() == true) ...[
            const SizedBox(height: 16),
            const Divider(),
            _SimulatedRegisteredDocuments(
              key: ValueKey('registered-documents-${r.id}'),
              recordId: r.id,
              allowsAccess: () =>
                  allowsAccess() &&
                  allowsDocumentView?.call() == true,
            ),
          ],
        ]),

        const SizedBox(height: 12),

        _section('Minit & PIC', [
          if (allowsAssignment?.call() == true)
            for (final minute in minutes) ...[
              _field(
                'Arahan minit',
                minute['instruction'] as String,
              ),

              _field(
                'PIC',
                (minute['pics'] as List).join(', '),
              ),

              _field(
                'Tarikh sasaran',
                minute['due'] as String?,
              ),

              _field(
                'Masa penetapan (UTC)',
                minute['created_at'] as String,
              ),

              const Divider(),
            ],

          if (identity != null &&
              allowsAssignment?.call() == true &&
              r.direction == LetterDirection.incoming &&
              const [
                LetterStatus.awaitingMinutes,
                LetterStatus.awaitingAction,
                LetterStatus.inProgress,
              ].contains(r.status))
            _AssignmentPreview(
              key: ValueKey(r.id),

              recordId: r.id,

              identity: identity!,

              version: r.version,

              onAssign: onAssign,

              assigned: minutes
                  .expand(
                    (m) => (m['pics'] as List)
                        .whereType<String>(),
                  )
                  .toSet(),

              allowsAccess: () =>
                  allowsAccess() &&
                  allowsAssignment?.call() == true,
            )
          else
            const Text(
              'Penetapan PIC tidak tersedia untuk '
              'peranan atau status surat ini.',
            ),
        ]),

        const SizedBox(height: 12),

        if (r.direction == LetterDirection.incoming &&
            (allowsPicAction?.call() == true ||
                allowsIncomingClosure?.call() == true))
          _section('Tindakan surat masuk (simulasi)', [
            const Text(
              'Pegawai Simulasi A ialah persona rekaan, '
              'bukan identiti akaun sebenar.',
            ),

            for (final minute in minutes)
              for (final pic
                  in (minute['pics'] as List)
                      .whereType<String>())
                if (allowsIncomingClosure?.call() == true ||
                    pic == 'Pegawai Simulasi A') ...[
                  _field('PIC tindakan', pic),

                  _field(
                    'Arahan tindakan',
                    minute['instruction'] as String?,
                  ),

                  _field(
                    'Status PIC',
                    pic != 'Pegawai Simulasi A'
                        ? 'Menunggu tindakan'
                        : switch (minute['action_steps']) {
                            1 => 'Dalam tindakan',
                            2 => 'Tugasan selesai',
                            _ => 'Menunggu tindakan',
                          },
                  ),

                  if (pic == 'Pegawai Simulasi A' &&
                      minute['action_notes'] != null)
                    _field(
                      'Catatan tindakan',
                      minute['action_notes'] as String?,
                    ),

                  if (minute['closure_instruction'] != null &&
                      allowsIncomingClosure?.call() == true)
                    _field(
                      'Pengesahan Ketua Unit',
                      minute['closure_instruction'] as String?,
                    ),
                ],

            if (!r.isArchived &&
                onIncomingAction != null &&
                const [
                  LetterStatus.awaitingAction,
                  LetterStatus.inProgress,
                ].contains(r.status)) ...[
              if (allowsPicAction?.call() == true &&
                  minutes.any(
                    (m) =>
                        (m['pics'] as List)
                            .contains('Pegawai Simulasi A') &&
                        m['action_steps'] != 2,
                  ))
                _IncomingActionForm(
                  key: ValueKey('${r.id}-pic-${r.version}'),

                  operation: minutes.any(
                    (m) =>
                        (m['pics'] as List)
                            .contains('Pegawai Simulasi A') &&
                        m['action_steps'] == 1,
                  )
                      ? 'finish'
                      : 'start',

                  allowed: () =>
                      allowsAccess() &&
                      allowsPicAction?.call() == true,

                  submit: (op, notes) =>
                      onIncomingAction!(
                    r.version,
                    op,
                    notes,
                  ),
                ),

              if (allowsIncomingClosure?.call() == true &&
                  r.status == LetterStatus.inProgress &&
                  minutes.isNotEmpty &&
                  minutes.every(
                    (m) =>
                        m['action_steps'] == 2 &&
                        (m['pics'] as List).length == 1 &&
                        (m['pics'] as List)
                            .contains('Pegawai Simulasi A'),
                  ))
                _IncomingActionForm(
                  key: ValueKey('${r.id}-close-${r.version}'),

                  operation: 'close',

                  allowed: () =>
                      allowsAccess() &&
                      allowsIncomingClosure?.call() == true,

                  submit: (op, notes) =>
                      onIncomingAction!(
                    r.version,
                    op,
                    notes,
                  ),
                ),
            ],
          ]),

        if (r.direction == LetterDirection.outgoing)
          _section('Aliran surat keluar (simulasi)', [
            const Text(
              'Rekod status sahaja — bukan tandatangan '
              'atau penghantaran sebenar.',
            ),

            for (final event in outgoingHistory) ...[
              _field(
                'Status tindakan',
                switch (event['status']) {
                  'under_review' => 'Dalam semakan',
                  'returned' => 'Dikembalikan',
                  'awaiting_signature' =>
                    'Menunggu tandatangan',
                  'signed' => 'Ditandatangani',
                  'sent' => 'Dihantar',
                  _ => 'Tidak tersedia',
                },
              ),

              _field(
                'Catatan aliran',
                event['notes'] as String?,
              ),

              _field(
                'Masa tindakan (UTC)',
                event['created_at'] as String?,
              ),

              const Divider(),
            ],

            if (!r.isArchived && onOutgoingAction != null)
              for (final operation in switch (r.status) {
                LetterStatus.draft ||
                LetterStatus.returned => const ['submit'],

                LetterStatus.underReview =>
                  const ['return', 'approve'],

                LetterStatus.awaitingSignature =>
                  const ['sign'],

                LetterStatus.signed => const ['send'],

                _ => const <String>[],
              })
                if (allowsOutgoingAction?.call(operation) ==
                    true)
                  _OutgoingActionForm(
                    key: ValueKey(
                      '${r.id}-${r.version}-$operation',
                    ),

                    operation: operation,

                    allowed: () =>
                        allowsAccess() &&
                        allowsOutgoingAction?.call(operation) ==
                            true,

                    submit: (notes) =>
                        onOutgoingAction!(
                      r.version,
                      operation,
                      notes,
                    ),
                  ),
          ]),

        _section('Sejarah rekod', [
          _field(
            'Rekod diwujudkan (UTC)',
            r.createdAt,
          ),

          _field(
            'Kemas kini terakhir (UTC)',
            r.updatedAt,
          ),

          _field(
            'Versi rekod',
            r.version.toString(),
          ),

          const Text(
            'Maklumat masa daripada rekod simulasi. '
            'Sejarah audit penuh belum tersedia.',
          ),
        ]),
      ],
    );
  }
}

/// Synthetic form only; no live assignment RPC.
class _AssignmentPreview extends StatefulWidget {
  final String recordId;
  final int version;
  final Set<String> assigned;

  final String? Function(
    int,
    String,
    List<String>,
    String,
  )? onAssign;

  final AccessSessionIdentity identity;
  final bool Function() allowsAccess;

  const _AssignmentPreview({
    super.key,
    required this.recordId,
    required this.identity,
    required this.allowsAccess,
    required this.version,
    required this.assigned,
    this.onAssign,
  });

  @override
  State<_AssignmentPreview> createState() =>
      _AssignmentPreviewState();
}

class _AssignmentPreviewState
    extends State<_AssignmentPreview> {
  static const _names = [
    'Pegawai Simulasi A',
    'Pegawai Simulasi B',
    'Pegawai Simulasi C',
  ];

  final _instruction = TextEditingController();
  final _due = TextEditingController();

  final Set<String> _selected = {};

  String _message = '';
  bool _saved = true;

  @override
  void initState() {
    super.initState();

    if (!widget.allowsAccess()) return;

    final draft = FileManagementRecovery.read(
      FileManagementRecovery.assignmentDraft,
      widget.identity,
    );

    if (draft == null ||
        draft['record_id'] != widget.recordId) {
      return;
    }

    final instruction = draft['instruction'];
    final due = draft['due'];
    final selected = draft['selected'];

    if (instruction is String &&
        instruction.runes.length <= 4000 &&
        due is String &&
        due.length <= 10 &&
        selected is List) {
      _instruction.text = instruction;
      _due.text = due;

      _selected.addAll(
        selected
            .whereType<String>()
            .where(_names.contains)
            .where(
              (name) => !widget.assigned.contains(name),
            ),
      );
    }
  }

  void _save() {
    if (!mounted || !widget.allowsAccess()) return;

    final saved = FileManagementRecovery.save(
      FileManagementRecovery.assignmentDraft,
      widget.identity,
      {
        'record_id': widget.recordId,
        'instruction': _instruction.text,
        'due': _due.text,
        'selected': _selected.toList(),
      },
    );

    setState(() {
      _saved = saved;
      _message = '';
    });
  }

  bool _validDate(String value) {
    if (value.isEmpty) return true;

    if (!RegExp(r'^\d{4}-\d{2}-\d{2}$')
        .hasMatch(value)) {
      return false;
    }

    final parsed = DateTime.tryParse(value);

    return parsed != null &&
        parsed.year >= 1 &&
        parsed.toIso8601String().substring(0, 10) ==
            value;
  }

  void _review({bool submit = false}) {
    if (!widget.allowsAccess()) return;

    final instruction = _instruction.text.trim();
    final due = _due.text.trim();

    setState(() {
      if (instruction.isEmpty ||
          instruction.runes.length > 4000) {
        _message =
            'Masukkan arahan minit '
            '(maksimum 4000 aksara).';
      } else if (_selected.isEmpty) {
        _message =
            'Pilih sekurang-kurangnya seorang PIC.';
      } else if (!_validDate(due)) {
        _message =
            'Tarikh sasaran tidak sah. '
            'Gunakan YYYY-MM-DD.';
      } else {
        if (!submit) {
          _message =
              'Borang sah. Sedia untuk disimpan.';
          return;
        }

        final save = widget.onAssign;

        if (save == null) {
          _message =
              'Fungsi simpan tidak tersedia.';
          return;
        }

        final error = save(
          widget.version,
          instruction,
          _selected.toList(),
          due,
        );

        if (error != null) {
          _message = error;
          return;
        }

        _instruction.clear();
        _due.clear();
        _selected.clear();

        FileManagementRecovery.clear(
          FileManagementRecovery.assignmentDraft,
        );

        _saved = true;

        _message =
            'Minit dan PIC simulasi berjaya disimpan.';
      }
    });
  }

  void _reset() {
    if (!widget.allowsAccess()) return;

    _instruction.clear();
    _due.clear();
    _selected.clear();

    FileManagementRecovery.clear(
      FileManagementRecovery.assignmentDraft,
    );

    setState(() {
      _message = '';
      _saved = true;
    });
  }

  @override
  void dispose() {
    _instruction.dispose();
    _due.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.allowsAccess()) {
      return const Text(
        'Akses penetapan tidak tersedia.',
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Borang minit simulasi — '
          'gunakan data rekaan sahaja.',
        ),

        const SizedBox(height: 12),

        TextField(
          controller: _instruction,
          maxLength: 4000,
          maxLines: 4,
          decoration: const InputDecoration(
            labelText: 'Minit / arahan *',
          ),
          onChanged: (_) => _save(),
        ),

        const Text(
          'Pilih PIC * '
          '(boleh lebih daripada seorang)',
        ),

        for (final name in _names)
          CheckboxListTile(
            title: Text(
              widget.assigned.contains(name)
                  ? '$name (sudah ditetapkan)'
                  : name,
            ),

            value: _selected.contains(name),

            onChanged: widget.assigned.contains(name)
                ? null
                : (value) {
                    if (!widget.allowsAccess()) return;

                    if (value == true) {
                      _selected.add(name);
                    } else {
                      _selected.remove(name);
                    }

                    _save();
                  },
          ),

        TextField(
          controller: _due,
          maxLength: 10,
          decoration: const InputDecoration(
            labelText: 'Tarikh sasaran (pilihan)',
            hintText: 'YYYY-MM-DD',
          ),
          onChanged: (_) => _save(),
        ),

        Text(
          _saved
              ? 'Input sementara dipulihkan dalam '
                  'sesi yang sama (30 minit).'
              : 'Input sementara tidak dapat '
                  'disimpan dalam pelayar.',
        ),

        if (_message.isNotEmpty)
          Text(_message),

        const SizedBox(height: 8),

        OutlinedButton(
          onPressed: () => _review(),
          child: const Text('Semak borang'),
        ),

        TextButton(
          onPressed: _reset,
          child: const Text('Set semula'),
        ),

        ElevatedButton(
          onPressed: widget.onAssign == null
              ? null
              : () => _review(submit: true),

          child: const Text(
            'Simpan minit & PIC (simulasi)',
          ),
        ),
      ],
    );
  }
}

class _IncomingActionForm extends StatefulWidget {
  final String operation;
  final bool Function() allowed;
  final String? Function(String, String) submit;

  const _IncomingActionForm({
    super.key,
    required this.operation,
    required this.allowed,
    required this.submit,
  });

  @override
  State<_IncomingActionForm> createState() =>
      _IncomingActionFormState();
}

class _IncomingActionFormState
    extends State<_IncomingActionForm> {
  final _notes = TextEditingController();

  String? _error;

  @override
  void dispose() {
    _notes.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.allowed()) {
      return const Text(
        'Akses tindakan tidak tersedia.',
      );
    }

    final label = switch (widget.operation) {
      'start' => 'Mula tindakan (simulasi)',
      'finish' => 'Selesaikan tugasan (simulasi)',
      _ => 'Sahkan surat selesai (simulasi)',
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.operation != 'start')
          TextField(
            controller: _notes,
            maxLength: 4000,
            maxLines: 3,

            decoration: InputDecoration(
              labelText: widget.operation == 'close'
                  ? 'Catatan pengesahan *'
                  : 'Catatan penyelesaian *',
            ),
          ),

        if (_error != null)
          Text(_error!),

        ElevatedButton(
          onPressed: () {
            if (!widget.allowed()) return;

            final error = widget.submit(
              widget.operation,
              _notes.text,
            );

            if (error != null && mounted) {
              setState(() => _error = error);
            }
          },

          child: Text(label),
        ),
      ],
    );
  }
}

class _OutgoingActionForm extends StatefulWidget {
  final String operation;
  final bool Function() allowed;
  final String? Function(String) submit;

  const _OutgoingActionForm({
    super.key,
    required this.operation,
    required this.allowed,
    required this.submit,
  });

  @override
  State<_OutgoingActionForm> createState() =>
      _OutgoingActionFormState();
}

class _OutgoingActionFormState
    extends State<_OutgoingActionForm> {
  final _notes = TextEditingController();

  String? _error;

  @override
  void dispose() {
    _notes.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.allowed()) {
      return const SizedBox.shrink();
    }

    final label = switch (widget.operation) {
      'submit' => 'Hantar untuk semakan',
      'return' => 'Kembalikan untuk pembetulan',
      'approve' => 'Lulus untuk tandatangan',
      'sign' => 'Rekod surat ditandatangani',
      'send' => 'Rekod surat dihantar',
      _ => 'Tindakan tidak tersedia',
    };

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _notes,
            maxLength: 4000,
            maxLines: 2,

            decoration: InputDecoration(
              labelText: 'Catatan: $label *',
            ),
          ),

          if (_error != null)
            Text(_error!),

          ElevatedButton(
            onPressed: () {
              if (!widget.allowed()) return;

              final error = widget.submit(
                _notes.text,
              );

              if (error != null && mounted) {
                setState(() => _error = error);
              }
            },

            child: Text('$label (simulasi)'),
          ),
        ],
      ),
    );
  }
}

// UI-only simulation. Never construct a live service or issue an RPC
// for a correspondence record supplied by the simulation module.
class _SimulatedRegisteredDocuments extends StatefulWidget {
  const _SimulatedRegisteredDocuments({
    super.key,
    required this.recordId,
    required this.allowsAccess,
  });

  final String recordId;
  final bool Function() allowsAccess;

  @override
  State<_SimulatedRegisteredDocuments> createState() =>
      _SimulatedRegisteredDocumentsState();
}

class _SimulatedRegisteredDocumentsState
    extends State<_SimulatedRegisteredDocuments> {
  late final CorrespondenceDocumentAccessController _controller;

  bool _hasAccess() => mounted && widget.allowsAccess();

  @override
  void initState() {
    super.initState();
    _controller = CorrespondenceDocumentAccessController.simulation(
      isContextActive: _hasAccess,
      canViewDocuments: _hasAccess,
    );
    _controller.selectCorrespondence(widget.recordId);
  }

  @override
  void didUpdateWidget(covariant _SimulatedRegisteredDocuments oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.recordId != widget.recordId) {
      _controller.selectCorrespondence(widget.recordId);
    } else {
      _controller.synchronizeAccess();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'MOD SIMULASI — senarai ini tidak membaca dokumen sebenar.',
        ),
        const SizedBox(height: 8),
        CorrespondenceDocumentListPanel(
          controller: _controller,
          isContextActive: _hasAccess,
          allowsDocumentAccess: false,
        ),
      ],
    );
  }
}
