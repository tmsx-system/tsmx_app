import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../models/sales_workspace.dart';
import '../../../services/local_app_database.dart';
import '../../../services/native_file_service.dart';
import '../../../state/selling/sales_overview_state.dart';
import '../../../theme/app_colors.dart';
import '../../../utils/erp_format.dart';
import '../../../utils/num_parse.dart';
import '../../../widgets/erp/erp_empty_state.dart';
import '../../../widgets/erp/erp_error_box.dart';
import '../../../widgets/erp/erp_item_autocomplete_field.dart';
import '../collection/collection_widgets.dart';
import '../shared/sales_ui.dart';

const Color _salesGreen = Color(0xFF16A34A);
const Color _salesTeal = Color(0xFF14B8A6);

class SalesTopCustomersTab extends StatefulWidget {
  const SalesTopCustomersTab({super.key});

  @override
  State<SalesTopCustomersTab> createState() => _SalesTopCustomersTabState();
}

class _SalesTopCustomersTabState extends State<SalesTopCustomersTab>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  DateTime _fromDate = DateTime(DateTime.now().year, DateTime.now().month, 1);
  DateTime _toDate = DateTime(
    DateTime.now().year,
    DateTime.now().month,
    DateTime.now().day,
  );
  String _selectedCompany = '';
  List<String> _companyOptions = const [];
  String _selectedSalesPerson = '';
  List<String> _salesPersonOptions = const [];
  String _basedOn = 'Sales Order';
  String _range = 'Monthly';
  bool _filterLoading = true;
  List<SalesPersonCustomerRanking> _customers = const [];
  bool _loading = true;
  String? _error;
  int _requestVersion = 0;

  static const Duration _cacheTtl = Duration(hours: 12);
  static const _basedOnOptions = [
    'Sales Order',
    'Delivery Note',
    'Sales Invoice',
  ];
  static const _rangeOptions = ['Weekly', 'Monthly', 'Quarterly', 'Yearly'];

  DateTime get _periodStart =>
      DateTime(_fromDate.year, _fromDate.month, _fromDate.day);

  DateTime get _periodEnd => DateTime(_toDate.year, _toDate.month, _toDate.day);

  String get _periodKey => '${_dayKey(_fromDate)}_${_dayKey(_toDate)}';

  String _dayKey(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _loadFilterOptions();
      if (!mounted) return;
      await _loadCustomers();
    });
  }

  String _scopeKey(SalesOverviewState state) {
    final salesPerson = state.mobileAccess.shouldScopeSalesData
        ? state.currentSalesPerson ?? ''
        : _selectedSalesPerson.trim();
    return [
      state.selectedSiteBaseUrl.trim(),
      state.currentUser?.trim() ?? '',
      _selectedCompany.trim(),
      salesPerson,
      _basedOn,
      _range,
    ].join('|');
  }

  String _cacheKey(SalesOverviewState state) {
    return [
      'sales_overview',
      'customer_analytics_by_sales_person_table',
      _scopeKey(state),
      _periodKey,
    ].join('|');
  }

  Future<void> _loadFilterOptions() async {
    final state = context.read<SalesOverviewState>();
    try {
      await state.loadSellingFilterOptions();
      _companyOptions = state.sellingCompanies;
      _selectedCompany = state.sellingCompanyFilter.trim().isNotEmpty
          ? state.sellingCompanyFilter
          : state.preferredCompany(_companyOptions) ?? '';
      if (state.mobileAccess.shouldScopeSalesData) {
        _selectedSalesPerson = state.currentSalesPerson ?? '';
        _salesPersonOptions = [
          if (_selectedSalesPerson.isNotEmpty) _selectedSalesPerson,
        ];
      } else {
        _salesPersonOptions = await state.searchSellingFilterNames(
          doctype: 'Sales Person',
        );
      }
    } catch (_) {
      _companyOptions = const [];
      _salesPersonOptions = [
        if (state.currentSalesPerson?.isNotEmpty == true)
          state.currentSalesPerson!,
      ];
    } finally {
      if (mounted) setState(() => _filterLoading = false);
    }
  }

  Future<void> _loadCustomers({bool forceRemote = false}) async {
    final requestVersion = ++_requestVersion;
    final state = context.read<SalesOverviewState>();
    if (!state.canUseSales) {
      if (mounted) {
        setState(() {
          _customers = const [];
          _loading = false;
          _error = null;
        });
      }
      return;
    }

    final cacheKey = _cacheKey(state);
    if (!forceRemote) {
      final cached = await _readCustomers(cacheKey);
      if (cached != null && mounted && requestVersion == _requestVersion) {
        if (cached.isNotEmpty) {
          setState(() {
            _customers = cached;
            _error = null;
            _loading = false;
          });
          return;
        }
      }
    }

    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final customers = await state.fetchTopCustomersFromSalesAnalytics(
        from: _periodStart,
        to: _periodEnd,
        company: _selectedCompany,
        basedOn: _basedOn,
        salesPerson: state.mobileAccess.shouldScopeSalesData
            ? state.currentSalesPerson
            : _selectedSalesPerson,
        range: _range,
      );
      if (mounted && requestVersion == _requestVersion) {
        await _writeCustomers(cacheKey, customers);
        setState(() => _customers = customers);
      }
    } catch (error) {
      if (mounted && requestVersion == _requestVersion) {
        setState(() => _error = error.toString());
      }
    } finally {
      if (mounted && requestVersion == _requestVersion) {
        setState(() => _loading = false);
      }
    }
  }

  Future<List<SalesPersonCustomerRanking>?> _readCustomers(String key) async {
    final json = await LocalAppDatabase.instance.readJson(key);
    final rows = json?['rows'];
    if (rows is! List) return null;
    try {
      return rows
          .whereType<Map>()
          .map((row) => _customerFromJson(Map<String, dynamic>.from(row)))
          .toList();
    } catch (_) {
      return null;
    }
  }

  Future<void> _writeCustomers(
    String key,
    List<SalesPersonCustomerRanking> rows,
  ) {
    return LocalAppDatabase.instance.writeJson(key, {
      'rows': rows.map(_customerToJson).toList(),
    }, ttl: _cacheTtl);
  }

  SalesPersonCustomerRanking _customerFromJson(Map<String, dynamic> json) {
    return SalesPersonCustomerRanking(
      salesPerson: json['sales_person']?.toString() ?? '',
      customer: json['customer']?.toString() ?? '',
      customerName: json['customer_name']?.toString() ?? '',
      amount: NumParse.asDouble(json['amount']),
      orderCount: NumParse.asInt(json['order_count']),
      rank: NumParse.asInt(json['rank']),
    );
  }

  Map<String, dynamic> _customerToJson(SalesPersonCustomerRanking row) {
    return {
      'sales_person': row.salesPerson,
      'customer': row.customer,
      'customer_name': row.customerName,
      'amount': row.amount,
      'order_count': row.orderCount,
      'rank': row.rank,
    };
  }

  Future<void> _pickDate({required bool isFrom}) async {
    final current = isFrom ? _fromDate : _toDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(2020),
      lastDate: DateTime(DateTime.now().year + 2, 12, 31),
      helpText: isFrom ? 'Dari tanggal' : 'Sampai tanggal',
    );
    if (picked == null || !mounted) return;
    final next = DateTime(picked.year, picked.month, picked.day);
    setState(() {
      if (isFrom) {
        _fromDate = next;
        if (_fromDate.isAfter(_toDate)) _toDate = _fromDate;
      } else {
        _toDate = next;
        if (_toDate.isBefore(_fromDate)) _fromDate = _toDate;
      }
    });
    await _loadCustomers(forceRemote: true);
  }

  Future<void> _setCompany(String? company) async {
    final next = company?.trim() ?? '';
    if (next == _selectedCompany) return;
    setState(() => _selectedCompany = next);
    await _loadCustomers(forceRemote: true);
  }

  Future<void> _setBasedOn(String basedOn) async {
    if (basedOn == _basedOn) return;
    setState(() => _basedOn = basedOn);
    await _loadCustomers(forceRemote: true);
  }

  Future<void> _setSalesPerson(String? salesPerson) async {
    final next = salesPerson?.trim() ?? '';
    if (next == _selectedSalesPerson) return;
    setState(() => _selectedSalesPerson = next);
    await _loadCustomers(forceRemote: true);
  }

  Future<void> _setRange(String range) async {
    if (range == _range) return;
    setState(() => _range = range);
    await _loadCustomers(forceRemote: true);
  }

  Future<void> _exportCustomers() {
    return _shareCsv('customer_ranking_$_periodKey.csv', [
      [
        'Company',
        _selectedCompany.isEmpty ? 'Semua perusahaan' : _selectedCompany,
      ],
      ['Dari Tanggal', _dayKey(_fromDate)],
      ['Sampai Tanggal', _dayKey(_toDate)],
      ['Sumber', 'Sales Analytics by Sales Person'],
      ['Based On', _basedOn],
      ['Range', _range],
      [
        'Sales Person',
        _selectedSalesPerson.isEmpty ? 'Semua' : _selectedSalesPerson,
      ],
      ['Value Quantity', 'Value'],
      [],
      ['Rank', 'Customer', 'Customer Name', 'Nilai'],
      ..._customers.map(
        (row) => [row.rank, row.customer, row.customerName, row.amount],
      ),
    ]);
  }

  Future<void> _shareCsv(String fileName, List<List<Object?>> rows) async {
    if (rows.length <= 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Belum ada data untuk diexport')),
      );
      return;
    }
    final directory = await _exportDirectory();
    final file = File('${directory.path}/$fileName');
    final csv = rows
        .map((row) => row.map(_csvCell).join(','))
        .join(Platform.lineTerminator);
    await file.writeAsString(csv, flush: true);
    await NativeFileService.instance.saveFileToDownloads(
      sourcePath: file.path,
      fileName: fileName,
      mimeType: 'text/csv',
    );
    if (!mounted) return;
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'text/csv')],
        subject: fileName,
      ),
    );
  }

  String _csvCell(Object? value) {
    final text = value?.toString() ?? '';
    return '"${text.replaceAll('"', '""')}"';
  }

  Future<Directory> _exportDirectory() async {
    try {
      final downloads = await getDownloadsDirectory();
      if (downloads != null) {
        final directory = Directory('${downloads.path}/TMSX Hub');
        await directory.create(recursive: true);
        return directory;
      }
    } catch (_) {}

    final documents = await getApplicationDocumentsDirectory();
    final directory = Directory('${documents.path}/exports');
    await directory.create(recursive: true);
    return directory;
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final state = context.watch<SalesOverviewState>();
    final lockSalesPerson = state.mobileAccess.shouldScopeSalesData;
    return RefreshIndicator(
      onRefresh: () => _loadCustomers(forceRemote: true),
      child: ListView(
        padding: SalesUi.screenPaddingOf(context),
        children: [
          _CustomerAnalyticsFilterBar(
            from: _fromDate,
            to: _toDate,
            selectedCompany: _selectedCompany,
            companies: _companyOptions,
            selectedSalesPerson: _selectedSalesPerson,
            salesPersons: _salesPersonOptions,
            lockSalesPerson: lockSalesPerson,
            basedOn: _basedOn,
            basedOnOptions: _basedOnOptions,
            range: _range,
            rangeOptions: _rangeOptions,
            loading: _filterLoading,
            onPickFrom: () => _pickDate(isFrom: true),
            onPickTo: () => _pickDate(isFrom: false),
            onCompanyChanged: _setCompany,
            onSalesPersonChanged: _setSalesPerson,
            onBasedOnChanged: _setBasedOn,
            onRangeChanged: _setRange,
            onSearchSalesPerson: (query) async {
              final names = await state.searchSellingFilterNames(
                doctype: 'Sales Person',
                query: query,
              );
              return [
                for (final name in names) ErpItemOption(id: name, label: name),
              ];
            },
          ),
          SalesUi.gap(18),
          SalesInfoCard(
            padding: const EdgeInsets.all(14),
            accent: _salesGreen,
            child: Column(
              children: [
                CollectionSectionHeader(
                  title: 'Ranking Customer',
                  subtitle:
                      'Sales Analytics by Sales Person • $_basedOn • $_range • Value • ${_dayKey(_fromDate)} - ${_dayKey(_toDate)}',
                  icon: Icons.groups_2_rounded,
                  trailing: IconButton.filledTonal(
                    tooltip: 'Export CSV',
                    onPressed: _loading ? null : _exportCustomers,
                    icon: const Icon(Icons.file_download_outlined),
                  ),
                ),
                SalesUi.gap(10),
                if (_loading)
                  const LinearProgressIndicator()
                else if (_error != null)
                  ErpErrorBox(message: _error!)
                else if (_customers.isEmpty)
                  ErpEmptyState(
                    title: 'Belum ada customer pada periode ini',
                    message:
                        'Ranking customer dibaca dari Sales Analytics by Sales Person $_basedOn sesuai tanggal dan sales person yang dipilih.',
                  )
                else
                  ..._customers.map((row) => _CustomerRankingCard(row: row)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CustomerAnalyticsFilterBar extends StatelessWidget {
  const _CustomerAnalyticsFilterBar({
    required this.from,
    required this.to,
    required this.selectedCompany,
    required this.companies,
    required this.selectedSalesPerson,
    required this.salesPersons,
    required this.lockSalesPerson,
    required this.basedOn,
    required this.basedOnOptions,
    required this.range,
    required this.rangeOptions,
    required this.loading,
    required this.onPickFrom,
    required this.onPickTo,
    required this.onCompanyChanged,
    required this.onSalesPersonChanged,
    required this.onBasedOnChanged,
    required this.onRangeChanged,
    required this.onSearchSalesPerson,
  });

  final DateTime from;
  final DateTime to;
  final String selectedCompany;
  final List<String> companies;
  final String selectedSalesPerson;
  final List<String> salesPersons;
  final bool lockSalesPerson;
  final String basedOn;
  final List<String> basedOnOptions;
  final String range;
  final List<String> rangeOptions;
  final bool loading;
  final VoidCallback onPickFrom;
  final VoidCallback onPickTo;
  final ValueChanged<String?> onCompanyChanged;
  final ValueChanged<String?> onSalesPersonChanged;
  final ValueChanged<String> onBasedOnChanged;
  final ValueChanged<String> onRangeChanged;
  final Future<List<ErpItemOption>> Function(String query) onSearchSalesPerson;

  @override
  Widget build(BuildContext context) {
    final companyValue =
        selectedCompany.isEmpty || companies.contains(selectedCompany)
        ? selectedCompany
        : '';
    return SalesInfoCard(
      padding: const EdgeInsets.all(14),
      accent: _salesTeal,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: loading ? null : onPickFrom,
            child: InputDecorator(
              decoration: const InputDecoration(
                labelText: 'Dari Tanggal',
                prefixIcon: Icon(Icons.calendar_month_rounded),
                suffixIcon: Icon(Icons.expand_more_rounded),
              ),
              child: Text(
                _dateLabel(from),
                style: const TextStyle(
                  color: AppColors.navy,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: loading ? null : onPickTo,
            child: InputDecorator(
              decoration: const InputDecoration(
                labelText: 'Sampai Tanggal',
                prefixIcon: Icon(Icons.event_rounded),
                suffixIcon: Icon(Icons.expand_more_rounded),
              ),
              child: Text(
                _dateLabel(to),
                style: const TextStyle(
                  color: AppColors.navy,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          ErpSearchableFilterField(
            label: 'Perusahaan',
            selectedId: companyValue,
            decoration: const InputDecoration(
              labelText: 'Perusahaan',
              prefixIcon: Icon(Icons.business_rounded),
            ),
            allLabel: 'Semua perusahaan',
            options: [
              for (final company in companies)
                ErpItemOption(id: company, label: company),
            ],
            onSelected: loading ? (_) {} : onCompanyChanged,
          ),
          const SizedBox(height: 12),
          if (lockSalesPerson)
            InputDecorator(
              decoration: const InputDecoration(
                labelText: 'Sales Person',
                prefixIcon: Icon(Icons.person_outline_rounded),
              ),
              child: Text(
                selectedSalesPerson.isEmpty
                    ? 'Sales login'
                    : selectedSalesPerson,
                style: const TextStyle(
                  color: AppColors.navy,
                  fontWeight: FontWeight.w800,
                ),
              ),
            )
          else
            ErpSearchableFilterField(
              label: 'Sales Person',
              selectedId: selectedSalesPerson.isEmpty
                  ? null
                  : selectedSalesPerson,
              decoration: const InputDecoration(
                labelText: 'Sales Person',
                prefixIcon: Icon(Icons.person_search_rounded),
              ),
              allLabel: 'Semua',
              options: [
                for (final salesPerson in salesPersons)
                  ErpItemOption(id: salesPerson, label: salesPerson),
              ],
              onSearch: loading ? null : onSearchSalesPerson,
              onSelected: loading ? (_) {} : onSalesPersonChanged,
            ),
          const SizedBox(height: 12),
          const Text(
            'Based On',
            style: TextStyle(
              color: AppColors.slate,
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (var i = 0; i < basedOnOptions.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: _BasedOnChip(
                    label: basedOnOptions[i] == 'Sales Order'
                        ? 'SO'
                        : basedOnOptions[i] == 'Delivery Note'
                        ? 'DN'
                        : 'SI',
                    selected: basedOn == basedOnOptions[i],
                    onTap: loading
                        ? null
                        : () => onBasedOnChanged(basedOnOptions[i]),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            'Range',
            style: TextStyle(
              color: AppColors.slate,
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (var i = 0; i < rangeOptions.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: _BasedOnChip(
                    label: rangeOptions[i],
                    selected: range == rangeOptions[i],
                    onTap: loading
                        ? null
                        : () => onRangeChanged(rangeOptions[i]),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _BasedOnChip extends StatelessWidget {
  const _BasedOnChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? _salesGreen : _salesGreen.withValues(alpha: 0.10),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          height: 36,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _salesGreen.withValues(alpha: 0.24)),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? AppColors.white : _salesGreen,
              fontWeight: FontWeight.w900,
              fontSize: 12,
            ),
          ),
        ),
      ),
    );
  }
}

class _CustomerRankingCard extends StatelessWidget {
  const _CustomerRankingCard({required this.row});

  final SalesPersonCustomerRanking row;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: row.rank <= 3
                ? _salesGreen.withValues(alpha: 0.16)
                : _salesGreen.withValues(alpha: 0.10),
            foregroundColor: _salesGreen,
            child: Text(
              '${row.rank}',
              style: const TextStyle(fontWeight: FontWeight.w900),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  row.customerName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.navy,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  row.customer,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.slate,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Text(
            'Rp ${formatErpCurrency(row.amount)}',
            textAlign: TextAlign.right,
            style: const TextStyle(
              color: _salesGreen,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}

String _dateLabel(DateTime date) {
  const names = [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];
  if (date.month < 1 || date.month > 12) return '-';
  return '${date.day.toString().padLeft(2, '0')} ${names[date.month - 1]} ${date.year}';
}
