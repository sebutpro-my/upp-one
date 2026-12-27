import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/config/supabase_config.dart';
import '../../../core/services/supabase_access_profile_service.dart';
import '../../../core/services/supabase_service.dart';
import '../../../core/theme/app_typography.dart';
import '../../../widgets/app_card.dart';
import '../../correspondence/controllers/correspondence_document_access_controller.dart';
import '../../correspondence/controllers/correspondence_read_controllers.dart';
import '../../correspondence/controllers/correspondence_file_transaction_controller.dart';
import '../../correspondence/controllers/correspondence_live_mutation_controller.dart';
import '../../correspondence/controllers/correspondence_transaction_recovery.dart';
import '../../correspondence/repositories/supabase_correspondence_repository.dart';
import '../../correspondence/models/correspondence_models.dart';
import '../../correspondence/models/correspondence_request_models.dart';
import '../../correspondence/pages/correspondence_live_detail_page.dart';
import '../../correspondence/pages/correspondence_live_file_page.dart';
import '../../correspondence/services/correspondence_document_access_service.dart';
import '../../correspondence/widgets/correspondence_document_list_panel.dart';
import '../models/document_search_result.dart';
import '../models/file_contents_query.dart';

/// Owned by ManagedSessionPage. Only navigation and editable search input;
/// no document metadata, PDF bytes, signed URLs or durable browser storage.
class DocumentModuleNavigation {
  String query = '';
  String? parentId;
  bool filesOpen = false;
  String fileQuery = '';
  bool activeFilesOnly = false;
  String? fileContentId;
  String? fileContentNumber;
  String? fileParentId;

  void clearFileContent() {
    fileContentId = null;
    fileContentNumber = null;
    fileParentId = null;
  }

  void clear() {
    query = '';
    parentId = null;
    filesOpen = false;
    fileQuery = '';
    activeFilesOnly = false;
    clearFileContent();
  }
}

class DocumentsModulePage extends StatefulWidget {
  const DocumentsModulePage({
    super.key,
    required this.identity,
    required this.navigation,
    required this.allowsAccess,
    required this.allowsDownload,
    this.transactionRecovery,
    this.allowsCreateFile,
    this.allowsUpdateFile,
  });

  final AccessSessionIdentity identity;
  final DocumentModuleNavigation navigation;
  final bool Function() allowsAccess;
  final bool Function() allowsDownload;
  final CorrespondenceTransactionRecovery? transactionRecovery;
  final bool Function()? allowsCreateFile;
  final bool Function()? allowsUpdateFile;

  @override
  State<DocumentsModulePage> createState() => _DocumentsModulePageState();
}

class _DocumentsModulePageState extends State<DocumentsModulePage> {
  late final TextEditingController _query;
  late final CorrespondenceReadScope _scope;
  CorrespondenceLiveMutationController? _fileMutation;
  late final FileReferenceController _fileMatches;

  bool get _canCreateFile => _active && widget.navigation.filesOpen &&
      widget.navigation.fileContentId == null &&
      correspondenceFileWritesEnabled && _fileMutation != null &&
      widget.allowsCreateFile?.call() == true;

  bool get _canUpdateFile => _active && widget.navigation.filesOpen &&
      widget.navigation.fileContentId == null &&
      correspondenceFileWritesEnabled && _fileMutation != null &&
      widget.allowsUpdateFile?.call() == true;

  void _bindFileMutation() {
    final previous = _fileMutation;
    _fileMutation = null;
    previous?.dispose();
    final recovery = widget.transactionRecovery;
    if (!correspondenceFileWritesEnabled || recovery == null || !_active) {
      return;
    }
    _fileMutation = CorrespondenceLiveMutationController(
      _scope, SupabaseCorrespondenceRepository(), recovery,
    );
    if (widget.navigation.filesOpen && widget.navigation.fileContentId == null) {
      recovery.openFilePage(widget.identity);
    }
  }
  List<DocumentSearchEntry> _entries = const [];
  DocumentSearchCursor? _cursor;
  bool _loading = false;
  bool _failed = false;
  bool _searched = false;
  int _generation = 0;

  bool get _active => mounted && _scope.isCurrent;
  bool get _showSearch =>
      !widget.navigation.filesOpen && widget.navigation.parentId == null &&
      widget.navigation.fileContentId == null;

  @override
  void initState() {
    super.initState();
    final identity = widget.identity;
    final navigation = widget.navigation;
    _scope = CorrespondenceReadScope.foundation(
      identity: identity,
      allowsAccess: () => mounted &&
          identity.matches(widget.identity) &&
          identical(navigation, widget.navigation) &&
          widget.allowsAccess(),
    );
    _query = TextEditingController(text: navigation.query);
    _fileMatches = FileReferenceController(_scope, SupabaseCorrespondenceRepository());
    _bindFileMutation();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_active && _showSearch) {
        unawaited(_load());
      }
    });
  }

  @override
  void didUpdateWidget(covariant DocumentsModulePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.transactionRecovery, widget.transactionRecovery)) {
      _bindFileMutation();
    }
    if (!_active) {
      _resetResults();
    }
  }

  void _resetResults() {
    _fileMatches.beginRequest();
    _fileMatches.clearState();
    _generation++;
    _entries = const [];
    _cursor = null;
    _loading = false;
    _failed = false;
    _searched = false;
  }

  Future<void> _load({bool more = false}) async {
    if (!_active || !_showSearch || _loading || (more && _cursor == null)) {
      return;
    }
    final query = _query.text.trim();
    if (query.runes.length > 200 ||
        query.runes.any((code) => code < 32 || (code >= 127 && code <= 159))) {
      setState(() {
        _resetResults();
        _failed = true;
      });
      return;
    }
    final cursor = more ? _cursor : null;
    final ticket = ++_generation;
    setState(() {
      if (!more) {
        _entries = const [];
        _cursor = null;
      }
      _loading = true;
      _failed = false;
      _searched = true;
    });
    if (!more) {
      _fileMatches.beginRequest();
      _fileMatches.clearState();
      if (query.isNotEmpty) {
        unawaited(_fileMatches.search((cursor) => CorrespondenceRequest.listFiles(
          search: query, activeOnly: false, cursor: cursor,
        )));
      }
    }
    try {
      final response = await SupabaseService.client.rpc(
        'search_correspondence_documents',
        params: {
          'p_search': query.isEmpty ? null : query,
          'p_limit': DocumentSearchResult.pageSize,
          'p_before_created_at': cursor?.createdAt,
          'p_before_id': cursor?.id,
        },
      ).timeout(const Duration(seconds: 15));
      if (!_active || !_showSearch || ticket != _generation) {
        return;
      }
      final result = DocumentSearchResult.fromJson(response);
      final existing = more ? _entries : const <DocumentSearchEntry>[];
      final ids = existing.map((entry) => entry.document.id).toSet();
      if (result.entries.any((entry) => !ids.add(entry.document.id)) ||
          (cursor != null && result.nextCursor == cursor)) {
        throw const FormatException('Invalid pagination');
      }
      setState(() {
        _entries = List.unmodifiable([...existing, ...result.entries]);
        _cursor = result.nextCursor;
        _loading = false;
      });
    } catch (_) {
      if (_active && _showSearch && ticket == _generation) {
        setState(() {
          // Fail closed, including after a denied pagination request.
          _entries = const [];
          _cursor = null;
          _loading = false;
          _failed = true;
        });
      }
    }
  }

  void _changeQuery(String value) {
    if (!_active) {
      return;
    }
    setState(() {
      widget.navigation.query = value;
      _resetResults();
    });
  }

  void _openParent(DocumentSearchEntry entry) {
    if (!_active || !_showSearch || !_entries.contains(entry)) {
      return;
    }
    setState(() {
      _resetResults();
      widget.navigation.parentId = entry.document.correspondenceId;
    });
  }

  void _openFileContents(FileReference file) {
    if (!_active || widget.navigation.fileContentId != null ||
        (!widget.navigation.filesOpen &&
         (!_showSearch || !_fileMatches.items.contains(file)))) {
      return;
    }
    widget.transactionRecovery?.clearFilePage();
    setState(() {
      _resetResults();
      widget.navigation.fileContentId = file.id;
      widget.navigation.fileContentNumber = file.fileNumber;
      widget.navigation.fileParentId = null;
    });
  }

  void _backFromFileContents() {
    if (!_active) return;
    setState(() {
      widget.navigation.clearFileContent();
      _resetResults();
    });
    if (widget.navigation.filesOpen) {
      if (_fileMutation != null) {
        widget.transactionRecovery?.openFilePage(widget.identity);
      }
    } else {
      unawaited(_load());
    }
  }

  void _backToSearch() {
    if (!_active) {
      return;
    }
    if (widget.navigation.filesOpen) {
      widget.transactionRecovery?.clearFilePage();
    }
    setState(() {
      _resetResults();
      widget.navigation.parentId = null;
      widget.navigation.filesOpen = false;
      widget.navigation.fileQuery = '';
      widget.navigation.activeFilesOnly = false;
      widget.navigation.clearFileContent();
    });
    unawaited(_load());
  }

  @override
  void dispose() {
    _generation++;
    _fileMutation?.dispose();
    _fileMatches.dispose();
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_active) {
      return const Center(child: Text('Akses dokumen tidak tersedia.'));
    }
    final navigation = widget.navigation;
    final fileId = navigation.fileContentId;
    final fileNumber = navigation.fileContentNumber;
    if (fileId != null && fileNumber != null) {
      return _FileContents(
        key: ValueKey(fileId),
        scope: _scope,
        fileId: fileId,
        fileNumber: fileNumber,
        navigation: navigation,
        allowsAccess: () => _active && navigation.fileContentId == fileId,
        allowsDownload: () => _active && widget.allowsDownload(),
        onBack: _backFromFileContents,
      );
    }
    if (navigation.filesOpen) {
      return CorrespondenceLiveFilePage(
        key: ValueKey(('documents_file_catalogue', _fileMutation)),
        scope: _scope,
        mutation: _fileMutation,
        recovery: widget.transactionRecovery,
        allowsCreate: () => _canCreateFile,
        allowsUpdate: () => _canUpdateFile,
        allowsAccess: () => _active && navigation.filesOpen,
        onBack: _backToSearch,
        onOpenFile: _openFileContents,
        backLabel: 'Kembali ke Dokumen & Fail',
        initialSearch: navigation.fileQuery,
        initialActiveOnly: navigation.activeFilesOnly,
        onFilterChanged: (query, activeOnly) {
          if (_active && navigation.filesOpen) {
            navigation.fileQuery = query;
            navigation.activeFilesOnly = activeOnly;
          }
        },
      );
    }
    final parentId = navigation.parentId;
    if (parentId != null) {
      return _RegisteredDocuments(
        key: ValueKey(parentId),
        scope: _scope,
        parentId: parentId,
        allowsAccess: () => _active &&
            !navigation.filesOpen && navigation.parentId == parentId,
        allowsDownload: () => _active && widget.allowsDownload(),
        onBack: _backToSearch,
      );
    }
    final dark = Theme.of(context).brightness == Brightness.dark;
    return ListView(
      key: const Key('documents_module_page'),
      padding: const EdgeInsets.all(20),
      children: [
        Text('Dokumen & Fail', style: AppTypography.headingLarge(dark)),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () {
            if (_active) {
              setState(() {
                _resetResults();
                navigation.filesOpen = true;
              });
              if (_fileMutation != null) {
                widget.transactionRecovery?.openFilePage(widget.identity);
              }
            }
          },
          icon: const Icon(Icons.folder_open),
          label: const Text('Katalog Fail Rujukan'),
        ),
        const SizedBox(height: 12),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Dokumen Berdaftar',
                  style: AppTypography.headingSmall(dark)),
              const SizedBox(height: 8),
              TextField(
                controller: _query,
                maxLength: 200,
                decoration: const InputDecoration(
                  labelText: 'Cari dokumen, nombor atau tajuk fail induk',
                  prefixIcon: Icon(Icons.search),
                ),
                onChanged: _changeQuery,
                onSubmitted: (_) => unawaited(_load()),
              ),
              OutlinedButton(
                onPressed: _loading ? null : () => unawaited(_load()),
                child: const Text('Cari / Muat semula'),
              ),
              TextButton(
                onPressed: () {
                  if (!_active) {
                    return;
                  }
                  _query.clear();
                  _changeQuery('');
                  unawaited(_load());
                },
                child: const Text('Set semula'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (_query.text.trim().isNotEmpty && _searched)
          AnimatedBuilder(
            animation: _fileMatches,
            builder: (context, _) {
              if (!_active || !_showSearch) return const SizedBox.shrink();
              return AppCard(child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Fail rujukan sepadan',
                      style: AppTypography.headingSmall(dark)),
                  if (!_fileMatches.canRead ||
                      _fileMatches.phase == CorrespondenceReadPhase.failed ||
                      _fileMatches.error != null)
                    const Text('Carian fail tidak dapat dimuatkan.')
                  else if (_fileMatches.phase == CorrespondenceReadPhase.loading)
                    const Center(child: CircularProgressIndicator())
                  else if (_fileMatches.phase == CorrespondenceReadPhase.ready &&
                      _fileMatches.items.isEmpty)
                    const Text('Tiada fail rujukan sepadan.'),
                  for (final file in _fileMatches.items) ...[
                    const Divider(),
                    Text(file.fileNumber),
                    Text(file.title),
                    Text(file.isActive ? 'Aktif' : 'Tidak aktif'),
                    TextButton(
                      onPressed: () => _openFileContents(file),
                      child: const Text('Buka kandungan fail'),
                    ),
                  ],
                  if (_fileMatches.loadingMore)
                    const Center(child: CircularProgressIndicator())
                  else if (_fileMatches.hasMore)
                    OutlinedButton(
                      onPressed: _fileMatches.loadMore,
                      child: const Text('Muat lagi fail'),
                    ),
                ],
              ));
            },
          ),
        const SizedBox(height: 12),
        if (_failed)
          const Text('Dokumen tidak dapat dimuatkan. Semak carian dan cuba semula.')
        else if (!_searched)
          const Text('Tekan Cari untuk memaparkan hasil.')
        else if (!_loading && _entries.isEmpty)
          const Text('Tiada dokumen sepadan yang tersedia.'),
        if (_entries.isNotEmpty)
          Text('Dokumen sepadan', style: AppTypography.headingSmall(dark)),
        for (final entry in _entries) ...[
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(entry.document.title,
                    style: AppTypography.headingSmall(dark)),
                Text(entry.document.originalFileName),
                Text(entry.subject),
                Text(entry.registrationNumber ??
                    entry.referenceNumber ?? 'Tiada nombor rujukan'),
                Text('${entry.document.documentKind.label} · '
                    '${entry.document.accessLevel.label} · '
                    '${entry.document.formattedFileSize}'),
                TextButton(
                  onPressed: () => _openParent(entry),
                  child: const Text('Buka dokumen surat ini'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
        if (_loading)
          const Center(child: CircularProgressIndicator())
        else if (_cursor != null)
          OutlinedButton(
            onPressed: () => unawaited(_load(more: true)),
            child: const Text('Muat lagi'),
          ),
      ],
    );
  }
}

/// A file is re-authorized by its exact ID before showing any linked records.
/// The session stores only the selected ID and lookup string; never a record.
class _FileContents extends StatefulWidget {
  const _FileContents({
    required this.scope,
    required this.fileId,
    required this.fileNumber,
    required this.navigation,
    required this.allowsAccess,
    required this.allowsDownload,
    required this.onBack,
    super.key,
  });

  final CorrespondenceReadScope scope;
  final String fileId;
  final String fileNumber;
  final DocumentModuleNavigation navigation;
  final bool Function() allowsAccess;
  final bool Function() allowsDownload;
  final VoidCallback onBack;

  @override
  State<_FileContents> createState() => _FileContentsState();
}

class _FileContentsState extends State<_FileContents> {
  final _repository = SupabaseCorrespondenceRepository();
  late final CorrespondenceListController _letters;
  late final FileContentsQuery _query;
  FileReference? _verified;
  bool _loading = true;
  int _ticket = 0;

  bool get _active => mounted && widget.scope.isCurrent &&
      widget.allowsAccess();

  @override
  void initState() {
    super.initState();
    final scope = widget.scope;
    final id = widget.fileId;
    _query = FileContentsQuery(id, widget.fileNumber);
    _letters = CorrespondenceListController(
      CorrespondenceReadScope(
        identity: scope.identity,
        currentIdentity: scope.currentIdentity,
        allowsAccess: () => _active && _verified?.id == id &&
            widget.fileId == id && identical(widget.scope, scope),
      ),
      _repository,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_active) unawaited(_reload());
    });
  }

  Future<void> _reload() async {
    if (!_active) return;
    final ticket = ++_ticket;
    _letters.beginRequest();
    _letters.clearState();
    setState(() {
      _loading = true;
      _verified = null;
    });
    try {
      CorrespondenceCursor? cursor;
      final visited = <String>{};
      FileReference? match;
      // A bounded search uses the immutable file number only as a lookup hint.
      // Never display it unless the exact ID is returned by the authorized RPC.
      for (var pageIndex = 0; pageIndex < 20; pageIndex++) {
        final page = await _repository.listFiles(
          _query.verifyRequest(cursor),
          expectedIdentity: widget.scope.identity,
        );
        if (!_active || ticket != _ticket) return;
        for (final file in page.items) {
          if (_query.matchesFile(file)) {
            match = file;
            break;
          }
        }
        if (match != null) break;
        cursor = page.nextCursor;
        if (cursor == null ||
            !visited.add('${cursor.createdAt}|${cursor.id}')) {
          break;
        }
      }
      if (!_active || ticket != _ticket) return;
      setState(() => _verified = match);
      if (match != null) {
        await _letters.search(_query.lettersRequest);
      }
    } catch (_) {
      if (_active && ticket == _ticket) {
        setState(() => _verified = null);
      }
    } finally {
      if (_active && ticket == _ticket) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  void dispose() {
    _ticket++;
    _letters.dispose();
    super.dispose();
  }

  bool _hasLetter(String id) => _active &&
      _letters.canRead &&
      _letters.items.any((record) =>
          record.id == id && _query.includesLetter(record));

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

  @override
  Widget build(BuildContext context) {
    if (!_active) {
      return const Center(child: Text('Akses fail tidak tersedia.'));
    }
    final dark = Theme.of(context).brightness == Brightness.dark;
    return AnimatedBuilder(
      animation: _letters,
      builder: (context, _) {
        final file = _verified;
        final parent = widget.navigation.fileParentId;
        // A restored parent must be present in a fresh authorized file list.
        // If it is not yet in the loaded page, the user can load more.
        if (!_loading && file != null && parent != null && _hasLetter(parent)) {
          return _RegisteredDocuments(
            key: ValueKey((file.id, parent)),
            scope: widget.scope,
            parentId: parent,
            allowsAccess: () =>
                widget.navigation.fileParentId == parent &&
                _hasLetter(parent),
            allowsDownload: widget.allowsDownload,
            backLabel: 'Kembali ke kandungan fail',
            onBack: () {
              if (_active) {
                setState(() => widget.navigation.fileParentId = null);
                unawaited(_reload());
              }
            },
          );
        }
        final records = _letters.items.where(_query.includesLetter).toList();
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: widget.onBack,
                icon: const Icon(Icons.arrow_back),
                label: const Text('Kembali ke fail'),
              ),
            ),
            Text('Kandungan Fail Digital',
                style: AppTypography.headingLarge(dark)),
            const SizedBox(height: 12),
            if (_loading)
              const Center(child: CircularProgressIndicator())
            else if (file == null || !_letters.canRead)
              const Text('Fail atau akses tidak tersedia.')
            else ...[
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(file.fileNumber, style: AppTypography.headingSmall(dark)),
                    Text(file.title),
                    Text(file.isActive ? 'Aktif' : 'Tidak aktif'),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text('Surat berkaitan', style: AppTypography.headingSmall(dark)),
              if (_letters.phase == CorrespondenceReadPhase.failed ||
                  _letters.error != null)
                const Text('Senarai surat tidak dapat dimuatkan sepenuhnya.'),
              if (_letters.phase == CorrespondenceReadPhase.ready &&
                  records.isEmpty)
                const Text('Tiada surat yang tersedia untuk akses ini.'),
              for (final record in records) ...[
                const SizedBox(height: 8),
                AppCard(child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(record.subject, style: AppTypography.headingSmall(dark)),
                    Text(record.registrationNumber ??
                        record.referenceNumber ?? 'Tiada nombor rujukan'),
                    Text('${record.direction == LetterDirection.incoming ? 'Surat Masuk' : 'Surat Keluar'} · ${_status(record.status)}'),
                    if (record.isArchived) const Text('Arkib'),
                    if (record.visibility == LetterVisibility.restricted)
                      const Text('Terhad'),
                    TextButton(
                      onPressed: () {
                        if (_hasLetter(record.id)) {
                          setState(() =>
                              widget.navigation.fileParentId = record.id);
                        }
                      },
                      child: const Text('Buka dokumen surat ini'),
                    ),
                  ],
                )),
              ],
              if (_letters.loadingMore)
                const Center(child: CircularProgressIndicator())
              else if (_letters.hasMore)
                OutlinedButton(
                  onPressed: _letters.loadMore,
                  child: const Text('Muat lagi surat'),
                ),
            ],
            if (!_loading)
              TextButton(
                onPressed: _reload,
                child: const Text('Muat semula kandungan'),
              ),
          ],
        );
      },
    );
  }
}

/// Reuses the existing authorized listing and two-stage PDF browser panel.
/// Returning from a lifecycle recheck always performs a fresh list RPC.
class _RegisteredDocuments extends StatefulWidget {
  const _RegisteredDocuments({
    super.key,
    required this.scope,
    required this.parentId,
    required this.allowsAccess,
    required this.allowsDownload,
    required this.onBack,
    this.backLabel = 'Kembali ke carian dokumen',
  });

  final CorrespondenceReadScope scope;
  final String parentId;
  final bool Function() allowsAccess;
  final bool Function() allowsDownload;
  final VoidCallback onBack;
  final String backLabel;

  @override
  State<_RegisteredDocuments> createState() => _RegisteredDocumentsState();
}

class _RegisteredDocumentsState extends State<_RegisteredDocuments> {
  CorrespondenceDocumentAccessController? _controller;

  bool get _active => mounted &&
      widget.scope.isCurrent &&
      widget.allowsAccess();

  bool get _download => _active &&
      correspondencePdfAccessEnabled &&
      widget.allowsDownload();

  @override
  void initState() {
    super.initState();
    if (!_active) {
      return;
    }
    try {
      final service = CorrespondenceDocumentAccessService(
        client: SupabaseService.client,
        storageOrigin: Uri.parse(SupabaseConfig.url),
        isSessionActive: () => _active,
        canViewDocuments: () => _active,
        canDownloadDocuments: () => _download,
      );
      _controller = CorrespondenceDocumentAccessController(
        service: service,
        isContextActive: () => _active,
        canViewDocuments: () => _active,
        canDownloadDocuments: () => _download,
      )..selectCorrespondence(widget.parentId);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final controller = _controller;
        if (_active && controller != null) {
          unawaited(controller.loadDocuments());
        }
      });
    } catch (_) {
      _controller?.dispose();
      _controller = null;
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: widget.onBack,
            icon: const Icon(Icons.arrow_back),
            label: Text(widget.backLabel),
          ),
        ),
        if (!_active || controller == null)
          const Text('Akses dokumen tidak tersedia.')
        else
          AppCard(
            child: CorrespondenceDocumentListPanel(
              controller: controller,
              isContextActive: () => _active,
              allowsDocumentAccess: correspondencePdfAccessEnabled,
            ),
          ),
      ],
    );
  }
}
