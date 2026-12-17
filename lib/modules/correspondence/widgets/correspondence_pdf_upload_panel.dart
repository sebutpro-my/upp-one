import 'package:material_ui/material_ui.dart';

import '../controllers/correspondence_pdf_preview_controller.dart';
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

  final CorrespondencePdfPreviewController? previewController;

  final String? recordId;

  const CorrespondencePdfUploadPanel({
    super.key,
    required this.allowsAccess,
    this.allowsUpload,
    this.isSimulation = true,
    this.onUpload,
    this.previewController,
    this.recordId,
  });

  @override
  State<CorrespondencePdfUploadPanel> createState() =>
      _CorrespondencePdfUploadPanelState();
}

class _CorrespondencePdfUploadPanelState
    extends State<CorrespondencePdfUploadPanel> {
  final _title = TextEditingController();

  late CorrespondencePdfPreviewController _controller;

  bool _ownsController = false;

  bool _uploading = false;

  String? _uploadError;

  String? _uploadMessage;

  String get _recordId =>
      widget.recordId ?? 'local-preview';

  bool get _canAccess {
    try {
      return mounted && widget.allowsAccess();
    } catch (_) {
      return false;
    }
  }

  bool get _busy =>
      _controller.isPicking || _uploading;

  bool get _canUpload {
    try {
      return _canAccess &&
          !widget.isSimulation &&
          widget.previewController != null &&
          widget.recordId != null &&
          _controller.recordId == _recordId &&
          widget.allowsUpload?.call() == true &&
          widget.onUpload != null;
    } catch (_) {
      return false;
    }
  }

  @override
  void initState() {
    super.initState();

    _attachController();
  }

  void _attachController() {
    final supplied = widget.previewController;

    _ownsController = supplied == null;

    _controller = supplied ??
        CorrespondencePdfPreviewController(
          isSameSession: () =>
              mounted && _canAccess,
        );

    if (_canAccess) {
      _controller.openRecord(_recordId);
    }

    _controller.addListener(_onControllerChanged);

    _syncTitle();
  }

  void _detachController() {
    _controller.removeListener(_onControllerChanged);

    if (_ownsController) {
      _controller.dispose();
    }
  }

  void _syncTitle() {
    final nextTitle =
        _canAccess &&
                _controller.recordId == _recordId
            ? _controller.title
            : '';

    if (_title.text == nextTitle) {
      return;
    }

    _title.value = TextEditingValue(
      text: nextTitle,
      selection: TextSelection.collapsed(
        offset: nextTitle.length,
      ),
    );
  }

  void _onControllerChanged() {
    if (!mounted) return;

    _syncTitle();

    setState(() {});
  }

  @override
  void didUpdateWidget(
    covariant CorrespondencePdfUploadPanel oldWidget,
  ) {
    super.didUpdateWidget(oldWidget);

    final controllerChanged = !identical(
      oldWidget.previewController,
      widget.previewController,
    );

    final recordChanged =
        oldWidget.recordId != widget.recordId;

    final modeChanged =
        oldWidget.isSimulation != widget.isSimulation;

    if (controllerChanged ||
        recordChanged ||
        modeChanged) {
      _detachController();

      _uploadError = null;
      _uploadMessage = null;

      _attachController();

      return;
    }

    if (_canAccess) {
      _controller.openRecord(_recordId);
    }

    _syncTitle();
  }

  Future<void> _pickPdf() async {
    if (!_canAccess || _busy) return;

    if (!_controller.openRecord(_recordId)) {
      return;
    }

    setState(() {
      _uploadError = null;
      _uploadMessage = null;
    });

    await _controller.pickPdf(
      recordId: _recordId,
      allowsAccess: () => _canAccess,
    );
  }

  void _updateTitle(String value) {
    if (!_canAccess || _busy) return;

    _uploadError = null;

    _controller.updateTitle(
      recordId: _recordId,
      value: value,
    );
  }

  void _updateKind(
    CorrespondenceDocumentKind? value,
  ) {
    if (!_canAccess ||
        _busy ||
        value == null) {
      return;
    }

    _controller.updateKind(
      recordId: _recordId,
      value: value,
    );
  }

  void _clearSelection() {
    if (!_canAccess || _busy) return;

    _uploadError = null;
    _uploadMessage = null;

    _controller.clearSelection(
      recordId: _recordId,
    );
  }

  Future<void> _upload() async {
    if (!_canUpload || _busy) return;

    final controller = _controller;
    final recordId = _recordId;

    final pdf = controller.selectedPdf;

    final title = controller.title.trim();

    final kind = controller.kind;

    final submit = widget.onUpload;

    if (pdf == null || submit == null) {
      return;
    }

    if (title.isEmpty) {
      setState(() {
        _uploadError = 'Masukkan tajuk dokumen.';
      });

      return;
    }

    try {
      CorrespondencePdfPickerService.validate(pdf);
    } on CorrespondencePdfException catch (error) {
      setState(() {
        _uploadError = error.message;
      });

      return;
    }

    if (!_canUpload) return;

    setState(() {
      _uploading = true;
      _uploadError = null;
      _uploadMessage = null;
    });

    try {
      await submit(
        pdf,
        kind,
        title,
      );

      if (!mounted ||
          !_canUpload ||
          !identical(controller, _controller) ||
          recordId != _recordId) {
        return;
      }

      controller.clearSelection(
        recordId: recordId,
      );

      setState(() {
        _uploadMessage =
            'Dokumen berjaya dimuat naik.';
      });
    } on CorrespondencePdfUploadException catch (error) {
      if (!mounted || !_canAccess) return;

      setState(() {
        _uploadError = error.message;
      });
    } catch (_) {
      if (!mounted || !_canAccess) return;

      setState(() {
        _uploadError =
            'Status muat naik tidak dapat disahkan.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _uploading = false;

          if (!_canAccess) {
            _uploadError = null;
            _uploadMessage = null;
          }
        });
      }
    }
  }

  @override
  void dispose() {
    _detachController();

    _title.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_canAccess ||
        _controller.recordId != _recordId) {
      return const Text(
        'Akses dokumen tidak tersedia.',
      );
    }

    final pdf = _controller.selectedPdf;

    final kind = _controller.kind;

    final error =
        _uploadError ?? _controller.error;

    final message =
        _uploadMessage ?? _controller.message;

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
          key: ValueKey(kind),

          initialValue: kind,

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
              : _updateKind,
        ),

        const SizedBox(height: 12),

        TextField(
          controller: _title,

          enabled: !_busy,

          decoration: const InputDecoration(
            labelText: 'Tajuk dokumen',
            hintText: 'Masukkan tajuk dokumen',
          ),

          onChanged: _updateTitle,
        ),

        const SizedBox(height: 16),

        OutlinedButton.icon(
          key: const Key(
            'correspondence_pdf_pick',
          ),

          onPressed: _busy
              ? null
              : _pickPdf,

          icon: const Icon(
            Icons.picture_as_pdf,
          ),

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

              borderRadius:
                  BorderRadius.circular(12),
            ),

            child: Row(
              crossAxisAlignment:
                  CrossAxisAlignment.start,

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
                          fontWeight:
                              FontWeight.w600,
                        ),
                      ),

                      const SizedBox(height: 4),

                      Text(
                        pdf.formattedSize,
                      ),

                      const Text(
                        'Fail PDF dipilih',
                      ),
                    ],
                  ),
                ),

                IconButton(
                  tooltip: 'Buang pilihan fail',

                  onPressed: _busy
                      ? null
                      : _clearSelection,

                  icon: const Icon(
                    Icons.close,
                  ),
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
            _controller.isPicking
                ? 'Membaca fail PDF...'
                : 'Memproses muat naik...',
          ),
        ],

        if (error != null) ...[
          const SizedBox(height: 12),

          Text(
            error,

            style: TextStyle(
              color: colors.error,
            ),
          ),
        ],

        if (message != null) ...[
          const SizedBox(height: 12),

          Text(
            message,

            style: TextStyle(
              color: colors.primary,
            ),
          ),
        ],

        const SizedBox(height: 16),

        ElevatedButton.icon(
          key: const Key(
            'correspondence_pdf_upload',
          ),

          onPressed: !_canUpload ||
                  _busy ||
                  pdf == null ||
                  _controller.title.trim().isEmpty
              ? null
              : _upload,

          icon: const Icon(
            Icons.cloud_upload_outlined,
          ),

          label: const Text(
            'Muat Naik PDF',
          ),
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
