import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/services/guarded_rpc_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../widgets/app_alert.dart';
import '../../../widgets/app_button.dart';
import '../../../widgets/app_card.dart';
import '../../../widgets/app_dropdown.dart';
import '../../../widgets/app_empty_state.dart';
import '../../../widgets/app_error_state.dart';
import '../../../widgets/app_filter_stats.dart' show revealResults;
import '../../../widgets/app_loading_state.dart';
import '../../../widgets/app_text_field.dart';
import '../../correspondence/controllers/correspondence_transaction_recovery.dart';
import '../../correspondence/widgets/correspondence_calendar_field.dart'
    show correspondenceDateDisplay;
import '../../projects/models/project_models.dart';
import '../../tasks/models/task_models.dart' show taskToday;
import '../models/finance_models.dart';
import '../reports/finance_report.dart' show FinanceReportData;
import '../reports/finance_report_section.dart';
import '../repositories/finance_repository.dart';
import '../widgets/finance_display.dart';
import '../widgets/finance_form_panel.dart';
import '../widgets/finance_summary.dart';
import 'project_finance_section.dart';

class FinanceModulePage extends StatefulWidget {
  final FinanceRepository repository;
  final FinanceModuleNavigation navigation;
  final bool Function() allowsAccess;

  const FinanceModulePage({
    super.key,
    required this.repository,
    required this.navigation,
    required this.allowsAccess,
  });

  @override
  State<FinanceModulePage> createState() => _FinanceModulePageState();
}

class _FinanceModulePageState extends State<FinanceModulePage> {
  final _topKey = GlobalKey();
  late final TextEditingController _search =
      TextEditingController(text: _navigation.search);
  Timer? _debounce;
  FinanceOverview? _overview;
  List<FinanceCommitment> _commitments = const [];
  List<FinanceClaim> _claims = const [];
  SavingPage? _savings;
  FinanceReportData? _report;
  List<SavingRow> _savingRows = const [];
  final _entries = <String, List<FinanceEntry>>{};
  bool _hasMore = false;
  bool _loading = true;
  bool _loadingMore = false;
  String? _message;
  RpcFailure? _error;
  int _generation = 0;

  FinanceModuleNavigation get _navigation => widget.navigation;
  int get _year => _navigation.year ?? DateTime.now().year;
  FinanceForm? get _form {
    final form = _navigation.forms.current;
    return form?.kind == FinanceFormKind.allocation ||
            form?.kind == FinanceFormKind.voidAllocation ? form : null;
  }

  @override
  void initState() {
    super.initState();
    if (_navigation.openProjectId == null) unawaited(_load());
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load({bool more = false}) async {
    _debounce?.cancel();
    if (!widget.allowsAccess() || (more && _loadingMore)) return;
    final generation = ++_generation;
    setState(() {
      _error = null;
      if (more) {
        _loadingMore = true;
      } else {
        _loading = true;
        _entries.clear();
      }
    });
    final repository = widget.repository;
    try {
      switch (_navigation.tab) {
        case FinanceTab.summary:
        case FinanceTab.allocation:
          final data = await repository.overview(_year);
          if (!mounted || generation != _generation) return;
          _overview = data;
          _hasMore = false;
        case FinanceTab.commitment:
          final page = await repository.commitments(
              _year, _navigation.commitmentView, _navigation.search,
              more ? _commitments.length : 0);
          if (!mounted || generation != _generation) return;
          _commitments = [if (more) ..._commitments, ...page.items];
          _hasMore = page.hasMore;
        case FinanceTab.saving:
          final page = await repository.savings(_year, _navigation.search,
              more ? _savingRows.length : 0);
          if (!mounted || generation != _generation) return;
          _savings = page;
          _savingRows = [if (more) ..._savingRows, ...page.items];
          _hasMore = page.hasMore;
        case FinanceTab.report:
          final data = await repository.report(_year);
          if (!mounted || generation != _generation) return;
          _report = data;
          _hasMore = false;
        case FinanceTab.claim:
          final page = await repository.claims(_navigation.claimView,
              _navigation.search, more ? _claims.length : 0);
          if (!mounted || generation != _generation) return;
          _claims = [if (more) ..._claims, ...page.items];
          _hasMore = page.hasMore;
      }
    } on RpcException catch (error) {
      if (!mounted || generation != _generation) return;
      _error = error.failure;
    }
    setState(() {
      _loading = false;
      _loadingMore = false;
    });
  }

  void _openTab(FinanceTab tab) {
    _navigation.tab = tab;
    _message = null;
    unawaited(_load());
  }

  void _openProject(String id) => setState(() {
    _navigation.openProjectId = id;
    _message = null;
  });

  void _closeProject() {
    _navigation.openProjectId = null;
    _navigation.forms.current = null;
    unawaited(_load());
  }

  Future<void> _showEntries(FinanceRow row) async {
    final id = row.allocationId;
    if (id == null || _entries.containsKey(id) || !widget.allowsAccess()) {
      return;
    }
    final generation = _generation;
    try {
      final entries = await widget.repository.entries(id);
      if (mounted && generation == _generation) {
        setState(() => _entries[id] = entries);
      }
    } on RpcException catch (error) {
      if (mounted) setState(() => _message = error.failure.message);
    }
  }

  // ---------------------------------------------------------------- Allocation

  Widget _allocationForm(FinanceForm form, FinanceOverview data) {
    final sources = {
      for (final item in FundingSource.values) item.code: item.label,
    };
    final votes = {for (final vote in data.votes) vote.code: vote.label};
    bool isTransfer(FinanceForm form) => form.values['kind'] == 'transfer';
    return FinanceFormPanel(
      key: ValueKey(form.requestId),
      title: 'Rekod peruntukan ${form.year}',
      description: 'Rekod yang tersilap boleh dibatalkan kemudian melalui '
          'Sejarah pindaan.',
      form: form,
      fields: [
        FinanceField('kind', 'Jenis rekod', FinanceFieldType.choice, options: {
          for (final item in AllocationKind.values) item.code: item.label,
        }),
        FinanceField('source', 'Sumber', FinanceFieldType.choice,
            options: sources),
        FinanceField('vote_code', 'Vot', FinanceFieldType.choice,
            options: votes,
            isVisible: (form) => form.values['source'] == 'P73'),
        FinanceField('to_source', 'Pindah ke sumber', FinanceFieldType.choice,
            options: sources, isVisible: isTransfer),
        FinanceField('to_vote_code', 'Pindah ke vot', FinanceFieldType.choice,
            options: votes,
            isVisible: (form) =>
                isTransfer(form) && form.values['to_source'] == 'P73'),
        const FinanceField('amount', 'Amaun', FinanceFieldType.money),
        const FinanceField('entry_date', 'Tarikh kelulusan',
            FinanceFieldType.date),
        const FinanceField('reference', 'No. rujukan surat kelulusan',
            FinanceFieldType.text, isRequired: false,
            helper: 'Wajib kecuali peruntukan asal.'),
        const FinanceField('note', 'Catatan', FinanceFieldType.note,
            isRequired: false),
      ],
      check: () => form.values['kind'] != 'original' &&
              form.text('reference') == null
          ? 'No. rujukan surat kelulusan wajib diisi.'
          : isTransfer(form) &&
                  form.values['source'] == form.values['to_source'] &&
                  (form.values['source'] != 'P73' ||
                      form.values['vote_code'] == form.values['to_vote_code'])
              ? 'Pilih vot atau sumber yang berbeza untuk pindahan.' : null,
      duplicate: 'Peruntukan asal bagi vot atau sumber ini sudah ada untuk '
          'tahun ${form.year}. Batalkan rekod lama dalam Sejarah pindaan, atau '
          'pilih Tambahan / Pengurangan.',
      rejection: 'Rekod tidak diterima. Pengurangan atau pindahan tidak boleh '
          'melebihi peruntukan semasa.',
      allowsAccess: widget.allowsAccess,
      onSubmit: () {
        final p73 = form.values['source'] == 'P73';
        final transfer = isTransfer(form);
        return widget.repository.recordAllocation(form.requestId, {
          'year': form.year,
          'source': form.text('source'),
          'vote_code': p73 ? form.text('vote_code') : null,
          'kind': form.text('kind'),
          'amount': form.money('amount'),
          'entry_date': form.text('entry_date'),
          'reference': form.text('reference'),
          'note': form.text('note'),
          'to_source': transfer ? form.text('to_source') : null,
          'to_vote_code': transfer && form.values['to_source'] == 'P73'
              ? form.text('to_vote_code') : null,
        });
      },
      onSaved: () => _allocationSaved('Peruntukan disimpan.'),
      onCancel: () => setState(() => _navigation.forms.current = null),
    );
  }

  void _openForm(FinanceFormKind kind, Map<String, String> values,
      {String? targetId}) {
    setState(() {
      _message = null;
      _navigation.forms.current = FinanceForm(
        kind, CorrespondenceTransactionRecovery.newRequestId(),
        targetId: targetId, year: _year, values: values,
      );
    });
    revealResults(_topKey);
  }

  void _allocationSaved(String message) {
    _navigation.forms.current = null;
    if (!mounted) return;
    setState(() => _message = message);
    unawaited(_load());
  }

  Widget _voidForm(FinanceForm form) => FinanceFormPanel(
    key: ValueKey(form.requestId),
    title: 'Batalkan rekod peruntukan',
    description: '${form.values['label'] ?? ''}\nRekod ini tidak lagi dikira, '
        'tetapi kekal dalam sejarah. Pindahan dibatalkan pada kedua-dua vot.',
    form: form,
    fields: const [FinanceField('note', 'Sebab', FinanceFieldType.note)],
    rejection: 'Rekod ini tidak boleh dibatalkan kerana peruntukan akan '
        'menjadi negatif. Batalkan pengurangan atau pindahan dahulu.',
    allowsAccess: widget.allowsAccess,
    onSubmit: () =>
        widget.repository.voidAllocation(form.targetId!, form.text('note')),
    onSaved: () => _allocationSaved('Rekod peruntukan dibatalkan.'),
    onCancel: () => setState(() => _navigation.forms.current = null),
  );

  Widget _entry(bool isDark, FinanceRow row, FinanceEntry entry,
      bool canManage) {
    final amount =
        FinanceMoney.display(entry.isOut ? -entry.amount : entry.amount);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FinanceLine(
          '${entry.label} · ${correspondenceDateDisplay(entry.entryDate)}'
              '${entry.isVoid ? ' · DIBATALKAN' : ''}\n'
              '${[
                entry.reference, entry.note, entry.createdByName,
                if (entry.voidReason != null) 'Sebab: ${entry.voidReason}',
              ].nonNulls.join(' · ')}',
          amount,
        ),
        if (canManage && !entry.isVoid)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              key: ValueKey('finance_void_entry_${entry.id}'),
              onPressed: _form != null ? null : () => _openForm(
                  FinanceFormKind.voidAllocation,
                  {'label': '${row.title}: ${entry.label}, $amount'},
                  targetId: entry.id),
              child: const Text('Batalkan rekod'),
            ),
          ),
      ],
    );
  }

  Widget _bars(bool isDark, FinanceRow row) {
    final top = [row.allocation, row.committed, row.paid]
        .reduce((a, b) => a > b ? a : b);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FinanceBar(label: 'Peruntukan',
            value: FinanceMoney.display(row.allocation),
            ratio: FinanceMoney.ratio(row.allocation, top),
            color: AppColors.secondaryText(isDark)),
        FinanceBar(label: 'Komitmen',
            value: FinanceMoney.display(row.committed),
            ratio: FinanceMoney.ratio(row.committed, top),
            color: AppColors.statusInfo(isDark)),
        FinanceBar(label: 'Bayaran', value: FinanceMoney.display(row.paid),
            ratio: FinanceMoney.ratio(row.paid, top),
            color: AppColors.statusSuccess(isDark)),
        FinanceLine('Belum komited', FinanceMoney.display(row.uncommitted),
            isStrong: true, isWarning: row.uncommitted.isNegative),
      ],
    );
  }

  List<Widget> _allocations(bool isDark, FinanceOverview data) => [
    if (data.canManage && _form == null) ...[
      AppButton(
        key: const Key('finance_allocation'),
        label: 'Rekod peruntukan',
        icon: Icons.add,
        onPressed: () => _openForm(FinanceFormKind.allocation, {
          'kind': 'original', 'source': 'P73', 'entry_date': taskToday(),
        }),
      ),
      const SizedBox(height: 16),
    ],
    if (data.rows.isEmpty)
      AppEmptyState(
        title: 'Belum ada peruntukan $_year',
        message: 'Peruntukan yang direkodkan akan dipaparkan di sini.',
      ),
    for (final row in data.rows)
      FinanceCard(
        title: row.title,
        children: [
          FinanceLine('Peruntukan asal', FinanceMoney.display(row.original)),
          if (row.addition > BigInt.zero)
            FinanceLine('Tambahan', FinanceMoney.display(row.addition)),
          if (row.reduction > BigInt.zero)
            FinanceLine('Pengurangan', FinanceMoney.display(-row.reduction)),
          if (row.transfer != BigInt.zero)
            FinanceLine('Pindahan bersih', FinanceMoney.display(row.transfer)),
          FinanceLine('Peruntukan semasa', FinanceMoney.display(row.allocation),
              isStrong: true),
          FinanceLine('Komitmen', FinanceMoney.display(row.committed)),
          FinanceLine('Belum komited', FinanceMoney.display(row.uncommitted),
              isStrong: true, isWarning: row.uncommitted.isNegative),
          if (row.allocationId != null)
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              shape: const Border(),
              title: Text('Sejarah pindaan',
                  style: AppTypography.bodyMedium(isDark)),
              onExpansionChanged: (open) {
                if (open) unawaited(_showEntries(row));
              },
              children: [
                for (final entry
                    in _entries[row.allocationId] ?? const <FinanceEntry>[])
                  _entry(isDark, row, entry, data.canManage),
              ],
            ),
        ],
      ),
  ];

  // ---------------------------------------------------------------- Lists

  Widget _searchField() => AppTextField(
    label: 'Cari projek, kontraktor atau nombor',
    controller: _search,
    prefixIcon: Icons.search,
    maxLength: 200,
    onChanged: (value) {
      _navigation.search = value;
      _debounce?.cancel();
      _debounce = Timer(const Duration(milliseconds: 400),
          () => unawaited(_load()));
    },
  );

  Widget _view<T extends ProjectCode>(
          T value, List<T> values, ValueChanged<T> onChanged) =>
      AppDropdown<T>(
        key: ValueKey('finance_view_${value.code}'),
        label: 'Paparan',
        initialValue: value,
        items: [
          for (final item in values)
            DropdownMenuItem(value: item, child: Text(item.label)),
        ],
        onChanged: (selected) {
          if (selected == null) return;
          onChanged(selected);
          unawaited(_load());
        },
      );

  Widget _item(bool isDark, String projectId, String no, String title,
          String? contractor, List<Widget> children) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: AppCard(
          onTap: () => _openProject(projectId),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(no, style: AppTypography.label(isDark)),
              const SizedBox(height: 2),
              Text(title, style: AppTypography.bodyLarge(isDark)),
              if (contractor != null)
                Text(contractor, style: AppTypography.bodySmall(isDark)
                    .copyWith(color: AppColors.secondaryText(isDark))),
              ...children,
            ],
          ),
        ),
      );

  List<Widget> _commitmentList(bool isDark) => [
    _view(_navigation.commitmentView, CommitmentView.values,
        (value) => _navigation.commitmentView = value),
    const SizedBox(height: 12),
    _searchField(),
    const SizedBox(height: 12),
    if (_commitments.isEmpty)
      const AppEmptyState(title: 'Tiada projek',
          message: 'Komitmen bermula selepas SST dan harga kontrak direkodkan.'),
    for (final item in _commitments)
      _item(isDark, item.projectId, item.projectNo, item.title,
          item.contractorName, [
        FinanceLine('Vot / sumber',
            item.votes.isEmpty ? '—' : item.votes.join(', ')),
        FinanceLine('Siling', FinanceMoney.display(item.ceiling)),
        FinanceLine('Nilai kontrak semasa', item.contractValue == null
            ? '—' : FinanceMoney.display(item.contractValue!)),
        FinanceLine('Komitmen $_year', FinanceMoney.display(item.committed),
            isStrong: true),
        FinanceLine('Dibayar $_year', FinanceMoney.display(item.paid)),
        FinanceLine('Baki kontrak', item.balance == null
            ? '—' : FinanceMoney.display(item.balance!)),
      ]),
  ];

  List<Widget> _savingList(bool isDark) {
    final data = _savings;
    return [
      _searchField(),
      const SizedBox(height: 12),
      if (data != null && _savingRows.isNotEmpty)
        FinanceCard(
          title: 'Jumlah penjimatan $_year',
          subtitle: 'Projek berkontrak yang mempunyai peruntukan tahun ini.',
          children: [
            FinanceLine('Siling peruntukan', FinanceMoney.display(data.ceiling)),
            FinanceLine('Harga kontrak', FinanceMoney.display(data.price)),
            FinanceLine('Penjimatan asal',
                FinanceMoney.display(data.ceiling - data.price)),
            FinanceLine('Jumlah APK/VO', FinanceMoney.display(data.variation)),
            FinanceLine('Baki penjimatan', FinanceMoney.display(data.balance),
                isStrong: true, isWarning: data.balance.isNegative),
            for (final item in data.votes)
              FinanceLine('Baki di bawah ${item.label}',
                  FinanceMoney.display(item.amount),
                  isWarning: item.amount.isNegative),
          ],
        ),
      if (_savingRows.isEmpty)
        const AppEmptyState(title: 'Tiada projek',
            message: 'Penjimatan dikira selepas SST dan harga kontrak '
                'direkodkan.'),
      for (final item in _savingRows)
        _item(isDark, item.projectId, item.projectNo, item.title,
            item.contractorName, [
          FinanceLine('Vot / sumber', item.votes.join(', ')),
          FinanceLine('Siling peruntukan', FinanceMoney.display(item.ceiling)),
          FinanceLine('Harga kontrak', FinanceMoney.display(item.price)),
          FinanceLine('Penjimatan asal', FinanceMoney.display(item.original)),
          FinanceLine('Jumlah APK/VO', FinanceMoney.display(item.variation)),
          if (item.received > BigInt.zero)
            FinanceLine('Diterima', FinanceMoney.display(item.received)),
          if (item.given > BigInt.zero)
            FinanceLine('Digunakan projek lain',
                FinanceMoney.display(-item.given)),
          FinanceLine('Baki penjimatan', FinanceMoney.display(item.balance),
              isStrong: true, isWarning: item.balance.isNegative),
        ]),
    ];
  }

  List<Widget> _claimList(bool isDark) => [
    _view(_navigation.claimView, ClaimView.values,
        (value) => _navigation.claimView = value),
    const SizedBox(height: 12),
    _searchField(),
    const SizedBox(height: 12),
    if (_claims.isEmpty)
      const AppEmptyState(title: 'Tiada tuntutan',
          message: 'Buka projek dalam Komitmen untuk mendaftar tuntutan.'),
    for (final claim in _claims)
      _item(isDark, claim.projectId, claim.projectNo, claim.projectTitle,
          claim.contractorName, [
        const SizedBox(height: 8),
        ClaimBadge(claim.status),
        FinanceLine('Tuntutan', '${claim.claimNo} · ${claim.kind.label}'),
        FinanceLine('Tarikh terima',
            correspondenceDateDisplay(claim.receivedDate)),
        FinanceLine('Amaun dituntut', FinanceMoney.display(claim.claimed)),
        if (claim.certified != null)
          FinanceLine('Amaun diperakukan',
              FinanceMoney.display(claim.certified!), isStrong: true),
      ]),
  ];

  List<Widget> _content(bool isDark) {
    final data = _overview;
    switch (_navigation.tab) {
      case FinanceTab.summary:
        if (data == null) return const [];
        return [
          for (final row in data.exceeded) ...[
            AppAlert(
              title: 'Komitmen melebihi peruntukan',
              message: '${row.title}: lebih '
                  '${FinanceMoney.display(-row.uncommitted)}.',
              type: AppAlertType.warning,
            ),
            const SizedBox(height: 12),
          ],
          FinanceSummary(
            overview: data,
            onClaims: (view) {
              _navigation.claimView = view;
              _openTab(FinanceTab.claim);
            },
            onNoClaim: () {
              _navigation.commitmentView = CommitmentView.noClaim;
              _openTab(FinanceTab.commitment);
            },
          ),
          for (final row in data.rows)
            FinanceCard(title: row.title, children: [_bars(isDark, row)]),
        ];
      case FinanceTab.allocation:
        return data == null ? const [] : _allocations(isDark, data);
      case FinanceTab.commitment:
        return _commitmentList(isDark);
      case FinanceTab.saving:
        return _savingList(isDark);
      case FinanceTab.claim:
        return _claimList(isDark);
      case FinanceTab.report:
        final report = _report;
        return report == null
            ? const [] : [FinanceReportSection(data: report)];
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.allowsAccess()) {
      return const Center(child: Text('Akses kewangan tidak tersedia.'));
    }
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final openId = _navigation.openProjectId;
    final form = _form;
    final overview = _overview;
    final message = _message;
    final now = DateTime.now().year;
    return SingleChildScrollView(
      key: ValueKey('finance_scroll_$openId'),
      padding: const EdgeInsets.all(20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 860),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: openId != null ? [
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: _closeProject,
                  icon: const Icon(Icons.arrow_back),
                  label: const Text('Kembali ke Kewangan'),
                ),
              ),
              const SizedBox(height: 8),
              ProjectFinanceSection(
                key: ValueKey('finance_project_$openId'),
                projectId: openId,
                repository: widget.repository,
                forms: _navigation.forms,
                allowsAccess: widget.allowsAccess,
                showTitle: true,
              ),
            ] : [
              Text('Peruntukan & Kewangan', key: _topKey,
                  style: AppTypography.headingLarge(isDark)),
              const SizedBox(height: 4),
              Text('Rekod pemantauan. Bayaran sebenar dibuat melalui sistem '
                  'kewangan rasmi.', style: AppTypography.bodySmall(isDark)),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final (tab, label) in const [
                    (FinanceTab.summary, 'Ringkasan'),
                    (FinanceTab.allocation, 'Peruntukan'),
                    (FinanceTab.commitment, 'Komitmen'),
                    (FinanceTab.saving, 'Penjimatan'),
                    (FinanceTab.claim, 'Tuntutan & bayaran'),
                    (FinanceTab.report, 'Laporan'),
                  ])
                    ChoiceChip(
                      key: ValueKey('finance_tab_${tab.name}'),
                      label: Text(label),
                      selected: _navigation.tab == tab,
                      onSelected: (_) => _openTab(tab),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              if (_navigation.tab != FinanceTab.claim) ...[
                AppDropdown<int>(
                  label: 'Tahun kewangan',
                  initialValue: _year,
                  enabled: form == null,
                  items: [
                    for (var year = now + 2; year >= now - 6; year--)
                      DropdownMenuItem(value: year, child: Text('$year')),
                  ],
                  onChanged: (value) {
                    if (value == null) return;
                    _navigation.year = value;
                    unawaited(_load());
                  },
                ),
                const SizedBox(height: 16),
              ],
              if (message != null) ...[
                AppAlert(title: 'Makluman', message: message,
                    type: AppAlertType.info),
                const SizedBox(height: 16),
              ],
              if (form != null && overview != null &&
                  _navigation.tab == FinanceTab.allocation) ...[
                form.kind == FinanceFormKind.voidAllocation
                    ? _voidForm(form) : _allocationForm(form, overview),
                const SizedBox(height: 16),
              ],
              if (_error != null)
                AppErrorState(message: _error!.message,
                    onRetry: () => unawaited(_load()))
              else if (_loading)
                const AppLoadingState(title: 'Memuatkan kewangan')
              else ...[
                ..._content(isDark),
                if (_hasMore)
                  AppButton(
                    label: 'Papar lagi',
                    type: AppButtonType.secondary,
                    isLoading: _loadingMore,
                    onPressed: () => unawaited(_load(more: true)),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
