import 'package:material_ui/material_ui.dart';

import '../services/correspondence_pdf_picker_service.dart';
import '../services/correspondence_pdf_upload_service.dart';

typedef CorrespondencePdfSubmit = Future<void> Function(
  CorrespondenceSelectedPdf pdf,
  CorrespondenceDocumentKind kind,
  String title,
);

class CorrespondencePdfUploadPanel extends StatefulWidget {
  final bool Function() allowsAccess;
  final bool Function()? allowsUpload;
  final bool isSimulation;
  final CorrespondencePdfSubmit? onUpload;

  const CorrespondencePdfUploadPanel({
    super.key,
    required this.allowsAccess,
    this.allowsUpload,
    this.isSimulation = true,
    this.onUpload,
  });

  @override
  State<CorrespondencePdfUploadPanel> createState() =>
      _CorrespondencePdfUploadPanelState();
}

class _CorrespondencePdfUploadPanelState
    extends State<CorrespondencePdfUploadPanel> {
  final _picker = const CorrespondencePdfPickerService();

  final _title = TextEditingController();

  CorrespondenceSelectedPdf? _selectedPdf;

  CorrespondenceDocumentKind _kind =
      CorrespondenceDocumentKind.original;

  bool _picking = false;
  bool _uploading = false;

  String? _error;
  String? _message;

  bool get _busy => _picking || _uploading;

  bool get _canAccess {
    try {
      return mounted && widget.allowsAccess();
    } catch (_) {
      return false;
    }
  }

  bool get _canUpload {
    try {
      return _canAccess &&
          !widget.isSimulation &&
          widget.allowsUpload?.call() == true &&
          widget.onUpload != null;
    } catch (_) {
      return false;
    }
  }

  Future<void> _pickPdf() async {
    if (!_canAccess || _busy) return;

    setState(() {
      _picking = true;
      _error = null;
      _message = null;
    });

    try {
      final result = await _picker.pickPdf();

      if (!mounted || !_canAccess) return;

      if (result == null) return;

      setState(() {
        _selectedPdf = result;

        if (_title.text.trim().isEmpty) {
          _title.text = result.fileName.substring(
            0,
            result.fileName.length - 4,
          );
        }

        _message = 'Fail PDF dipilih.';
      });
    } on CorrespondencePdfException catch (error) {
      if (!mounted || !_canAccess) return;

      setState(() {
        _error = error.message;
      });
    } catch (_) {
      if (!mounted || !_canAccess) return;

      setState(() {
        _error = 'Pemilihan fail tidak dapat diselesaikan.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _picking = false;

          if (!_canAccess) {
            _selectedPdf = null;
            _title.clear();
            _error = null;
            _message = null;
          }
        });
      }
    }
  }

  void _clearSelection() {
    if (_busy) return;

    setState(() {
      _selectedPdf = null;
      _title.clear();
      _error = null;
      _message = null;

      _kind = CorrespondenceDocumentKind.original;
    });
  }

  Future<void> _upload() async {
    if (!_canUpload || _busy) return;

    final pdf = _selectedPdf;
    final title = _title.text.trim();
    final submit = widget.onUpload;

    if (pdf == null || submit == null) return;

    if (title.isEmpty) {
      setState(() {
        _error = 'Masukkan tajuk dokumen.';
      });

      return;
    }

    try {
      CorrespondencePdfPickerService.validate(pdf);
    } on CorrespondencePdfException catch (error) {
      setState(() {
        _error = error.message;
      });

      return;
    }

    if (!_canUpload) return;

    setState(() {
      _uploading = true;
      _error = null;
      _message = null;
    });

    try {
      await submit(pdf, _kind, title);

      if (!mounted || !_canUpload) return;

      setState(() {
        _selectedPdf = null;
        _title.clear();

        _kind = CorrespondenceDocumentKind.original;

        _message = 'Dokumen berjaya dimuat naik.';
      });
    } on CorrespondencePdfUploadException catch (error) {
      if (!mounted || !_canAccess) return;

      setState(() {
        _error = error.message;
      });
    } catch (_) {
      if (!mounted || !_canAccess) return;

      setState(() {
        _error = 'Status muat naik tidak dapat disahkan.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _uploading = false;

          if (!_canUpload) {
            _selectedPdf = null;
            _title.clear();
            _error = null;
            _message = null;
          }
        });
      }
    }
  }

  @override
  void didUpdateWidget(
    covariant CorrespondencePdfUploadPanel oldWidget,
  ) {
    super.didUpdateWidget(oldWidget);

    if (!_canAccess ||
        oldWidget.isSimulation != widget.isSimulation) {
      _selectedPdf = null;
      _title.clear();
      _error = null;
      _message = null;
      _kind = CorrespondenceDocumentKind.original;
    }
  }

  @override
  void dispose() {
    _selectedPdf = null;
    _title.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_canAccess) {
      return const Text(
        'Akses dokumen tidak tersedia.',
      );
    }

    final pdf = _selectedPdf;
    final colors = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Muat Naik Dokumen PDF',
          style: TextStyle(
            fontWeight: FontWeight.w600,
          ),
        ),

        const SizedBox(height: 8),

        Text(
          widget.isSimulation
              ? 'MOD PRATONTON — Gunakan PDF ujian '
                  'tanpa maklumat sebenar. '
                  'Tiada penghantaran ke pelayan.'
              : 'Pilih dokumen PDF berkaitan surat ini.',
        ),

        const SizedBox(height: 8),

        const Text(
          'Format: PDF sahaja | Maksimum: 10 MiB',
        ),

        const SizedBox(height: 16),

        DropdownButtonFormField<
            CorrespondenceDocumentKind>(
          key: ValueKey(_kind),
          initialValue: _kind,
          decoration: const InputDecoration(
            labelText: 'Jenis dokumen',
          ),
          items: const [
            DropdownMenuItem(
              value: CorrespondenceDocumentKind.original,
              child: Text('Dokumen asal'),
            ),
            DropdownMenuItem(
              value: CorrespondenceDocumentKind.attachment,
              child: Text('Lampiran tambahan'),
            ),
          ],
          onChanged: _busy
              ? null
              : (value) {
                  if (!_canAccess || value == null) return;

                  setState(() {
                    _kind = value;
                  });
                },
        ),

        const SizedBox(height: 12),

        TextField(
          controller: _title,
          enabled: !_busy,
          decoration: const InputDecoration(
            labelText: 'Tajuk dokumen',
            hintText: 'Masukkan tajuk dokumen',
          ),
          onChanged: (_) {
            if (!_canAccess) return;

            setState(() {
              _error = null;
            });
          },
        ),

        const SizedBox(height: 16),

        OutlinedButton.icon(
          key: const Key('correspondence_pdf_pick'),
          onPressed: _busy ? null : _pickPdf,
          icon: const Icon(Icons.picture_as_pdf),
          label: Text(
            pdf == null
                ? 'Pilih Fail PDF'
                : 'Tukar Fail PDF',
          ),
        ),

        if (pdf != null) ...[
          const SizedBox(height: 12),

          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              border: Border.all(
                color: colors.outline,
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.picture_as_pdf,
                  color: colors.primary,
                  size: 32,
                ),

                const SizedBox(width: 12),

                Expanded(
                  child: Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.start,
                    children: [
                      Text(
                        pdf.fileName,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                        ),
                      ),

                      const SizedBox(height: 4),

                      Text(pdf.formattedSize),

                      const Text(
                        'Fail PDF dipilih',
                      ),
                    ],
                  ),
                ),

                IconButton(
                  tooltip: 'Buang pilihan fail',
                  onPressed:
                      _busy ? null : _clearSelection,
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
        ],

        if (_busy) ...[
          const SizedBox(height: 16),

          const LinearProgressIndicator(),

          const SizedBox(height: 8),

          Text(
            _picking
                ? 'Membaca fail PDF...'
                : 'Memproses muat naik...',
          ),
        ],

        if (_error != null) ...[
          const SizedBox(height: 12),

          Text(
            _error!,
            style: TextStyle(
              color: colors.error,
            ),
          ),
        ],

        if (_message != null) ...[
          const SizedBox(height: 12),

          Text(
            _message!,
            style: TextStyle(
              color: colors.primary,
            ),
          ),
        ],

        const SizedBox(height: 16),

        ElevatedButton.icon(
          key: const Key('correspondence_pdf_upload'),
          onPressed: !_canUpload ||
                  _busy ||
                  pdf == null ||
                  _title.text.trim().isEmpty
              ? null
              : _upload,
          icon: const Icon(Icons.cloud_upload_outlined),
          label: const Text('Muat Naik PDF'),
        ),

        if (!_canUpload) ...[
          const SizedBox(height: 8),

          Text(
            widget.isSimulation
                ? 'Muat naik sebenar dinyahaktifkan '
                    'untuk rekod simulasi.'
                : 'Muat naik dokumen belum dibenarkan.',
          ),
        ],
      ],
    );
  }
}
