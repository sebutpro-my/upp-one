
import 'package:material_ui/material_ui.dart';

import 'package:upp_one/modules/correspondence/controllers/correspondence_document_access_controller.dart';
import 'package:upp_one/modules/correspondence/models/correspondence_document.dart';
import 'package:upp_one/modules/correspondence/services/correspondence_pdf_launcher.dart';

// =====================================================
// UPP ONE
// MODULE 3.4D-3
// DOCUMENT LIST & PREVIEW INTERFACE
// Smart Development Protocol V1.2
// =====================================================

class CorrespondenceDocumentListPanel
    extends StatefulWidget {
  const CorrespondenceDocumentListPanel({
    super.key,
    required this.controller,
    required this.isContextActive,
    this.allowsDocumentAccess = false,
  });

  final CorrespondenceDocumentAccessController
      controller;

  final bool Function() isContextActive;

  // Default disabled.
  // This is a UI control only.
  // Backend release gates remain authoritative.

  final bool allowsDocumentAccess;

  @override
  State<CorrespondenceDocumentListPanel>
      createState() =>
          _CorrespondenceDocumentListPanelState();
}

class _CorrespondenceDocumentListPanelState
    extends State<CorrespondenceDocumentListPanel> {
  static const CorrespondencePdfLauncher
      _launcher = CorrespondencePdfLauncher();

  CorrespondencePdfLaunchTicket? _pendingTicket;

  String? _pendingCorrespondenceId;

  String? _localErrorMessage;

  bool _launchInProgress = false;

  // ===================================================
  // 01. CONTROLLER LIFECYCLE
  // ===================================================

  @override
  void initState() {
    super.initState();

    widget.controller.addListener(
      _handleControllerChanged,
    );
  }

  @override
  void didUpdateWidget(
    covariant CorrespondenceDocumentListPanel
        oldWidget,
  ) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.controller !=
        widget.controller) {
      oldWidget.controller.removeListener(
        _handleControllerChanged,
      );

      _cancelPendingTicket();

      _localErrorMessage = null;

      _launchInProgress = false;

      widget.controller.addListener(
        _handleControllerChanged,
      );
    }

    if (!widget.allowsDocumentAccess ||
        !widget.isContextActive()) {
      _cancelPendingTicket();

      _localErrorMessage = null;
    }
  }

  void _handleControllerChanged() {
    if (!mounted) {
      return;
    }

    if (!widget.isContextActive() ||
        !widget.allowsDocumentAccess ||
        widget.controller.state ==
            CorrespondenceDocumentListState
                .unavailable ||
        (_pendingCorrespondenceId != null &&
            _pendingCorrespondenceId !=
                widget.controller.correspondenceId)) {
      _cancelPendingTicket();

      _localErrorMessage = null;
    }

    setState(() {});
  }

  void _cancelPendingTicket() {
    _pendingTicket?.cancel();

    _pendingTicket = null;

    _pendingCorrespondenceId = null;
  }

  @override
  void dispose() {
    widget.controller.removeListener(
      _handleControllerChanged,
    );

    _cancelPendingTicket();

    // The parent owns the controller.
    // Do not dispose it from this widget.

    super.dispose();
  }

  // ===================================================
  // 02. REFRESH DOCUMENT METADATA
  // ===================================================

  Future<void> _refreshDocuments() async {
    if (!mounted ||
        !widget.isContextActive() ||
        _launchInProgress ||
        !widget.controller.canRefresh) {
      return;
    }

    setState(() {
      _localErrorMessage = null;
    });

    widget.controller.dismissActionError();

    await widget.controller.refresh();
  }

  // ===================================================
  // 03. REQUEST SECURE PDF ACCESS
  // ===================================================

  Future<void> _requestDocumentAccess(
    CorrespondenceDocument document,
    CorrespondenceDocumentAccessAction action,
  ) async {
    if (!mounted ||
        !widget.isContextActive() ||
        !widget.allowsDocumentAccess ||
        _launchInProgress ||
        !_launcher.isSupported) {
      return;
    }

    final controller = widget.controller;

    final parentId =
        controller.correspondenceId;

    if (parentId == null ||
        document.correspondenceId != parentId ||
        !controller.canRequestAccess(
          documentId: document.id,
          action: action,
        )) {
      return;
    }

    // Open the temporary browser tab before
    // the first asynchronous operation.

    final ticket = _launcher.prepare(
      correspondenceId: parentId,
      documentId: document.id,
      action: action,
    );

    if (ticket == null) {
      setState(() {
        _localErrorMessage =
            'Pelayar tidak dapat membuka tab PDF. '
            'Semak tetapan sekatan popup '
            'dan cuba semula.';
      });

      return;
    }

    _pendingTicket = ticket;

    _pendingCorrespondenceId = parentId;

    setState(() {
      _launchInProgress = true;

      _localErrorMessage = null;
    });

    try {
      await controller.requestAccess(
        documentId: document.id,
        action: action,
        onGranted: (grant) {
          if (!mounted ||
              widget.controller != controller ||
              _pendingTicket != ticket ||
              !widget.allowsDocumentAccess ||
              !widget.isContextActive() ||
              controller.correspondenceId !=
                  parentId ||
              controller.state ==
                  CorrespondenceDocumentListState
                      .unavailable) {
            return false;
          }

          return ticket.open(
            grant: grant,
            isContextActive: () {
              return mounted &&
                  widget.controller == controller &&
                  _pendingTicket == ticket &&
                  widget.allowsDocumentAccess &&
                  widget.isContextActive() &&
                  controller.correspondenceId ==
                      parentId &&
                  controller.state !=
                      CorrespondenceDocumentListState
                          .unavailable;
            },
          );
        },
      );
    } catch (_) {
      if (mounted &&
          widget.controller == controller &&
          _pendingTicket == ticket) {
        setState(() {
          _localErrorMessage =
              'Permintaan akses PDF tidak dapat '
              'diselesaikan.';
        });
      }
    } finally {
      // A successful ticket has already released
      // its browser window reference.
      // An unsuccessful ticket is cancelled.

      ticket.cancel();

      if (mounted &&
          widget.controller == controller &&
          (_pendingTicket == ticket ||
              _pendingTicket == null)) {
        setState(() {
          _pendingTicket = null;

          _pendingCorrespondenceId = null;

          _launchInProgress = false;
        });
      }
    }
  }

  // ===================================================
  // 04. DOCUMENT ACTION AVAILABILITY
  // ===================================================

  bool _canPerformAction(
    CorrespondenceDocument document,
    CorrespondenceDocumentAccessAction action,
  ) {
    return widget.allowsDocumentAccess &&
        widget.isContextActive() &&
        !_launchInProgress &&
        _launcher.isSupported &&
        widget.controller.canRequestAccess(
          documentId: document.id,
          action: action,
        );
  }

  // ===================================================
  // 05. MAIN PANEL
  // ===================================================

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final colors = theme.colorScheme;

    final controller = widget.controller;

    final contextActive =
        widget.isContextActive();

    final canRefresh =
        contextActive &&
        !_launchInProgress &&
        controller.canRefresh;

    final errorMessage = contextActive
        ? _localErrorMessage ??
            controller.actionErrorMessage
        : null;

    return Column(
      crossAxisAlignment:
          CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(
              Icons.folder_open_outlined,
              color: colors.primary,
              size: 22,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Dokumen Berdaftar',
                style: theme.textTheme.titleMedium
                    ?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Muat semula dokumen',
              onPressed: canRefresh
                  ? _refreshDocuments
                  : null,
              icon: const Icon(
                Icons.refresh,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),

        if (contextActive &&
            !widget.allowsDocumentAccess)
          Padding(
            padding:
                const EdgeInsets.only(bottom: 12),
            child: _buildNotice(
              context,
              icon: Icons.lock_outline,
              message:
                  'Fungsi lihat dan muat turun PDF '
                  'belum diaktifkan.',
            ),
          ),

        if (contextActive &&
            widget.allowsDocumentAccess &&
            !_launcher.isSupported)
          Padding(
            padding:
                const EdgeInsets.only(bottom: 12),
            child: _buildNotice(
              context,
              icon: Icons.info_outline,
              message:
                  'Akses PDF tersedia melalui '
                  'versi web UPP ONE.',
            ),
          ),

        if (errorMessage != null)
          Padding(
            padding:
                const EdgeInsets.only(bottom: 12),
            child: _buildActionError(
              context,
              errorMessage,
            ),
          ),

        if (!contextActive)
          _buildStateMessage(
            context,
            icon: Icons.lock_outline,
            title: 'Akses tidak tersedia',
            message:
                'Sesi atau konteks pengguna '
                'tidak dapat disahkan.',
          )
        else
          _buildDocumentContent(context),
      ],
    );
  }

  // ===================================================
  // 06. DOCUMENT LIST STATES
  // ===================================================

  Widget _buildDocumentContent(
    BuildContext context,
  ) {
    final controller = widget.controller;

    switch (controller.state) {
      case CorrespondenceDocumentListState.idle:
        return _buildStateMessage(
          context,
          icon: Icons.folder_open_outlined,
          title: 'Senarai dokumen',
          message:
              'Muatkan senarai dokumen '
              'bagi rekod surat ini.',
          actionLabel: 'Muatkan Dokumen',
          onAction: controller.canRefresh
              ? _refreshDocuments
              : null,
        );

      case CorrespondenceDocumentListState.loading:
        return _buildLoading(context);

      case CorrespondenceDocumentListState.empty:
        return _buildStateMessage(
          context,
          icon: Icons.folder_open_outlined,
          title: 'Tiada dokumen tersedia',
          message:
              'Tiada dokumen yang boleh '
              'diakses bagi rekod surat ini.',
        );

      case CorrespondenceDocumentListState.ready:
        return _buildDocumentList(context);

      case CorrespondenceDocumentListState.error:
        return _buildStateMessage(
          context,
          icon: Icons.error_outline,
          title: 'Dokumen tidak dapat dimuatkan',
          message:
              controller.listErrorMessage ??
              'Sila cuba semula.',
          actionLabel: 'Cuba Semula',
          onAction: controller.canRefresh
              ? _refreshDocuments
              : null,
        );

      case CorrespondenceDocumentListState
            .unavailable:
        return _buildStateMessage(
          context,
          icon: Icons.lock_outline,
          title: 'Akses tidak tersedia',
          message:
              'Anda tidak mempunyai akses '
              'kepada senarai dokumen ini.',
        );
    }
  }

  // ===================================================
  // 07. LOADING STATE
  // ===================================================

  Widget _buildLoading(
    BuildContext context,
  ) {
    final theme = Theme.of(context);

    return Padding(
      padding:
          const EdgeInsets.symmetric(vertical: 24),
      child: Column(
        children: [
          const SizedBox(
            width: 26,
            height: 26,
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Memuatkan dokumen...',
            style: theme.textTheme.bodyMedium,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  // ===================================================
  // 08. DOCUMENT LIST
  // ===================================================

  Widget _buildDocumentList(
    BuildContext context,
  ) {
    final theme = Theme.of(context);

    final documents =
        widget.controller.documents;

    return Column(
      crossAxisAlignment:
          CrossAxisAlignment.stretch,
      children: [
        Text(
          '${documents.length} dokumen tersedia',
          style: theme.textTheme.bodySmall
              ?.copyWith(
            color:
                theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 12),
        for (final document in documents)
          Padding(
            key: ValueKey(document.id),
            padding:
                const EdgeInsets.only(bottom: 12),
            child: _buildDocumentCard(
              context,
              document,
            ),
          ),
      ],
    );
  }

  // ===================================================
  // 09. DOCUMENT CARD
  // ===================================================

  Widget _buildDocumentCard(
    BuildContext context,
    CorrespondenceDocument document,
  ) {
    final theme = Theme.of(context);

    final colors = theme.colorScheme;

    final metadataColor =
        colors.onSurfaceVariant;

    final previewBusy =
        widget.controller.activeDocumentId ==
            document.id &&
        widget.controller.activeAction ==
            CorrespondenceDocumentAccessAction
                .preview;

    final downloadBusy =
        widget.controller.activeDocumentId ==
            document.id &&
        widget.controller.activeAction ==
            CorrespondenceDocumentAccessAction
                .download;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius:
            BorderRadius.circular(14),
        border: Border.all(
          color: colors.outlineVariant,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment:
              CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment:
                  CrossAxisAlignment.start,
              children: [
                Container(
                  width: 46,
                  height: 52,
                  decoration: BoxDecoration(
                    color: colors.errorContainer,
                    borderRadius:
                        BorderRadius.circular(10),
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    Icons.picture_as_pdf_outlined,
                    size: 28,
                    color: colors.onErrorContainer,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.start,
                    children: [
                      Text(
                        document.title,
                        maxLines: 2,
                        overflow:
                            TextOverflow.ellipsis,
                        style: theme
                            .textTheme.titleSmall
                            ?.copyWith(
                          fontWeight:
                              FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        document.originalFileName,
                        maxLines: 2,
                        overflow:
                            TextOverflow.ellipsis,
                        style: theme
                            .textTheme.bodySmall
                            ?.copyWith(
                          color: metadataColor,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${document.documentKind.label}'
                        ' · ${document.formattedFileSize}',
                        style: theme
                            .textTheme.bodySmall
                            ?.copyWith(
                          color: metadataColor,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _formatDate(
                          document.createdAt,
                        ),
                        style: theme
                            .textTheme.bodySmall
                            ?.copyWith(
                          color: metadataColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                _buildMetadataLabel(
                  context,
                  icon: document.isRestricted
                      ? Icons.lock_outline
                      : Icons.description_outlined,
                  label: document.isRestricted
                      ? 'Akses Terhad'
                      : 'Akses Biasa',
                ),
                _buildMetadataLabel(
                  context,
                  icon: Icons.history,
                  label:
                      'Versi ${document.documentVersion}',
                ),
              ],
            ),
            const SizedBox(height: 8),
            Divider(
              color: colors.outlineVariant,
            ),
            const SizedBox(height: 8),
            LayoutBuilder(
              builder: (context, constraints) {
                final previewButton =
                    FilledButton.tonalIcon(
                  onPressed: _canPerformAction(
                    document,
                    CorrespondenceDocumentAccessAction
                        .preview,
                  )
                      ? () =>
                          _requestDocumentAccess(
                            document,
                            CorrespondenceDocumentAccessAction
                                .preview,
                          )
                      : null,
                  icon: previewBusy
                      ? _buildActionProgress()
                      : const Icon(
                          Icons.visibility_outlined,
                          size: 19,
                        ),
                  label: Text(
                    previewBusy
                        ? 'Memproses...'
                        : 'Lihat PDF',
                  ),
                );

                final downloadButton =
                    OutlinedButton.icon(
                  onPressed: _canPerformAction(
                    document,
                    CorrespondenceDocumentAccessAction
                        .download,
                  )
                      ? () =>
                          _requestDocumentAccess(
                            document,
                            CorrespondenceDocumentAccessAction
                                .download,
                          )
                      : null,
                  icon: downloadBusy
                      ? _buildActionProgress()
                      : const Icon(
                          Icons.download_outlined,
                          size: 19,
                        ),
                  label: Text(
                    downloadBusy
                        ? 'Memproses...'
                        : 'Muat Turun',
                  ),
                );

                if (constraints.maxWidth < 340) {
                  return Column(
                    crossAxisAlignment:
                        CrossAxisAlignment.stretch,
                    children: [
                      previewButton,
                      const SizedBox(height: 8),
                      downloadButton,
                    ],
                  );
                }

                return Row(
                  children: [
                    Expanded(
                      child: previewButton,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: downloadButton,
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  // ===================================================
  // 10. SMALL ACTION PROGRESS
  // ===================================================

  Widget _buildActionProgress() {
    return const SizedBox(
      width: 16,
      height: 16,
      child: CircularProgressIndicator(
        strokeWidth: 2,
      ),
    );
  }

  // ===================================================
  // 11. METADATA LABEL
  // ===================================================

  Widget _buildMetadataLabel(
    BuildContext context, {
    required IconData icon,
    required String label,
  }) {
    final theme = Theme.of(context);

    final colors = theme.colorScheme;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
        borderRadius:
            BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: 8,
          vertical: 5,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: colors.onSurfaceVariant,
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: theme.textTheme.labelSmall
                  ?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ===================================================
  // 12. EMPTY / ERROR / UNAVAILABLE STATE
  // ===================================================

  Widget _buildStateMessage(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String message,
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    final theme = Theme.of(context);

    final colors = theme.colorScheme;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius:
            BorderRadius.circular(12),
        border: Border.all(
          color: colors.outlineVariant,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Icon(
              icon,
              size: 34,
              color: colors.onSurfaceVariant,
            ),
            const SizedBox(height: 10),
            Text(
              title,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleSmall
                  ?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall
                  ?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            if (actionLabel != null &&
                onAction != null) ...[
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: onAction,
                child: Text(actionLabel),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ===================================================
  // 13. INFORMATION NOTICE
  // ===================================================

  Widget _buildNotice(
    BuildContext context, {
    required IconData icon,
    required String message,
  }) {
    final theme = Theme.of(context);

    final colors = theme.colorScheme;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
        borderRadius:
            BorderRadius.circular(10),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment:
              CrossAxisAlignment.start,
          children: [
            Icon(
              icon,
              size: 18,
              color: colors.onSurfaceVariant,
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                message,
                style: theme.textTheme.bodySmall
                    ?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ===================================================
  // 14. SAFE ACTION ERROR
  // ===================================================

  Widget _buildActionError(
    BuildContext context,
    String message,
  ) {
    final theme = Theme.of(context);

    final colors = theme.colorScheme;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.errorContainer,
        borderRadius:
            BorderRadius.circular(10),
      ),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Row(
          crossAxisAlignment:
              CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.error_outline,
              size: 19,
              color: colors.onErrorContainer,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                message,
                style: theme.textTheme.bodySmall
                    ?.copyWith(
                  color: colors.onErrorContainer,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Tutup mesej',
              visualDensity:
                  VisualDensity.compact,
              color: colors.onErrorContainer,
              onPressed: () {
                setState(() {
                  _localErrorMessage = null;
                });

                widget.controller
                    .dismissActionError();
              },
              icon: const Icon(
                Icons.close,
                size: 18,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ===================================================
  // 15. LOCAL DATE FORMAT
  // ===================================================

  String _formatDate(DateTime value) {
    const months = [
      'Jan',
      'Feb',
      'Mac',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Ogo',
      'Sep',
      'Okt',
      'Nov',
      'Dis',
    ];

    final date = value.toLocal();

    return '${date.day} '
        '${months[date.month - 1]} '
        '${date.year}';
  }
}
