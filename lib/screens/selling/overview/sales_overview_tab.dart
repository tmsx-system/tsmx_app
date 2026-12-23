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
import '../../../widgets/erp/erp_item_autocomplete_field.dart';
import '../../../utils/erp_format.dart';
import '../../../utils/num_parse.dart';
import '../../../widgets/erp/erp_empty_state.dart';
import '../../../widgets/erp/erp_error_box.dart';
import '../collection/collection_widgets.dart';
import '../shared/sales_ui.dart';

enum _DailySalesDocType { salesOrder, deliveryNote, salesInvoice }

enum _DailySalesSort { itemGroup, qty, amount }

const Color _salesGreen = Color(0xFF16A34A);
const Color _salesTeal = Color(0xFF14B8A6);
const Color _salesBlue = Color(0xFF3B82F6);

class SalesOverviewTab extends StatefulWidget {
  final ValueChanged<int> onMenuSelected;
  final ValueChanged<int>? onOrderTabSelected;

  const SalesOverviewTab({
    super.key,
    required this.onMenuSelected,
    this.onOrderTabSelected,
  });

  @override
  State<SalesOverviewTab> createState() => _SalesOverviewTabState();
}

class _SalesOverviewTabState extends State<SalesOverviewTab> {
  DateTime _fromDate = DateTime(DateTime.now().year, DateTime.now().month, 1);
  DateTime _toDate = DateTime(DateTime.now().year, DateTime.now().month + 1, 0);
  String _selectedCompany = '';
  List<String> _companyOptions = const [];
  String _selectedSalesPerson = 'all';
  List<String> _salesPersonOptions = const [];
  List<String> _salesGroupOptions = const [];
  String _selectedItemGroup = '';
  List<String> _itemGroupOptions = const [];
  String _selectedBrand = '';
  List<String> _brandOptions = const [];
  String _selectedCustomer = '';
  String _selectedCustomerName = '';
  String _selectedTerritory = '';
  List<String> _territoryOptions = const [];
  bool _showReturnEntries = false;
  bool _filterLoading = true;
  _DailySalesDocType _dailyDocType = _DailySalesDocType.salesOrder;
  _DailySalesSort _dailySort = _DailySalesSort.amount;
  DailySalesReport _dailyReport = const DailySalesReport();
  bool _dailyReportLoading = true;
  int _dailyRequestVersion = 0;
  String? _dailyReportError;
  List<CollectionRanking> _ranking = const [];
  bool _rankingLoading = true;
  int _rankingRequestVersion = 0;
  String? _rankingError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _loadFilterOptions();
      if (!mounted) return;
      _startInitialLoads();
    });
  }

  String get _dailyDoctype => switch (_dailyDocType) {
    _DailySalesDocType.deliveryNote => 'Delivery Note',
    _DailySalesDocType.salesInvoice => 'Sales Invoice',
    _ => 'Sales Order',
  };

  String get _dailyReportFilePrefix => switch (_dailyDocType) {
    _DailySalesDocType.deliveryNote => 'delivery_note_report',
    _DailySalesDocType.salesInvoice => 'sales_invoice_report',
    _ => 'sales_order_report',
  };

  static const Duration _salesOverviewCacheTtl = Duration(hours: 12);
  static const String _salesOverviewCachePrefix = 'sales_overview';

  DateTime get _periodStart =>
      DateTime(_fromDate.year, _fromDate.month, _fromDate.day);

  DateTime get _periodEnd => DateTime(_toDate.year, _toDate.month, _toDate.day);

  String get _periodKey => '${_dayKey(_fromDate)}_${_dayKey(_toDate)}';

  String _dayKey(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  String _scopeKey(SalesOverviewState state) {
    final salesPerson = state.mobileAccess.shouldScopeSalesData
        ? state.currentSalesPerson ?? ''
        : _selectedSalesPerson.trim();
    return [
      state.selectedSiteBaseUrl.trim(),
      state.currentUser?.trim() ?? '',
      _selectedCompany.trim(),
      salesPerson,
      _selectedItemGroup.trim(),
      _selectedBrand.trim(),
      _selectedCustomer.trim(),
      _selectedTerritory.trim(),
      _showReturnEntries ? 'returns' : 'sales',
    ].join('|');
  }

  String _dailyCacheKey(SalesOverviewState state, _DailySalesDocType type) {
    return [
      _salesOverviewCachePrefix,
      'spwts_range',
      _scopeKey(state),
      type.name,
      _periodKey,
    ].join('|');
  }

  String _rankingCacheKey(SalesOverviewState state) {
    return [
      _salesOverviewCachePrefix,
      'collection_ranking',
      _scopeKey(state),
      _periodKey,
    ].join('|');
  }

  void _startInitialLoads() {
    _loadDailyReport();
    _startDeferredRankingLoad();
  }

  void _startDeferredRankingLoad({bool forceRemote = false}) {
    Future<void>.delayed(const Duration(milliseconds: 250), () {
      if (!mounted) return;
      _loadRanking(forceRemote: forceRemote);
    });
  }

  Future<void> _loadFilterOptions() async {
    final state = context.read<SalesOverviewState>();
    try {
      if (state.mobileAccess.shouldScopeSalesData) {
        await state.loadSellingFilterOptions();
        _companyOptions = state.sellingCompanies;
        _selectedCompany = state.sellingCompanyFilter.trim().isNotEmpty
            ? state.sellingCompanyFilter
            : state.preferredCompany(_companyOptions) ?? '';
        _selectedSalesPerson = state.currentSalesPerson ?? 'all';
        _salesPersonOptions = [
          if (state.currentSalesPerson?.isNotEmpty == true)
            state.currentSalesPerson!,
        ];
        _salesGroupOptions = const [];
      } else {
        await state.loadSellingFilterOptions();
        _companyOptions = state.sellingCompanies;
        _selectedCompany = state.sellingCompanyFilter.trim().isNotEmpty
            ? state.sellingCompanyFilter
            : state.preferredCompany(_companyOptions) ?? '';
        _salesGroupOptions = state.sellingSalesGroups;
        _salesPersonOptions = await _loadSalesPersonOptions(state);
        if (_selectedSalesPerson != 'all' &&
            !_salesPersonOptions.contains(_selectedSalesPerson) &&
            !_salesGroupOptions.contains(_selectedSalesPerson)) {
          _selectedSalesPerson = 'all';
        }
      }
      _itemGroupOptions = await _loadNamedOptions(state, 'Item Group');
      _brandOptions = await _loadNamedOptions(state, 'Brand');
      _territoryOptions = await _loadNamedOptions(state, 'Territory');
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

  Future<List<String>> _loadNamedOptions(
    SalesOverviewState state,
    String doctype,
  ) async {
    try {
      return await state.searchSellingFilterNames(doctype: doctype);
    } catch (_) {
      return const [];
    }
  }

  Future<List<String>> _loadSalesPersonOptions(SalesOverviewState state) async {
    final names = <String>{
      ..._salesGroupOptions,
      ...await _loadNamedOptions(state, 'Sales Person'),
    }.toList()..sort();
    return names;
  }

  Future<void> _loadDailyReport({bool forceRemote = false}) async {
    final requestVersion = ++_dailyRequestVersion;
    final state = context.read<SalesOverviewState>();
    if (!state.canUseSales) {
      if (mounted) {
        setState(() {
          _dailyReport = const DailySalesReport();
          _dailyReportLoading = false;
          _dailyReportError = null;
        });
      }
      return;
    }
    final cacheKey = _dailyCacheKey(state, _dailyDocType);
    if (!forceRemote) {
      final cached = await _readDailyReport(cacheKey);
      if (cached != null && mounted && requestVersion == _dailyRequestVersion) {
        if (!cached.isEmpty) {
          setState(() {
            _dailyReport = cached;
            _dailyReportError = null;
            _dailyReportLoading = false;
          });
          return;
        }
      }
    }
    setState(() {
      _dailyReportLoading = true;
      _dailyReportError = null;
    });
    try {
      final report = await state.fetchDailySalesReport(
        doctype: _dailyDoctype,
        from: _periodStart,
        to: _periodEnd,
        salesPerson: _selectedReportSalesPerson(state),
        company: _selectedCompany,
        itemGroup: _selectedItemGroup,
        brand: _selectedBrand,
        customer: _selectedCustomer,
        territory: _selectedTerritory,
        showReturnEntries: _showReturnEntries,
      );
      if (mounted && requestVersion == _dailyRequestVersion) {
        await _writeDailyReport(cacheKey, report);
        setState(() => _dailyReport = report);
      }
    } catch (error) {
      if (mounted && requestVersion == _dailyRequestVersion) {
        final message = error.toString();
        setState(() {
          _dailyReport = const DailySalesReport();
          _dailyReportError = message;
        });
      }
    } finally {
      if (mounted && requestVersion == _dailyRequestVersion) {
        setState(() => _dailyReportLoading = false);
      }
    }
  }

  void _setDailyDocType(_DailySalesDocType type) {
    if (_dailyDocType == type) return;
    setState(() => _dailyDocType = type);
    _loadDailyReport();
  }

  Future<void> _openOverviewFilterSheet() async {
    final result = await showModalBottomSheet<_SalesOverviewFilterValue>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.white,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (context) => _SalesOverviewFilterSheet(
        initialFrom: _fromDate,
        initialTo: _toDate,
        initialCompany: _selectedCompany,
        initialSalesPerson: _selectedSalesPerson,
        initialItemGroup: _selectedItemGroup,
        initialBrand: _selectedBrand,
        initialCustomer: _selectedCustomer,
        initialCustomerName: _selectedCustomerName,
        initialTerritory: _selectedTerritory,
        initialShowReturnEntries: _showReturnEntries,
        companies: _companyOptions,
        salesPersons: _salesPersonOptions,
        itemGroups: _itemGroupOptions,
        brands: _brandOptions,
        territories: _territoryOptions,
        lockSalesPerson: context
            .read<SalesOverviewState>()
            .mobileAccess
            .shouldScopeSalesData,
        loading: _filterLoading,
      ),
    );
    if (result == null || !mounted) return;
    setState(() {
      _fromDate = result.from;
      _toDate = result.to;
      _selectedCompany = result.company;
      _selectedSalesPerson = result.salesPerson;
      _selectedItemGroup = result.itemGroup;
      _selectedBrand = result.brand;
      _selectedCustomer = result.customer;
      _selectedCustomerName = result.customerName;
      _selectedTerritory = result.territory;
      _showReturnEntries = result.showReturnEntries;
    });
    await _reloadReports(forceRemote: true);
  }

  Future<void> _loadRanking({bool forceRemote = false}) async {
    final requestVersion = ++_rankingRequestVersion;
    final state = context.read<SalesOverviewState>();
    final canViewRanking = _canViewRanking(state);
    if (!canViewRanking) {
      if (mounted) {
        setState(() {
          _ranking = const [];
          _rankingLoading = false;
          _rankingError = null;
        });
      }
      return;
    }
    setState(() {
      _rankingLoading = canViewRanking;
      _rankingError = null;
    });
    await _loadCollectionRanking(
      state: state,
      requestVersion: requestVersion,
      parentSalesPerson: _selectedParentSalesPerson(state),
      filterSalesPerson: _selectedRankingSalesPerson(state),
      forceRemote: forceRemote,
    );
  }

  Future<void> _loadCollectionRanking({
    required SalesOverviewState state,
    required int requestVersion,
    required String? parentSalesPerson,
    required String? filterSalesPerson,
    bool forceRemote = false,
  }) async {
    final cacheKey = _rankingCacheKey(state);
    if (!forceRemote) {
      final cached = await _readCollectionRanking(cacheKey);
      if (cached != null &&
          mounted &&
          requestVersion == _rankingRequestVersion) {
        if (cached.isNotEmpty) {
          setState(() {
            _ranking = cached;
            _rankingError = null;
            _rankingLoading = false;
          });
          return;
        }
      }
    }
    try {
      final ranking = await state.fetchCollectionRanking(
        from: _periodStart,
        to: _periodEnd,
        filterSalesPerson: filterSalesPerson,
        parentSalesPerson: parentSalesPerson,
        company: _selectedCompany,
      );
      if (mounted && requestVersion == _rankingRequestVersion) {
        await _writeCollectionRanking(cacheKey, ranking);
        setState(() => _ranking = ranking);
      }
    } catch (error) {
      if (mounted && requestVersion == _rankingRequestVersion) {
        setState(() => _rankingError = error.toString());
      }
    } finally {
      if (mounted && requestVersion == _rankingRequestVersion) {
        setState(() => _rankingLoading = false);
      }
    }
  }

  Future<void> _reloadReports({bool forceRemote = false}) async {
    await _loadDailyReport(forceRemote: forceRemote);
    _startDeferredRankingLoad(forceRemote: forceRemote);
  }

  Future<DailySalesReport?> _readDailyReport(String key) async {
    final json = await LocalAppDatabase.instance.readJson(key);
    if (json == null) return null;
    try {
      return _dailyReportFromJson(json);
    } catch (_) {
      return null;
    }
  }

  Future<void> _writeDailyReport(String key, DailySalesReport report) {
    return LocalAppDatabase.instance.writeJson(
      key,
      _dailyReportToJson(report),
      ttl: _salesOverviewCacheTtl,
    );
  }

  Future<List<CollectionRanking>?> _readCollectionRanking(String key) async {
    final json = await LocalAppDatabase.instance.readJson(key);
    final rows = json?['rows'];
    if (rows is! List) return null;
    try {
      return rows
          .whereType<Map>()
          .map(
            (row) => _collectionRankingFromJson(Map<String, dynamic>.from(row)),
          )
          .toList();
    } catch (_) {
      return null;
    }
  }

  Future<void> _writeCollectionRanking(
    String key,
    List<CollectionRanking> rows,
  ) {
    return LocalAppDatabase.instance.writeJson(key, {
      'rows': rows.map(_collectionRankingToJson).toList(),
    }, ttl: _salesOverviewCacheTtl);
  }

  DailySalesReport _dailyReportFromJson(Map<String, dynamic> json) {
    final itemRows = json['items'];
    final customerRows = json['customers'];
    return DailySalesReport(
      items: itemRows is List
          ? itemRows
                .whereType<Map>()
                .map(
                  (row) => _dailyItemFromJson(Map<String, dynamic>.from(row)),
                )
                .toList()
          : const [],
      customers: customerRows is List
          ? customerRows
                .whereType<Map>()
                .map(
                  (row) =>
                      _dailyCustomerFromJson(Map<String, dynamic>.from(row)),
                )
                .toList()
          : const [],
      totalQty: NumParse.asDouble(json['total_qty']),
      totalAmount: NumParse.asDouble(json['total_amount']),
    );
  }

  Map<String, dynamic> _dailyReportToJson(DailySalesReport report) {
    return {
      'items': report.items.map(_dailyItemToJson).toList(),
      'customers': report.customers.map(_dailyCustomerToJson).toList(),
      'total_qty': report.totalQty,
      'total_amount': report.totalAmount,
    };
  }

  DailySalesItemSummary _dailyItemFromJson(Map<String, dynamic> json) {
    return DailySalesItemSummary(
      itemLabel: json['item_label']?.toString() ?? '',
      itemGroup: json['item_group']?.toString() ?? '',
      qty: NumParse.asDouble(json['qty']),
      amount: NumParse.asDouble(json['amount']),
      uom: json['uom']?.toString() ?? '',
    );
  }

  Map<String, dynamic> _dailyItemToJson(DailySalesItemSummary item) {
    return {
      'item_label': item.itemLabel,
      'item_group': item.itemGroup,
      'qty': item.qty,
      'amount': item.amount,
      'uom': item.uom,
    };
  }

  DailySalesCustomerSummary _dailyCustomerFromJson(Map<String, dynamic> json) {
    final itemRows = json['items'];
    return DailySalesCustomerSummary(
      customer: json['customer']?.toString() ?? '',
      items: itemRows is List
          ? itemRows
                .whereType<Map>()
                .map(
                  (row) => _dailyItemFromJson(Map<String, dynamic>.from(row)),
                )
                .toList()
          : const [],
      totalAmount: NumParse.asDouble(json['total_amount']),
    );
  }

  Map<String, dynamic> _dailyCustomerToJson(
    DailySalesCustomerSummary customer,
  ) {
    return {
      'customer': customer.customer,
      'items': customer.items.map(_dailyItemToJson).toList(),
      'total_amount': customer.totalAmount,
    };
  }

  CollectionRanking _collectionRankingFromJson(Map<String, dynamic> json) {
    return CollectionRanking(
      salesPerson: json['sales_person']?.toString() ?? '',
      amount: NumParse.asDouble(json['amount']),
      rank: NumParse.asInt(json['rank']),
    );
  }

  Map<String, dynamic> _collectionRankingToJson(CollectionRanking row) {
    return {
      'sales_person': row.salesPerson,
      'amount': row.amount,
      'rank': row.rank,
    };
  }

  bool _canViewRanking(SalesOverviewState state) {
    return state.isSalesManagerRole || state.mobileAccess.isAdministrator;
  }

  String? _selectedReportSalesPerson(SalesOverviewState state) {
    if (state.mobileAccess.shouldScopeSalesData) {
      return state.currentSalesPerson;
    }
    final salesPerson = _selectedSalesPerson.trim();
    if (salesPerson.isEmpty || salesPerson.toLowerCase() == 'all') return null;
    return salesPerson;
  }

  String? _selectedParentSalesPerson(SalesOverviewState state) {
    if (state.mobileAccess.shouldScopeSalesData) return null;
    final salesPerson = _selectedSalesPerson.trim();
    if (salesPerson.isEmpty || salesPerson.toLowerCase() == 'all') return null;
    if (_salesGroupOptions.contains(salesPerson)) return salesPerson;
    return null;
  }

  String? _selectedRankingSalesPerson(SalesOverviewState state) {
    if (state.mobileAccess.shouldScopeSalesData) {
      return state.currentSalesPerson;
    }
    final salesPerson = _selectedSalesPerson.trim();
    if (salesPerson.isEmpty || salesPerson.toLowerCase() == 'all') return null;
    if (_salesGroupOptions.contains(salesPerson)) return null;
    return salesPerson;
  }

  String get _selectedSalesPersonLabel {
    if (_selectedSalesPerson.trim().isEmpty || _selectedSalesPerson == 'all') {
      return 'Semua sales person';
    }
    return _selectedSalesPerson;
  }

  List<DailySalesItemSummary> _sortedDailyItems() {
    final items = [..._dailyReport.items];
    items.sort((a, b) {
      switch (_dailySort) {
        case _DailySalesSort.itemGroup:
          final groupComparison = a.itemGroup.compareTo(b.itemGroup);
          if (groupComparison != 0) return groupComparison;
          return a.itemLabel.compareTo(b.itemLabel);
        case _DailySalesSort.qty:
          final qtyComparison = b.qty.compareTo(a.qty);
          if (qtyComparison != 0) return qtyComparison;
          return a.itemLabel.compareTo(b.itemLabel);
        case _DailySalesSort.amount:
          final amountComparison = b.amount.compareTo(a.amount);
          if (amountComparison != 0) return amountComparison;
          return a.itemLabel.compareTo(b.itemLabel);
      }
    });
    return items;
  }

  String _csvCell(Object? value) {
    final text = value?.toString() ?? '';
    return '"${text.replaceAll('"', '""')}"';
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

  Future<Directory> _exportDirectory() async {
    try {
      final downloads = await getDownloadsDirectory();
      if (downloads != null) {
        final directory = Directory('${downloads.path}/TMSX Hub');
        await directory.create(recursive: true);
        return directory;
      }
    } catch (_) {
      // Android can restrict public Downloads access; use app documents below.
    }

    final documents = await getApplicationDocumentsDirectory();
    final directory = Directory('${documents.path}/exports');
    await directory.create(recursive: true);
    return directory;
  }

  String get _dateFileLabel => _periodKey;

  List<List<Object?>> _dailyCustomerExportRows() {
    final rows = <List<Object?>>[];
    for (final customer in _dailyReport.customers) {
      final customerQty = customer.items.fold<double>(
        0,
        (total, item) => total + item.qty,
      );
      for (final item in customer.items) {
        rows.add([
          customer.customer,
          item.itemLabel,
          item.qty,
          item.uom,
          item.amount,
          '',
        ]);
      }
      rows.add([
        customer.customer,
        'TOTAL CUSTOMER',
        customerQty,
        '',
        '',
        customer.totalAmount,
      ]);
      rows.add([]);
    }
    return rows;
  }

  Future<void> _exportDailyReport() {
    return _shareCsv('${_dailyReportFilePrefix}_$_dateFileLabel.csv', [
      ['Tipe Dokumen', _dailyDoctype],
      ['Dari Tanggal', _dayKey(_periodStart)],
      ['Sampai Tanggal', _dayKey(_periodEnd)],
      [
        'Company',
        _selectedCompany.isEmpty ? 'Semua perusahaan' : _selectedCompany,
      ],
      ['Sales Person', _selectedSalesPersonLabel],
      ['Item Group', _selectedItemGroup.isEmpty ? 'Semua' : _selectedItemGroup],
      ['Brand', _selectedBrand.isEmpty ? 'Semua' : _selectedBrand],
      [
        'Customer',
        _selectedCustomerName.isNotEmpty
            ? _selectedCustomerName
            : (_selectedCustomer.isEmpty ? 'Semua' : _selectedCustomer),
      ],
      ['Territory', _selectedTerritory.isEmpty ? 'Semua' : _selectedTerritory],
      ['Show Return Entries', _showReturnEntries ? 'Ya' : 'Tidak'],
      [],
      ['Item Group', 'Item', 'Qty', 'UOM', 'Omzet'],
      ..._sortedDailyItems().map(
        (item) => [
          item.itemGroup,
          item.itemLabel,
          item.qty,
          item.uom,
          item.amount,
        ],
      ),
      ['TOTAL SALES', '', _dailyReport.totalQty, '', _dailyReport.totalAmount],
      [],
      ['Customer', 'Item', 'Qty', 'UOM', 'Omzet Item', 'Total Customer'],
      ..._dailyCustomerExportRows(),
    ]);
  }

  Future<void> _exportCollectionRanking() {
    return _shareCsv('ranking_collection_$_dateFileLabel.csv', [
      [
        'Company',
        _selectedCompany.isEmpty ? 'Semua perusahaan' : _selectedCompany,
      ],
      ['Tanggal', _dateFileLabel],
      ['Sales Person', _selectedSalesPersonLabel],
      [],
      ['Rank', 'Sales Person', 'Nilai'],
      ..._ranking.take(5).map((row) => [row.rank, row.salesPerson, row.amount]),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<SalesOverviewState>();
    final canViewRanking = _canViewRanking(state);
    return RefreshIndicator(
      onRefresh: () async {
        await state.refreshDataForCurrentRole();
        await _reloadReports(forceRemote: true);
      },
      child: ListView(
        padding: SalesUi.screenPaddingOf(context),
        children: [
          _SalesOverviewFilterCard(
            from: _fromDate,
            to: _toDate,
            selectedCompany: _selectedCompany,
            selectedSalesPerson: _selectedSalesPerson,
            lockSalesPerson: state.mobileAccess.shouldScopeSalesData,
            onOpenFilter: _openOverviewFilterSheet,
          ),

          if (state.canUseSales) ...[
            SalesUi.gap(18),
            _DailySalesReportCard(
              report: _dailyReport,
              loading: _dailyReportLoading,
              error: _dailyReportError,
              selectedType: _dailyDocType,
              selectedSort: _dailySort,
              onTypeChanged: _setDailyDocType,
              onSortChanged: (sort) => setState(() => _dailySort = sort),
              onExport: _exportDailyReport,
            ),
          ],

          if (canViewRanking) ...[
            SalesUi.gap(18),
            SalesInfoCard(
              padding: const EdgeInsets.all(14),
              accent: _salesGreen,
              child: Column(
                children: [
                  CollectionSectionHeader(
                    title: 'Ranking Collection',
                    subtitle: 'Berdasarkan nilai Sales Order dari Sales Team',
                    icon: Icons.emoji_events_rounded,
                    trailing: IconButton.filledTonal(
                      tooltip: 'Export CSV',
                      onPressed: _rankingLoading
                          ? null
                          : _exportCollectionRanking,
                      icon: const Icon(Icons.file_download_outlined),
                    ),
                  ),
                  SalesUi.gap(10),
                  if (_rankingLoading)
                    const LinearProgressIndicator()
                  else if (_rankingError != null)
                    ErpErrorBox(message: _rankingError!)
                  else if (_ranking.isEmpty)
                    const ErpEmptyState(
                      title: 'Belum ada Sales Order pada periode ini',
                      message:
                          'Ranking dibaca dari Sales Team pada Sales Order sesuai periode.',
                    )
                  else
                    ..._ranking
                        .take(5)
                        .map((row) => _CollectionRankingRow(row: row)),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SalesOverviewFilterCard extends StatelessWidget {
  const _SalesOverviewFilterCard({
    required this.from,
    required this.to,
    required this.selectedCompany,
    required this.selectedSalesPerson,
    required this.lockSalesPerson,
    required this.onOpenFilter,
  });

  final DateTime from;
  final DateTime to;
  final String selectedCompany;
  final String selectedSalesPerson;
  final bool lockSalesPerson;
  final VoidCallback onOpenFilter;

  @override
  Widget build(BuildContext context) {
    return SalesInfoCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      accent: _salesTeal,
      child: Row(
        children: [
          const Icon(
            Icons.calendar_month_rounded,
            color: AppColors.slate,
            size: 18,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${_dateLabel(from)} - ${_dateLabel(to)}  |  ${selectedCompany.isEmpty ? 'Semua perusahaan' : selectedCompany}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.navy,
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  lockSalesPerson
                      ? 'Sales login'
                      : selectedSalesPerson == 'all'
                      ? 'Semua sales person'
                      : selectedSalesPerson,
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
          const SizedBox(width: 8),
          FilledButton.icon(
            onPressed: onOpenFilter,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.softGreen,
              foregroundColor: AppColors.primary,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            icon: const Icon(Icons.filter_alt_outlined, size: 15),
            label: const Text(
              'Filter',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900),
            ),
          ),
        ],
      ),
    );
  }
}

class _SalesOverviewFilterValue {
  final DateTime from;
  final DateTime to;
  final String company;
  final String salesPerson;
  final String itemGroup;
  final String brand;
  final String customer;
  final String customerName;
  final String territory;
  final bool showReturnEntries;

  const _SalesOverviewFilterValue({
    required this.from,
    required this.to,
    required this.company,
    required this.salesPerson,
    required this.itemGroup,
    required this.brand,
    required this.customer,
    required this.customerName,
    required this.territory,
    required this.showReturnEntries,
  });
}

class _SalesOverviewFilterSheet extends StatefulWidget {
  const _SalesOverviewFilterSheet({
    required this.initialFrom,
    required this.initialTo,
    required this.initialCompany,
    required this.initialSalesPerson,
    required this.initialItemGroup,
    required this.initialBrand,
    required this.initialCustomer,
    required this.initialCustomerName,
    required this.initialTerritory,
    required this.initialShowReturnEntries,
    required this.companies,
    required this.salesPersons,
    required this.itemGroups,
    required this.brands,
    required this.territories,
    required this.lockSalesPerson,
    required this.loading,
  });

  final DateTime initialFrom;
  final DateTime initialTo;
  final String initialCompany;
  final String initialSalesPerson;
  final String initialItemGroup;
  final String initialBrand;
  final String initialCustomer;
  final String initialCustomerName;
  final String initialTerritory;
  final bool initialShowReturnEntries;
  final List<String> companies;
  final List<String> salesPersons;
  final List<String> itemGroups;
  final List<String> brands;
  final List<String> territories;
  final bool lockSalesPerson;
  final bool loading;

  @override
  State<_SalesOverviewFilterSheet> createState() =>
      _SalesOverviewFilterSheetState();
}

class _SalesOverviewFilterSheetState extends State<_SalesOverviewFilterSheet> {
  late DateTime _from;
  late DateTime _to;
  late String _company;
  late String _salesPerson;
  late String _itemGroup;
  late String _brand;
  late String _customer;
  late String _customerName;
  late String _territory;
  late bool _showReturnEntries;
  List<ErpItemOption> _customerOptions = const [];

  @override
  void initState() {
    super.initState();
    _from = DateTime(
      widget.initialFrom.year,
      widget.initialFrom.month,
      widget.initialFrom.day,
    );
    _to = DateTime(
      widget.initialTo.year,
      widget.initialTo.month,
      widget.initialTo.day,
    );
    _company = widget.initialCompany;
    _salesPerson = widget.initialSalesPerson;
    _itemGroup = widget.initialItemGroup;
    _brand = widget.initialBrand;
    _customer = widget.initialCustomer;
    _customerName = widget.initialCustomerName;
    _territory = widget.initialTerritory;
    _showReturnEntries = widget.initialShowReturnEntries;
  }

  void _reset() {
    final now = DateTime.now();
    setState(() {
      _from = DateTime(now.year, now.month, 1);
      _to = DateTime(now.year, now.month + 1, 0);
      _company = '';
      _salesPerson = widget.lockSalesPerson ? widget.initialSalesPerson : 'all';
      _itemGroup = '';
      _brand = '';
      _customer = '';
      _customerName = '';
      _territory = '';
      _showReturnEntries = false;
    });
  }

  Future<void> _pickDate({required bool isFrom}) async {
    final current = isFrom ? _from : _to;
    final picked = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(2020),
      lastDate: DateTime(DateTime.now().year + 2, 12, 31),
    );
    if (picked == null) return;
    final next = DateTime(picked.year, picked.month, picked.day);
    setState(() {
      if (isFrom) {
        _from = next;
        if (_from.isAfter(_to)) _to = _from;
      } else {
        _to = next;
        if (_to.isBefore(_from)) _from = _to;
      }
    });
  }

  Future<List<ErpItemOption>> _searchNames(String doctype, String query) async {
    final state = context.read<SalesOverviewState>();
    final names = await state.searchSellingFilterNames(
      doctype: doctype,
      query: query,
    );
    return [for (final name in names) ErpItemOption(id: name, label: name)];
  }

  Future<List<ErpItemOption>> _searchCustomers(String query) async {
    final state = context.read<SalesOverviewState>();
    final rows = await state.searchSalesCustomers(query);
    final options = [
      for (final row in rows)
        ErpItemOption(
          id: row.id,
          label: row.name.trim().isEmpty ? row.id : row.name,
          subtitle: row.id,
        ),
    ];
    if (mounted) setState(() => _customerOptions = options);
    return options;
  }

  void _apply() {
    Navigator.pop(
      context,
      _SalesOverviewFilterValue(
        from: _from,
        to: _to,
        company: _company,
        salesPerson: _salesPerson,
        itemGroup: _itemGroup,
        brand: _brand,
        customer: _customer,
        customerName: _customerName,
        territory: _territory,
        showReturnEntries: _showReturnEntries,
      ),
    );
  }

  Widget _dateField({
    required String label,
    required DateTime value,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: widget.loading ? null : onTap,
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: const Icon(Icons.calendar_today_rounded),
          suffixIcon: const Icon(Icons.expand_more_rounded),
        ),
        child: Text(
          _dateLabel(value),
          style: const TextStyle(
            color: AppColors.navy,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final selectedCompany =
        _company.isEmpty || widget.companies.contains(_company) ? _company : '';
    final selectedSalesPerson =
        _salesPerson == 'all' || widget.salesPersons.contains(_salesPerson)
        ? _salesPerson
        : _salesPerson;
    final selectedItemGroup =
        _itemGroup.isEmpty || widget.itemGroups.contains(_itemGroup)
        ? _itemGroup
        : _itemGroup;
    final selectedBrand = _brand.isEmpty || widget.brands.contains(_brand)
        ? _brand
        : _brand;
    final selectedTerritory =
        _territory.isEmpty || widget.territories.contains(_territory)
        ? _territory
        : _territory;

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          14,
          0,
          14,
          MediaQuery.viewInsetsOf(context).bottom + 14,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Filter Report',
                style: TextStyle(
                  color: AppColors.navy,
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 18),
              _dateField(
                label: 'Dari Tanggal',
                value: _from,
                onTap: () => _pickDate(isFrom: true),
              ),
              const SizedBox(height: 12),
              _dateField(
                label: 'Sampai Tanggal',
                value: _to,
                onTap: () => _pickDate(isFrom: false),
              ),
              const SizedBox(height: 12),
              ErpSearchableFilterField(
                label: 'Perusahaan',
                selectedId: selectedCompany,
                decoration: const InputDecoration(
                  labelText: 'Perusahaan',
                  prefixIcon: Icon(Icons.business_rounded),
                ),
                allLabel: 'Semua perusahaan',
                options: [
                  for (final company in widget.companies)
                    ErpItemOption(id: company, label: company),
                ],
                onSelected: widget.loading
                    ? (_) {}
                    : (value) => setState(() => _company = value ?? ''),
              ),
              if (!widget.lockSalesPerson) ...[
                const SizedBox(height: 12),
                ErpSearchableFilterField(
                  label: 'Sales Person',
                  selectedId: selectedSalesPerson == 'all'
                      ? null
                      : selectedSalesPerson,
                  decoration: const InputDecoration(
                    labelText: 'Sales Person',
                    prefixIcon: Icon(Icons.person_search_rounded),
                  ),
                  allLabel: 'Semua',
                  options: [
                    for (final salesPerson in widget.salesPersons)
                      ErpItemOption(id: salesPerson, label: salesPerson),
                  ],
                  onSearch: (query) => _searchNames('Sales Person', query),
                  onSelected: widget.loading
                      ? (_) {}
                      : (value) =>
                            setState(() => _salesPerson = value ?? 'all'),
                ),
              ],
              const SizedBox(height: 12),
              ErpSearchableFilterField(
                label: 'Item Group',
                selectedId: selectedItemGroup.isEmpty
                    ? null
                    : selectedItemGroup,
                decoration: const InputDecoration(
                  labelText: 'Item Group',
                  prefixIcon: Icon(Icons.category_outlined),
                ),
                allLabel: 'Semua',
                options: [
                  for (final itemGroup in widget.itemGroups)
                    ErpItemOption(id: itemGroup, label: itemGroup),
                ],
                onSearch: (query) => _searchNames('Item Group', query),
                onSelected: widget.loading
                    ? (_) {}
                    : (value) => setState(() => _itemGroup = value ?? ''),
              ),
              const SizedBox(height: 12),
              ErpSearchableFilterField(
                label: 'Brand',
                selectedId: selectedBrand.isEmpty ? null : selectedBrand,
                decoration: const InputDecoration(
                  labelText: 'Brand',
                  prefixIcon: Icon(Icons.sell_outlined),
                ),
                allLabel: 'Semua',
                options: [
                  for (final brand in widget.brands)
                    ErpItemOption(id: brand, label: brand),
                ],
                onSearch: (query) => _searchNames('Brand', query),
                onSelected: widget.loading
                    ? (_) {}
                    : (value) => setState(() => _brand = value ?? ''),
              ),
              const SizedBox(height: 12),
              ErpSearchableFilterField(
                label: 'Customer',
                selectedId: _customer.isEmpty ? null : _customer,
                decoration: InputDecoration(
                  labelText: 'Customer',
                  prefixIcon: const Icon(Icons.storefront_outlined),
                  hintText: _customerName.isEmpty ? null : _customerName,
                ),
                allLabel: 'Semua',
                options: [
                  if (_customer.isNotEmpty)
                    ErpItemOption(
                      id: _customer,
                      label: _customerName.isEmpty ? _customer : _customerName,
                      subtitle: _customer,
                    ),
                  ..._customerOptions.where((option) => option.id != _customer),
                ],
                onSearch: _searchCustomers,
                onSelected: widget.loading
                    ? (_) {}
                    : (value) {
                        final selected = value ?? '';
                        var label = selected;
                        for (final option in _customerOptions) {
                          if (option.id == selected) {
                            label = option.label;
                            break;
                          }
                        }
                        setState(() {
                          _customer = selected;
                          _customerName = label;
                        });
                      },
              ),
              const SizedBox(height: 12),
              ErpSearchableFilterField(
                label: 'Territory',
                selectedId: selectedTerritory.isEmpty
                    ? null
                    : selectedTerritory,
                decoration: const InputDecoration(
                  labelText: 'Territory',
                  prefixIcon: Icon(Icons.map_outlined),
                ),
                allLabel: 'Semua',
                options: [
                  for (final territory in widget.territories)
                    ErpItemOption(id: territory, label: territory),
                ],
                onSearch: (query) => _searchNames('Territory', query),
                onSelected: widget.loading
                    ? (_) {}
                    : (value) => setState(() => _territory = value ?? ''),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  'Show Return Entries',
                  style: TextStyle(
                    color: AppColors.navy,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                value: _showReturnEntries,
                onChanged: widget.loading
                    ? null
                    : (value) => setState(() => _showReturnEntries = value),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: widget.loading ? null : _reset,
                      child: const Text('Atur ulang'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: widget.loading ? null : _apply,
                      child: const Text('Terapkan Filter'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _dateLabel(DateTime date) {
  return '${date.day.toString().padLeft(2, '0')} ${_monthName(date.month)} ${date.year}';
}

String _monthName(int month) {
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
  if (month < 1 || month > 12) return '-';
  return names[month - 1];
}

class _DailySalesReportCard extends StatelessWidget {
  const _DailySalesReportCard({
    required this.report,
    required this.loading,
    required this.error,
    required this.selectedType,
    required this.selectedSort,
    required this.onTypeChanged,
    required this.onSortChanged,
    required this.onExport,
  });

  final DailySalesReport report;
  final bool loading;
  final String? error;
  final _DailySalesDocType selectedType;
  final _DailySalesSort selectedSort;
  final ValueChanged<_DailySalesDocType> onTypeChanged;
  final ValueChanged<_DailySalesSort> onSortChanged;
  final VoidCallback onExport;

  String get _docLabel => switch (selectedType) {
    _DailySalesDocType.deliveryNote => 'DN',
    _DailySalesDocType.salesInvoice => 'SI',
    _ => 'SO',
  };

  @override
  Widget build(BuildContext context) {
    return SalesInfoCard(
      padding: const EdgeInsets.all(14),
      accent: _salesBlue,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: _salesBlue.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(Icons.summarize_rounded, color: _salesBlue),
              ),

              const SizedBox(width: 10),

              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Report Pendapatan',
                      style: TextStyle(
                        color: AppColors.navy,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Ringkasan item dan omzet sesuai filter',
                      style: TextStyle(
                        color: AppColors.slate,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),

              IconButton.filledTonal(
                tooltip: 'Export CSV',
                onPressed: loading ? null : onExport,
                icon: const Icon(Icons.file_download_outlined),
              ),
            ],
          ),

          const SizedBox(height: 12),

          Row(
            children: [
              Expanded(
                child: _DailyDocChip(
                  label: 'SO',
                  selected: selectedType == _DailySalesDocType.salesOrder,
                  onTap: () => onTypeChanged(_DailySalesDocType.salesOrder),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _DailyDocChip(
                  label: 'DN',
                  selected: selectedType == _DailySalesDocType.deliveryNote,
                  onTap: () => onTypeChanged(_DailySalesDocType.deliveryNote),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _DailyDocChip(
                  label: 'SI',
                  selected: selectedType == _DailySalesDocType.salesInvoice,
                  onTap: () => onTypeChanged(_DailySalesDocType.salesInvoice),
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          _DailySortSelector(selected: selectedSort, onChanged: onSortChanged),

          const SizedBox(height: 12),

          if (loading)
            const LinearProgressIndicator()
          else if (error != null)
            ErpErrorBox(message: error!)
          else if (report.isEmpty)
            ErpEmptyState(
              title: 'Belum ada data $_docLabel pada periode ini',
              message:
                  'Coba ubah rentang tanggal, sales person, atau filter lain.',
            )
          else ...[
            _DailyItemSummaryTable(report: report, sort: selectedSort),
            const SizedBox(height: 12),
            ...report.customers.map(
              (customer) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _DailyCustomerSalesCard(customer: customer),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _DailyDocChip extends StatelessWidget {
  const _DailyDocChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? _salesBlue : _salesBlue.withValues(alpha: 0.10),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          height: 36,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _salesBlue.withValues(alpha: 0.24)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (selected) ...[
                const Icon(
                  Icons.check_rounded,
                  color: AppColors.white,
                  size: 14,
                ),
                const SizedBox(width: 5),
              ],
              Text(
                label,
                style: TextStyle(
                  color: selected ? AppColors.white : _salesBlue,
                  fontWeight: FontWeight.w900,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DailySortSelector extends StatelessWidget {
  const _DailySortSelector({required this.selected, required this.onChanged});

  final _DailySalesSort selected;
  final ValueChanged<_DailySalesSort> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _salesBlue.withValues(alpha: 0.14)),
      ),
      child: Row(
        children: [
          _DailySortChip(
            label: 'Item Group',
            selected: selected == _DailySalesSort.itemGroup,
            onTap: () => onChanged(_DailySalesSort.itemGroup),
          ),
          _DailySortChip(
            label: 'Qty',
            selected: selected == _DailySalesSort.qty,
            onTap: () => onChanged(_DailySalesSort.qty),
          ),
          _DailySortChip(
            label: 'Omzet',
            selected: selected == _DailySalesSort.amount,
            onTap: () => onChanged(_DailySalesSort.amount),
          ),
        ],
      ),
    );
  }
}

class _DailySortChip extends StatelessWidget {
  const _DailySortChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Material(
        color: selected ? _salesBlue : Colors.transparent,
        borderRadius: BorderRadius.circular(13),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(13),
          child: Container(
            height: 34,
            alignment: Alignment.center,
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: selected ? AppColors.white : AppColors.slate,
                fontSize: 11,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DailyItemSummaryTable extends StatelessWidget {
  const _DailyItemSummaryTable({required this.report, required this.sort});

  final DailySalesReport report;
  final _DailySalesSort sort;

  List<DailySalesItemSummary> get _items {
    final items = [...report.items];
    items.sort((a, b) {
      switch (sort) {
        case _DailySalesSort.itemGroup:
          final groupComparison = a.itemGroup.compareTo(b.itemGroup);
          if (groupComparison != 0) return groupComparison;
          return a.itemLabel.compareTo(b.itemLabel);
        case _DailySalesSort.qty:
          final qtyComparison = b.qty.compareTo(a.qty);
          if (qtyComparison != 0) return qtyComparison;
          return a.itemLabel.compareTo(b.itemLabel);
        case _DailySalesSort.amount:
          final amountComparison = b.amount.compareTo(a.amount);
          if (amountComparison != 0) return amountComparison;
          return a.itemLabel.compareTo(b.itemLabel);
      }
    });
    return items;
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return Container(
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _salesBlue.withValues(alpha: 0.14)),
      ),
      child: Column(
        children: [
          const _DailySummaryRow(
            item: 'Item',
            qty: 'Qty',
            amount: 'Omzet',
            header: true,
          ),
          ...items.map(
            (item) => _DailySummaryRow(
              item: item.itemLabel,
              qty: _formatQtyWithUom(item.qty, item.uom),
              amount: 'Rp ${formatErpCurrency(item.amount)}',
            ),
          ),
          _DailySummaryRow(
            item: 'TOTAL SALES',
            qty: _formatQty(report.totalQty),
            amount: 'Rp ${formatErpCurrency(report.totalAmount)}',
            total: true,
          ),
        ],
      ),
    );
  }
}

class _DailySummaryRow extends StatelessWidget {
  const _DailySummaryRow({
    required this.item,
    required this.qty,
    required this.amount,
    this.header = false,
    this.total = false,
  });

  final String item;
  final String qty;
  final String amount;
  final bool header;
  final bool total;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      color: header ? AppColors.slate : AppColors.navy,
      fontSize: 12,
      fontWeight: header || total ? FontWeight.w900 : FontWeight.w700,
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: total ? _salesBlue.withValues(alpha: 0.10) : Colors.transparent,
        border: const Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Row(
        children: [
          Expanded(flex: 2, child: Text(item, style: style)),
          Expanded(
            flex: 2,
            child: Text(qty, textAlign: TextAlign.right, style: style),
          ),
          Expanded(
            flex: 2,
            child: Text(amount, textAlign: TextAlign.right, style: style),
          ),
        ],
      ),
    );
  }
}

class _DailyCustomerSalesCard extends StatelessWidget {
  const _DailyCustomerSalesCard({required this.customer});

  final DailySalesCustomerSummary customer;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _salesBlue.withValues(alpha: 0.12)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            customer.customer,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.navy,
              fontWeight: FontWeight.w900,
            ),
          ),
          const Divider(height: 18),
          ...customer.items.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 5),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      item.itemLabel,
                      style: const TextStyle(
                        color: AppColors.navy,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    _formatQtyWithUom(item.qty, item.uom),
                    style: const TextStyle(
                      color: AppColors.navy,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Total : Rp ${formatErpCurrency(customer.totalAmount)}',
            textAlign: TextAlign.right,
            style: const TextStyle(
              color: _salesBlue,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}

String _formatQty(double value) {
  final fixed = value.truncateToDouble() == value
      ? value.toStringAsFixed(0)
      : value.toStringAsFixed(2);
  return fixed.replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => '.');
}

String _formatQtyWithUom(double qty, String uom) {
  final qtyText = _formatQty(qty);
  final resolvedUom = uom.trim();
  if (resolvedUom.isEmpty) return qtyText;
  return '$qtyText $resolvedUom';
}

class _CollectionRankingRow extends StatelessWidget {
  const _CollectionRankingRow({required this.row});

  final CollectionRanking row;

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
            child: Text(
              row.salesPerson,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.navy,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          Text(
            'Rp ${formatErpCurrency(row.amount)}',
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
