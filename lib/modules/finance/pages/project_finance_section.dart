import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../core/services/guarded_rpc_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../widgets/app_alert.dart';
import '../../../widgets/app_button.dart';
import '../../../widgets/app_filter_stats.dart' show revealResults;
import '../../../widgets/app_loading_state.dart';
import '../../correspondence/controllers/correspondence_transaction_recovery.dart';
import '../../correspondence/models/correspondence_models.dart' show JsonMap;
import '../../correspondence/widgets/correspondence_calendar_field.dart'
    show correspondenceDateDisplay;
import '../../projects/models/project_models.dart';
import '../../tasks/models/task_models.dart' show taskTimeLabel, taskToday;
import '../models/finance_models.dart';
import '../repositories/finance_repository.dart';
import '../widgets/finance_display.dart';
import '../widgets/finance_form_panel.dart';

/// All money records of one project: shared by Projek and Kewangan.
/// The server decides every permitted action.
class ProjectFinanceSection extends StatefulWidget {
  final String projectId;
  final int refreshToken;
  final FinanceRepository repository;
  final FinanceForms forms;
  final bool Function() allowsAccess;
  final bool showTitle;

  /// Scroll targets for the shortcuts at the top of a project.
  final GlobalKey? planKey;
  final GlobalKey? variationKey;

  const ProjectFinanceSection({
    super.key,
    required this.projectId,
    required this.repository,
    required this.forms,
    required this.allowsAccess,
    this.refreshToken = 0,
    this.showTitle = false,
    this.planKey,
    this.variationKey,
  });

  @override
  State<ProjectFinanceSection> createState() => _ProjectFinanceSectionState();
}

class _ProjectFinanceSectionState extends State<ProjectFinanceSection> {
  static const _maxVotes = 4;
  final _topKey = GlobalKey();
  ProjectFinance? _data;
  List<SavingTarget>? _targets;
  bool _busy = false;
  String? _message;
  bool _failed = false;

  FinanceForm? get _form {
    final form = widget.forms.current;
    return form?.projectId == widget.projectId ? form : null;
  }

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void didUpdateWidget(covariant ProjectFinanceSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refreshToken != widget.refreshToken) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_load());
      });
    }
  }

  Future<void> _load() async {
    if (!widget.allowsAccess()) return;
    try {
      final data = await widget.repository.project(widget.projectId);
      if (!mounted) return;
      setState(() => _data = data);
      // A kept savings form needs its project list again.
      if (_form?.kind == FinanceFormKind.saving && _targets == null) {
        final targets = await widget.repository.savingTargets(data.projectId);
        if (mounted) setState(() => _targets = targets);
      }
    } on RpcException catch (error) {
      if (mounted) _show(error.failure.message, failed: true);
    }
  }

  void _show(String? message, {bool failed = false}) => setState(() {
    _message = message;
    _failed = failed;
  });

  Future<void> _run(Future<ProjectMutationResult> Function() action,
      String success) async {
    if (_busy || !widget.allowsAccess()) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    var message = success;
    var failed = false;
    try {
      if ((await action()).isConflict) {
        message = 'Rekod ini baru diubah oleh pengguna lain. '
            'Semak maklumat terkini.';
        failed = true;
      }
    } on RpcException catch (error) {
      message = error.failure.message;
      failed = true;
    }
    if (!mounted) return;
    await _load();
    if (!mounted) return;
    setState(() => _busy = false);
    _show(message, failed: failed);
  }

  void _open(FinanceFormKind kind, {
    String? targetId, int version = 0, int year = 0,
    Map<String, String>? values,
  }) {
    setState(() {
      _message = null;
      widget.forms.current = FinanceForm(
        kind, CorrespondenceTransactionRecovery.newRequestId(),
        projectId: widget.projectId, targetId: targetId, version: version,
        year: year, values: values,
      );
    });
    revealResults(_topKey);
  }

  void _reference(String kind, String id, String title,
          Map<String, String?> values) =>
      _open(FinanceFormKind.reference, targetId: id, values: {
        'kind': kind,
        'title': title,
        for (final item in values.entries) item.key: item.value ?? '',
      });

  Widget _referenceLink(String label, VoidCallback onPressed, {Key? key}) =>
      Align(
        alignment: Alignment.centerRight,
        child: TextButton(
          key: key,
          onPressed: _busy || _form != null ? null : onPressed,
          child: Text(label),
        ),
      );

  Future<void> _openSaving(ProjectFinance data) async {
    if (_busy || !widget.allowsAccess()) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    List<SavingTarget>? targets;
    String? problem;
    try {
      targets = await widget.repository.savingTargets(data.projectId);
      if (targets.isEmpty) {
        problem = 'Tiada projek lain yang telah diluluskan di bawah vot dan '
            'tahun peruntukan yang sama.';
      }
    } on RpcException catch (error) {
      problem = error.failure.message;
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (problem != null) {
      _show(problem, failed: true);
      return;
    }
    _targets = targets;
    _open(FinanceFormKind.saving, values: {'transfer_date': taskToday()});
  }

  void _saved() {
    widget.forms.current = null;
    if (!mounted) return;
    _show('Rekod disimpan.');
    unawaited(_load());
  }

  // ---------------------------------------------------------------- Forms

  JsonMap _claimData(FinanceForm form) => {
    'claim_no': form.text('claim_no'),
    'kind': form.text('kind'),
    'received_date': form.text('received_date'),
    'amount': form.money('amount'),
  };

  static BigInt _sen(FinanceForm form, String key) {
    final amount = form.money(key);
    return amount == null ? BigInt.zero : ProjectMoney.sen(amount);
  }

  List<int> _projectionYears(ProjectFinance data) {
    final now = DateTime.now().year;
    return {
      for (final item in data.years) item.year,
      for (var year = now; year <= now + 4; year++) year,
    }.toList()..sort();
  }

  List<FinanceField> _voteFields(ProjectFinance data) => [
    for (var i = 1; i <= _maxVotes; i++) ...[
      FinanceField('vote_$i', 'Vot $i', FinanceFieldType.choice,
          isRequired: i == 1,
          options: {for (final vote in data.votes) vote.code: vote.label},
          isVisible: i == 1 ? null
              : (form) => form.text('vote_${i - 1}') != null),
      FinanceField('amount_$i', 'Amaun vot $i', FinanceFieldType.money,
          isVisible: (form) => form.text('vote_$i') != null),
    ],
  ];

  /// Visible vote rows, in order, without gaps.
  List<JsonMap> _voteItems(FinanceForm form) {
    final items = <JsonMap>[];
    for (var i = 1; i <= _maxVotes && form.text('vote_$i') != null; i++) {
      items.add({
        'vote_code': form.text('vote_$i'), 'amount': form.money('amount_$i'),
      });
    }
    return items;
  }

  Widget _panel(FinanceForm form, ProjectFinance data) {
    final repository = widget.repository;
    const claimFields = [
      FinanceField('claim_no', 'No. tuntutan', FinanceFieldType.text),
      FinanceField('kind', 'Jenis tuntutan', FinanceFieldType.choice,
          options: {
            'interim': 'Interim', 'completion': 'Siap kerja',
            'final': 'Muktamad',
          }),
      FinanceField('received_date', 'Tarikh terima', FinanceFieldType.date),
      FinanceField('amount', 'Amaun dituntut', FinanceFieldType.money),
    ];
    const reason =
        FinanceField('note', 'Sebab', FinanceFieldType.note);
    const note = FinanceField('note', 'Catatan', FinanceFieldType.note,
        isRequired: false);
    final (String title, String? description, List<FinanceField> fields,
        String rejection, Future<ProjectMutationResult> Function() submit,
        String? Function()? check) =
        switch (form.kind) {
      FinanceFormKind.projection => (
          'Unjuran tahunan',
          'Kos keseluruhan / siling: ${FinanceMoney.display(data.ceiling)}. '
              'Biarkan kosong bagi tahun yang tiada unjuran.',
          [
            for (final year in _projectionYears(data))
              FinanceField('y$year', 'Unjuran $year', FinanceFieldType.money,
                  isRequired: false),
          ],
          'Unjuran tidak diterima. Semak semula amaun.',
          () => repository.setProjection(data.projectId, form.version, [
            for (final year in _projectionYears(data))
              if (_sen(form, 'y$year') > BigInt.zero)
                {'year': year, 'amount': form.money('y$year')},
          ]),
          null,
        ),
      FinanceFormKind.votes => (
          'Pecahan vot P73 tahun ${form.year}',
          'Jumlah semua vot mesti sama dengan peruntukan P73 projek: '
              '${FinanceMoney.display(_p73(data, form.year))}.',
          _voteFields(data),
          'Pecahan vot tidak diterima. Semak jumlah dan vot berulang.',
          () => repository.setVotes(
              data.projectId, form.version, form.year, _voteItems(form)),
          () {
            final items = _voteItems(form);
            if (items.map((item) => item['vote_code']).toSet().length !=
                items.length) {
              return 'Vot yang sama dipilih dua kali.';
            }
            final total = items.fold(BigInt.zero, (sum, item) =>
                sum + ProjectMoney.sen(item['amount']! as String));
            return total == _p73(data, form.year) ? null
                : 'Jumlah pecahan ialah ${FinanceMoney.display(total)}, '
                    'sepatutnya '
                    '${FinanceMoney.display(_p73(data, form.year))}.';
          },
        ),
      FinanceFormKind.saving => (
          'Guna penjimatan untuk projek lain',
          'Baki penjimatan: ${[
            for (final item in data.saving.votes)
              '${item.label} ${FinanceMoney.display(item.amount)}',
          ].join(', ')}. Hanya projek di bawah vot yang sama disenaraikan.',
          [
            FinanceField('target', 'Vot dan projek penerima',
                FinanceFieldType.choice,
                options: {
                  for (final item in _targets ?? const <SavingTarget>[])
                    item.key: item.label,
                }),
            const FinanceField('amount', 'Amaun digunakan',
                FinanceFieldType.money),
            const FinanceField('transfer_date', 'Tarikh kelulusan',
                FinanceFieldType.date),
            const FinanceField('reference', 'No. rujukan kelulusan',
                FinanceFieldType.text),
            note,
          ],
          'Tidak diterima. Amaun tidak boleh melebihi baki penjimatan vot itu. '
              'Penjimatan P73, Pejabat Menteri Besar dan LKWA hanya boleh '
              'digunakan pada tahun peruntukan yang sama; semak tarikh '
              'kelulusan.',
          () {
            final parts = form.text('target')!.split('|');
            return repository.transferSaving(form.requestId, data.projectId, {
              'to_project_id': parts[0],
              'source': parts[1],
              'vote_code': parts[2].isEmpty ? null : parts[2],
              'amount': form.money('amount'),
              'transfer_date': form.text('transfer_date'),
              'reference': form.text('reference'),
              'note': form.text('note'),
            });
          },
          null,
        ),
      FinanceFormKind.reference => (
          form.values['title'] ?? 'Nombor rujukan',
          'Salin nombor daripada sistem kewangan rasmi. Kosongkan untuk '
              'membuangnya.',
          [
            if (form.values['kind'] == 'claim')
              const FinanceField('order_no', 'No. terimaan arahan bayaran',
                  FinanceFieldType.text, isRequired: false)
            else ...[
              const FinanceField('indent_no', 'No. inden',
                  FinanceFieldType.text, isRequired: false),
              if (form.values['kind'] == 'project')
                const FinanceField('indent_print_no', 'No. cetak inden',
                    FinanceFieldType.text, isRequired: false),
            ],
          ],
          'Nombor tidak diterima. Semak semula.',
          () {
            final kind = form.values['kind']!;
            return repository.setReference(kind, form.targetId!, {
              if (kind == 'claim') 'order_no': form.text('order_no')
              else 'indent_no': form.text('indent_no'),
              if (kind == 'project')
                'indent_print_no': form.text('indent_print_no'),
            });
          },
          null,
        ),
      FinanceFormKind.voidSaving => (
          'Batalkan penggunaan penjimatan',
          form.values['label'], const [reason],
          'Rekod ini tidak boleh dibatalkan.',
          () => repository.voidSaving(form.targetId!, form.text('note')),
          null,
        ),
      FinanceFormKind.variation => (
          'Arahan Perubahan Kerja (APK/VO)',
          'Rekod APK/VO yang telah diluluskan sahaja. Baki penjimatan '
              'sekarang: ${data.saving.balance == null ? '—'
                  : FinanceMoney.display(data.saving.balance!)}. Nilai yang '
              'melebihi baki ini masih boleh disimpan, dengan amaran.',
          const [
            FinanceField('reference', 'No. APK/VO', FinanceFieldType.text),
            FinanceField('direction', 'Perubahan', FinanceFieldType.choice,
                options: {
                  'add': 'Tambah nilai kontrak',
                  'reduce': 'Kurangkan nilai kontrak',
                }),
            FinanceField('amount', 'Nilai APK/VO', FinanceFieldType.money),
            FinanceField('approved_date', 'Tarikh kelulusan',
                FinanceFieldType.date),
            note,
          ],
          'APK/VO tidak diterima. Nilai kontrak tidak boleh kurang daripada '
              'tuntutan yang telah diperakukan atau dibayar.',
          () => repository.addVariation(form.requestId, data.projectId, {
            'reference': form.text('reference'),
            'direction': form.text('direction'),
            'amount': form.money('amount'),
            'approved_date': form.text('approved_date'),
            'note': form.text('note'),
          }),
          null,
        ),
      FinanceFormKind.voidVariation => (
          'Batalkan APK/VO ${form.values['label'] ?? ''}',
          null, const [reason],
          'APK/VO ini tidak boleh dibatalkan kerana nilai kontrak akan kurang '
              'daripada tuntutan yang telah direkodkan.',
          () => repository.voidVariation(form.targetId!, form.text('note')),
          null,
        ),
      FinanceFormKind.claim => (
          'Daftar tuntutan kontraktor', null, claimFields,
          'Tuntutan tidak diterima. Semak maklumat dan pastikan kontrak masih '
              'aktif.',
          () => repository.addClaim(
              form.requestId, data.projectId, _claimData(form)),
          null,
        ),
      FinanceFormKind.editClaim => (
          'Pinda tuntutan', null, claimFields,
          'Tuntutan tidak diterima. Semak semula maklumat.',
          () => repository.updateClaim(
              form.targetId!, form.version, _claimData(form)),
          null,
        ),
      FinanceFormKind.certify => (
          'Perakukan tuntutan ${form.values['label'] ?? ''}',
          'Isi nilai kerja yang anda sahkan.',
          const [
            FinanceField('amount', 'Amaun diperakukan',
                FinanceFieldType.money),
            note,
          ],
          'Amaun tidak diterima. Ia tidak boleh melebihi amaun dituntut atau '
              'baki nilai kontrak.',
          () => repository.advance(
              form.targetId!, form.version, ClaimAction.certify,
              amount: form.money('amount'), note: form.text('note')),
          null,
        ),
      FinanceFormKind.query => (
          'Kuiri tuntutan ${form.values['label'] ?? ''}',
          'Perakuan sedia ada akan dikosongkan dan PIC dimaklumkan.',
          const [reason], 'Kuiri tidak diterima. Isi sebab kuiri.',
          () => repository.advance(
              form.targetId!, form.version, ClaimAction.query,
              note: form.text('note')),
          null,
        ),
      FinanceFormKind.cancelClaim => (
          'Batalkan tuntutan ${form.values['label'] ?? ''}',
          null, const [reason], 'Tuntutan ini tidak boleh dibatalkan.',
          () => repository.advance(
              form.targetId!, form.version, ClaimAction.cancel,
              note: form.text('note')),
          null,
        ),
      FinanceFormKind.voidPayment => (
          'Batalkan rekod bayaran ${form.values['label'] ?? ''}',
          'Gunakan hanya jika rekod ini silap. Sejarahnya kekal disimpan.',
          const [reason],
          'Bayaran ini tidak boleh dibatalkan kerana tuntutan kemudian '
              'bergantung kepadanya.',
          () => repository.voidPayment(form.targetId!, form.text('note')),
          null,
        ),
      FinanceFormKind.payment || FinanceFormKind.allocation ||
      FinanceFormKind.voidAllocation => (
          'Rekod bayaran ${form.values['label'] ?? ''}',
          'Rekod bayaran yang telah dibuat dalam sistem kewangan rasmi. '
              'Jika beberapa vot, simpan satu rekod bagi setiap vot dengan '
              'nombor baucar yang sama.',
          [
            const FinanceField('voucher_no', 'No. baucar',
                FinanceFieldType.text),
            const FinanceField('payment_date', 'Tarikh bayaran',
                FinanceFieldType.date),
            FinanceField('source', 'Sumber', FinanceFieldType.choice,
                options: {
                  for (final item in FundingSource.values)
                    item.code: item.label,
                }),
            FinanceField('vote_code', 'Vot', FinanceFieldType.choice,
                options: {for (final vote in data.votes) vote.code: vote.label},
                isVisible: (form) => form.values['source'] == 'P73'),
            const FinanceField('gross', 'Nilai kerja dibayar',
                FinanceFieldType.money,
                helper: 'Sebelum sebarang potongan.'),
            const FinanceField('retention', 'Wang tahanan',
                FinanceFieldType.money, isRequired: false),
            const FinanceField('lad', 'Denda LAD', FinanceFieldType.money,
                isRequired: false),
            const FinanceField('deduction', 'Potongan lain',
                FinanceFieldType.money, isRequired: false),
            note,
          ],
          'Bayaran tidak diterima. Pastikan jumlah tidak melebihi amaun '
              'diperakukan dan tarikh tidak lebih awal daripada tarikh '
              'tuntutan diterima.',
          () => repository.recordPayment(form.requestId, form.targetId!, {
            'voucher_no': form.text('voucher_no'),
            'payment_date': form.text('payment_date'),
            'source': form.text('source'),
            'vote_code': form.text('source') == 'P73'
                ? form.text('vote_code') : null,
            'gross': form.money('gross'),
            'retention': form.money('retention'),
            'lad': form.money('lad'),
            'deduction': form.money('deduction'),
            'note': form.text('note'),
          }),
          () => _sen(form, 'retention') + _sen(form, 'lad') +
                  _sen(form, 'deduction') > _sen(form, 'gross')
              ? 'Jumlah potongan melebihi nilai kerja dibayar.' : null,
        ),
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: FinanceFormPanel(
        key: ValueKey(form.requestId),
        title: title,
        description: description,
        form: form,
        fields: fields,
        check: check,
        rejection: rejection,
        allowsAccess: widget.allowsAccess,
        onSubmit: submit,
        onSaved: _saved,
        onCancel: () => setState(() => widget.forms.current = null),
      ),
    );
  }

  static BigInt _p73(ProjectFinance data, int year) => data.years
      .where((item) => item.year == year).firstOrNull?.p73 ?? BigInt.zero;

  // ---------------------------------------------------------------- Cards

  Widget _button(String label, IconData icon, VoidCallback onPressed,
      {Key? key}) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: AppButton(
      key: key,
      label: label,
      icon: icon,
      type: AppButtonType.secondary,
      onPressed: _busy || _form != null ? null : onPressed,
    ),
  );

  Widget _contract(bool isDark, ProjectFinance data) {
    final value = data.contractValue;
    return FinanceCard(
      title: 'Kewangan projek',
      subtitle: data.isAwarded ? null
          : 'Komitmen bermula selepas tarikh SST dan harga kontrak diisi '
              'dalam Maklumat kontrak.',
      children: [
        FinanceLine('Nilai kontrak asal', data.contractPrice == null
            ? '—' : FinanceMoney.display(data.contractPrice!)),
        FinanceLine('Nilai kontrak semasa (selepas APK/VO)',
            value == null ? '—' : FinanceMoney.display(value), isStrong: true),
        FinanceLine('Jumlah bayaran', FinanceMoney.display(data.settled)),
        FinanceLine('Baki kontrak', data.balance == null
            ? '—' : FinanceMoney.display(data.balance!), isStrong: true),
        if (data.retention > BigInt.zero)
          FinanceLine('Wang tahanan (termasuk dalam baki)',
              FinanceMoney.display(data.retention)),
        FinanceLine('No. inden', data.indentNo ?? '—'),
        FinanceLine('No. cetak inden', data.indentPrintNo ?? '—'),
        FinanceBar(
          label: 'Kemajuan fizikal',
          value: '${data.progress}%',
          ratio: data.progress / 100,
          color: AppColors.primary(isDark),
        ),
        if (value != null)
          FinanceBar(
            label: 'Kemajuan kewangan',
            value: FinanceMoney.percent(data.settled, value),
            ratio: FinanceMoney.ratio(data.settled, value),
            color: AppColors.statusSuccess(isDark),
          ),
        if (data.canVoid)
          _button('Isi no. inden', Icons.tag, () => _reference(
              'project', data.projectId, 'No. inden projek', {
                'indent_no': data.indentNo,
                'indent_print_no': data.indentPrintNo,
              }), key: const Key('finance_indent')),
      ],
    );
  }

  Widget _saving(bool isDark, ProjectFinance data) {
    final saving = data.saving;
    final balance = saving.balance;
    return FinanceCard(
      title: 'Penjimatan projek',
      subtitle: 'Siling ditolak nilai kontrak. Digunakan untuk APK/VO, atau '
          'projek lain di bawah vot yang sama.',
      children: [
        FinanceLine('Siling peruntukan', FinanceMoney.display(data.ceiling)),
        if (balance == null)
          const FinanceLine('Penjimatan', 'Selepas harga kontrak diisi')
        else ...[
          FinanceLine('Harga kontrak',
              FinanceMoney.display(data.contractPrice!)),
          FinanceLine('Penjimatan asal',
              FinanceMoney.display(saving.original!), isStrong: true),
          FinanceLine('Jumlah APK/VO',
              FinanceMoney.display(saving.variation!)),
          if (saving.received > BigInt.zero)
            FinanceLine('Diterima daripada projek lain',
                FinanceMoney.display(saving.received)),
          if (saving.given > BigInt.zero)
            FinanceLine('Digunakan untuk projek lain',
                FinanceMoney.display(-saving.given)),
          FinanceLine('Baki penjimatan', FinanceMoney.display(balance),
              isStrong: true, isWarning: balance.isNegative),
          if (saving.votes.length > 1)
            for (final item in saving.votes)
              FinanceLine('Baki di bawah ${item.label}',
                  FinanceMoney.display(item.amount)),
          if (balance.isNegative) ...[
            const SizedBox(height: 12),
            const AppAlert(
              title: 'Melebihi siling projek',
              message: 'Gunakan penjimatan projek lain di bawah vot yang sama, '
                  'atau dapatkan peruntukan tambahan.',
              type: AppAlertType.warning,
            ),
          ],
        ],
        for (final item in saving.transfers) ...[
          FinanceLine(
            '${item.isOut ? 'Kepada' : 'Daripada'} ${item.otherNo} — '
                '${item.otherTitle}\n${item.bucket} · '
                '${correspondenceDateDisplay(item.transferDate)} · '
                '${item.reference}${item.isVoid ? ' · Dibatalkan' : ''}',
            FinanceMoney.display(item.isOut ? -item.amount : item.amount),
          ),
          if (item.note != null)
            Text(item.note!, style: AppTypography.bodySmall(isDark)),
          if (saving.canVoid && !item.isVoid)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: _busy || _form != null ? null : () => _open(
                    FinanceFormKind.voidSaving, targetId: item.id,
                    values: {
                      'label': '${FinanceMoney.display(item.amount)} · '
                          '${item.otherNo}',
                    }),
                child: const Text('Batalkan penggunaan'),
              ),
            ),
        ],
        if (saving.canShare && balance != null && balance > BigInt.zero)
          _button('Guna untuk projek lain', Icons.swap_horiz,
              () => unawaited(_openSaving(data)),
              key: const Key('finance_saving')),
      ],
    );
  }

  Widget _yearTable(bool isDark, ProjectFinance data) {
    Widget cell(String text, {bool isStrong = false, bool isLabel = false}) =>
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: isLabel ? Alignment.centerLeft : Alignment.centerRight,
            child: Text(text, style: isStrong
                ? AppTypography.label(isDark)
                : AppTypography.bodySmall(isDark)),
          ),
        );
    String amount(BigInt? value) => value == null ? '—'
        : FinanceMoney.display(value).replaceFirst('RM ', '');
    return Table(
      columnWidths: const {0: FlexColumnWidth(0.7)},
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      border: TableBorder(
          horizontalInside: BorderSide(color: AppColors.border(isDark))),
      children: [
        TableRow(children: [
          cell('Tahun', isStrong: true, isLabel: true),
          for (final label in ['Unjuran', 'Peruntukan', 'Dibayar'])
            cell(label, isStrong: true),
        ]),
        for (final item in data.years)
          TableRow(children: [
            cell('${item.year}', isLabel: true),
            cell(amount(item.projection)),
            cell(amount(item.funding)),
            cell(amount(item.paid)),
          ]),
        TableRow(children: [
          cell('Jumlah', isStrong: true, isLabel: true),
          cell(amount(data.projectionTotal), isStrong: true),
          cell(amount(data.fundingTotal), isStrong: true),
          cell(amount(data.paidTotal), isStrong: true),
        ]),
      ],
    );
  }

  Widget _plan(bool isDark, ProjectFinance data) {
    final total = data.projectionTotal;
    return FinanceCard(
      title: 'Siling dan unjuran mengikut tahun',
      subtitle: 'Kos keseluruhan / siling: '
          '${FinanceMoney.display(data.ceiling)}. Amaun dalam RM.',
      children: [
        _yearTable(isDark, data),
        if (total > BigInt.zero && total != data.ceiling) ...[
          const SizedBox(height: 12),
          AppAlert(
            title: 'Unjuran tidak sama dengan siling',
            message: 'Beza: ${FinanceMoney.display(data.ceiling - total)}.',
            type: AppAlertType.warning,
          ),
        ],
        if (data.canProject)
          _button('Isi unjuran tahunan', Icons.timeline, () => _open(
                FinanceFormKind.projection,
                version: data.planVersion,
                values: {
                  for (final item in data.years)
                    if (item.projection != null)
                      'y${item.year}': FinanceMoney.plain(item.projection!),
                },
              ), key: const Key('finance_projection')),
        for (final item in data.years)
          if (item.p73 != null) ...[
            FinanceLine('Vot P73 ${item.year}', item.votes.isNotEmpty
                ? [
                    for (final vote in item.votes)
                      '${vote.code}: ${FinanceMoney.display(vote.amount)}',
                  ].join('\n')
                : data.defaultVote ?? 'Belum ditetapkan',
                isWarning: item.hasStaleVotes ||
                    (item.votes.isEmpty && data.defaultVote == null)),
            if (item.hasStaleVotes)
              const AppAlert(
                title: 'Peruntukan P73 telah berubah',
                message: 'Kemas kini pecahan vot supaya jumlahnya sepadan.',
                type: AppAlertType.warning,
              ),
            if (data.canVote)
              _button('Tetapkan vot ${item.year}', Icons.call_split,
                  () => _open(
                        FinanceFormKind.votes,
                        version: data.planVersion,
                        year: item.year,
                        values: item.votes.isEmpty
                            ? {
                                'vote_1': data.defaultVote ?? '',
                                'amount_1': FinanceMoney.plain(item.p73!),
                              }
                            : {
                                for (var i = 0; i < item.votes.length; i++) ...{
                                  'vote_${i + 1}': item.votes[i].code,
                                  'amount_${i + 1}':
                                      FinanceMoney.plain(item.votes[i].amount),
                                },
                              },
                      ),
                  key: ValueKey('finance_votes_${item.year}')),
          ],
      ],
    );
  }

  Widget _variations(bool isDark, ProjectFinance data) => FinanceCard(
    title: 'Arahan Perubahan Kerja (APK/VO)',
    children: [
      if (data.variations.isEmpty)
        const FinanceLine('Tiada APK/VO direkodkan', ''),
      for (final item in data.variations) ...[
        FinanceLine(
          '${item.reference} · ${correspondenceDateDisplay(item.approvedDate)}'
              '${item.isVoid ? ' · Dibatalkan' : ''}',
          FinanceMoney.display(item.amount),
        ),
        if (item.note != null)
          Text(item.note!, style: AppTypography.bodySmall(isDark)),
        if (item.indentNo != null) FinanceLine('No. inden', item.indentNo!),
        if (data.canVoid && !item.isVoid)
          _referenceLink('Isi no. inden APK/VO', () => _reference(
              'variation', item.id, 'No. inden APK/VO ${item.reference}',
              {'indent_no': item.indentNo})),
        if (data.canVary && !item.isVoid)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: _busy || _form != null ? null : () => _open(
                  FinanceFormKind.voidVariation, targetId: item.id,
                  values: {'label': item.reference}),
              child: const Text('Batalkan APK/VO'),
            ),
          ),
      ],
      if (data.canVary)
        _button('Rekod APK/VO', Icons.add, () => _open(
              FinanceFormKind.variation, values: {
                'approved_date': taskToday(), 'direction': 'add',
              }), key: const Key('finance_variation')),
    ],
  );

  void _act(ProjectFinance data, FinanceClaim claim, ClaimAction action) {
    final label = claim.claimNo;
    void form(FinanceFormKind kind, [Map<String, String> values = const {}]) =>
        _open(kind, targetId: claim.id, version: claim.version,
            values: {'label': label, ...values});
    switch (action) {
      case ClaimAction.certify:
        form(FinanceFormKind.certify, {
          'amount': FinanceMoney.plain(claim.certified ?? claim.claimed),
        });
      case ClaimAction.pay:
        final source = data.sources.length == 1 ? data.sources.first.code : '';
        form(FinanceFormKind.payment, {
          'payment_date': taskToday(),
          'source': source,
          'vote_code': source == 'P73' ? data.defaultVote ?? '' : '',
          'gross': FinanceMoney.plain(claim.certified! - claim.paid),
        });
      case ClaimAction.query:
        form(FinanceFormKind.query);
      case ClaimAction.cancel:
        form(FinanceFormKind.cancelClaim);
      case ClaimAction.edit:
        form(FinanceFormKind.editClaim, {
          'claim_no': claim.claimNo,
          'kind': claim.kind.code,
          'received_date': claim.receivedDate,
          'amount': FinanceMoney.plain(claim.claimed),
        });
      case ClaimAction.check:
      case ClaimAction.request:
      case ClaimAction.complete:
      case ClaimAction.submit:
      case ClaimAction.resume:
        unawaited(_run(
            () => widget.repository.advance(claim.id, claim.version, action),
            'Status tuntutan $label dikemas kini.'));
      case ClaimAction.documents:
        break;
    }
  }

  Widget _payment(bool isDark, ProjectFinance data, FinancePayment item) =>
      Padding(
        padding: const EdgeInsets.only(top: 8, left: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FinanceLine(
              'Baucar ${item.voucherNo} · '
                  '${correspondenceDateDisplay(item.paymentDate)} · '
                  '${item.voteCode ?? item.source.label}'
                  '${item.isVoid ? ' · Dibatalkan' : ''}',
              FinanceMoney.display(item.gross),
              isStrong: !item.isVoid,
            ),
            if (item.retention > BigInt.zero)
              FinanceLine('Wang tahanan', FinanceMoney.display(-item.retention)),
            if (item.lad > BigInt.zero)
              FinanceLine('Denda LAD', FinanceMoney.display(-item.lad)),
            if (item.deduction > BigInt.zero)
              FinanceLine('Potongan lain', FinanceMoney.display(-item.deduction)),
            if (item.net != item.gross)
              FinanceLine('Bersih kepada kontraktor',
                  FinanceMoney.display(item.net)),
            if (item.note != null)
              Text(item.note!, style: AppTypography.bodySmall(isDark)),
            if (data.canVoid && !item.isVoid)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: _busy || _form != null ? null : () => _open(
                      FinanceFormKind.voidPayment, targetId: item.id,
                      values: {'label': item.voucherNo}),
                  child: const Text('Batalkan rekod bayaran'),
                ),
              ),
          ],
        ),
      );

  Widget _claim(bool isDark, ProjectFinance data, FinanceClaim claim) {
    final canTick = claim.actions.contains(ClaimAction.documents);
    final ticked = claim.documents.length;
    final waiting = canTick && !claim.actions.contains(ClaimAction.complete) &&
        (claim.status == ClaimStatus.checking ||
            claim.status == ClaimStatus.certifying);
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Tuntutan ${claim.claimNo} · ${claim.kind.label}',
              style: AppTypography.label(isDark)),
          const SizedBox(height: 8),
          ClaimBadge(claim.status),
          FinanceLine('Tarikh terima',
              correspondenceDateDisplay(claim.receivedDate)),
          FinanceLine('Amaun dituntut', FinanceMoney.display(claim.claimed)),
          FinanceLine('Amaun diperakukan', claim.certified == null
              ? 'Belum diperakukan' : FinanceMoney.display(claim.certified!)),
          if (claim.certifiedByName != null)
            FinanceLine('Diperakukan oleh', claim.certifiedByName!),
          FinanceLine('Dibayar', FinanceMoney.display(claim.paid)),
          FinanceLine('No. arahan bayaran', claim.orderNo ?? '—'),
          if (data.canVoid && claim.status != ClaimStatus.cancelled)
            _referenceLink('Isi no. arahan bayaran', () => _reference(
                'claim', claim.id, 'No. arahan bayaran ${claim.claimNo}',
                {'order_no': claim.orderNo}),
                key: ValueKey('finance_order_${claim.id}')),
          if (claim.status == ClaimStatus.queried)
            AppAlert(title: 'Sebab kuiri', message: claim.queryReason ?? '—',
                type: AppAlertType.warning),
          ExpansionTile(
            key: PageStorageKey('finance_documents_${claim.id}'),
            tilePadding: EdgeInsets.zero,
            shape: const Border(),
            title: Text('Semakan dokumen: $ticked daripada '
                '${ClaimDocument.values.length}',
                style: AppTypography.bodyMedium(isDark)),
            children: [
              for (final document in ClaimDocument.values)
                CheckboxListTile(
                  key: ValueKey('finance_document_${claim.id}_${document.code}'),
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: claim.documents.contains(document),
                  title: Text('${document.label}'
                      '${document.isRequired ? ' *' : ''}',
                      style: AppTypography.bodyMedium(isDark)),
                  onChanged: canTick && !_busy && _form == null
                      ? (value) => unawaited(_run(
                          () => widget.repository.setDocument(
                              claim, document, value ?? false),
                          'Semakan dokumen dikemas kini.'))
                      : null,
                ),
            ],
          ),
          if (waiting)
            Text(
              'Untuk mengesahkan dokumen lengkap: '
              '${[
                if (claim.certified == null) 'PIC perlu memperakukan amaun',
                if (claim.isLackingDocuments) 'tanda semua dokumen bertanda *',
              ].join(' dan ')}.',
              style: AppTypography.bodySmall(isDark)
                  .copyWith(color: AppColors.secondaryText(isDark)),
            ),
          for (final payment in data.payments)
            if (payment.claimId == claim.id) _payment(isDark, data, payment),
          for (final action in ClaimAction.values)
            if (action != ClaimAction.documents &&
                claim.actions.contains(action))
              _button(action.label, switch (action) {
                ClaimAction.certify => Icons.verified_outlined,
                ClaimAction.pay => Icons.payments_outlined,
                ClaimAction.query => Icons.help_outline,
                ClaimAction.cancel => Icons.block,
                ClaimAction.edit => Icons.edit_outlined,
                _ => Icons.arrow_forward,
              }, () => _act(data, claim, action),
                  key: ValueKey('finance_${action.code}_${claim.id}')),
          const SizedBox(height: 12),
          Divider(color: AppColors.border(isDark)),
        ],
      ),
    );
  }

  static int _activeClaims(ProjectFinance data) => data.claims
      .where((item) => item.status != ClaimStatus.cancelled).length;

  Widget _claims(bool isDark, ProjectFinance data) => FinanceCard(
    title: 'Tuntutan dan bayaran',
    subtitle: '${_activeClaims(data)} tuntutan direkodkan',
    children: [
      if (data.canClaim)
        _button('Daftar tuntutan', Icons.add, () => _open(
              FinanceFormKind.claim, values: {
                'received_date': taskToday(), 'kind': 'interim',
              }), key: const Key('finance_claim')),
      for (final claim in data.claims) _claim(isDark, data, claim),
    ],
  );

  Widget _history(bool isDark, ProjectFinance data) => FinanceCard(
    title: 'Sejarah kewangan',
    children: [
      if (data.events.isEmpty) const FinanceLine('Belum ada rekod', ''),
      for (final event in data.events)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(event.summary, style: AppTypography.bodyMedium(isDark)),
              Text('${event.actorName} · ${taskTimeLabel(event.createdAt)}',
                  style: AppTypography.caption(isDark)
                      .copyWith(color: AppColors.secondaryText(isDark))),
              if (event.note != null)
                Text(event.note!, style: AppTypography.bodySmall(isDark)),
            ],
          ),
        ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    if (!widget.allowsAccess()) return const SizedBox.shrink();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final data = _data;
    final form = _form;
    final message = _message;
    return Column(
      key: _topKey,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (message != null) ...[
          AppAlert(
            title: _failed ? 'Perlu perhatian' : 'Berjaya',
            message: message,
            type: _failed ? AppAlertType.warning : AppAlertType.success,
            actionLabel: _failed ? 'Muat semula' : null,
            onAction: _failed && !_busy ? () => unawaited(_load()) : null,
          ),
          const SizedBox(height: 16),
        ],
        if (data == null)
          message == null
              ? const AppLoadingState(title: 'Memuatkan kewangan projek',
                  compact: true)
              : const SizedBox.shrink()
        else ...[
          if (widget.showTitle) ...[
            Text(data.projectNo, style: AppTypography.label(isDark)),
            const SizedBox(height: 4),
            Text(data.title, style: AppTypography.headingMedium(isDark)),
            if (data.contractorName != null)
              Text(data.contractorName!,
                  style: AppTypography.bodyMedium(isDark)),
            const SizedBox(height: 16),
          ],
          if (form != null &&
              (form.kind != FinanceFormKind.saving || _targets != null))
            _panel(form, data),
          _contract(isDark, data),
          _saving(isDark, data),
          KeyedSubtree(key: widget.planKey, child: _plan(isDark, data)),
          KeyedSubtree(
              key: widget.variationKey, child: _variations(isDark, data)),
          _claims(isDark, data),
          _history(isDark, data),
        ],
      ],
    );
  }
}
