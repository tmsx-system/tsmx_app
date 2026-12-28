import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../state/warehouse/warehouse_stock_state.dart';
import '../../theme/app_colors.dart';
import '../../widgets/erp/erp_item_autocomplete_field.dart';
import '../../models/inventory_item.dart';
import '../../models/stock_area_option.dart';
import '../warehouse/transaction/stock/item_stock_detail_screen.dart';

enum _StockStatusFilter { all, urgent, lowStock, inStock }

enum _StockSortOption { urgentFirst, quantityLow, quantityHigh, name }

class StockTab extends StatefulWidget {
  const StockTab({super.key});

  @override
  State<StockTab> createState() => _StockTabState();
}

class _StockTabState extends State<StockTab>
    with AutomaticKeepAliveClientMixin {
  String? _selectedCompany;
  String? _selectedWarehouse;
  final TextEditingController _stockSearchController = TextEditingController();
  _StockStatusFilter _stockStatusFilter = _StockStatusFilter.all;
  _StockSortOption _stockSortOption = _StockSortOption.urgentFirst;
  String? _selectedItemGroup;
  bool _selectionInitialized = false;
  Timer? _searchDebounce;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _bootstrap());
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _stockSearchController.dispose();
    super.dispose();
  }

  Future<void> _bootstrap() async {
    final appState = context.read<WarehouseStockState>();
    if (appState.warehouses.isEmpty) {
      await appState.refreshWarehouses();
    }
    if (appState.itemGroups.isEmpty) {
      await appState.refreshItemGroups();
    }
    if (!mounted) return;

    _hydrateSelection(appState);
    if (appState.inventory.isNotEmpty) return;
    await _refreshInventoryQuery();
  }

  void _hydrateSelection(WarehouseStockState appState) {
    final companies = appState.stockCompanies;
    if (companies.isEmpty) return;

    final savedCompany = appState.inventoryCompanyFilter;
    final company =
        (savedCompany != null &&
            companies.any((entry) => entry.key == savedCompany))
        ? savedCompany
        : appState.preferredCompany(companies.map((entry) => entry.key)) ??
              companies.first.key;

    setState(() {
      _selectedCompany = company;
      _selectedWarehouse = appState.inventoryWarehouseFilter;
      _selectedItemGroup = appState.inventoryItemGroupFilter;
      _stockStatusFilter = _statusFromQuery(appState.inventoryStatusFilter);
      _stockSortOption = _sortFromQuery(appState.inventorySort);
      _selectionInitialized = true;
    });
    if (appState.inventorySearch.isNotEmpty &&
        _stockSearchController.text != appState.inventorySearch) {
      _stockSearchController.text = appState.inventorySearch;
    }
  }

  void _applyDefaultSelection(WarehouseStockState appState) {
    _hydrateSelection(appState);
  }

  Future<void> _onPullRefresh() async {
    final appState = context.read<WarehouseStockState>();
    await appState.refreshWarehouses();
    await appState.refreshItemGroups();
    if (!mounted) return;
    _hydrateSelection(appState);
    await _refreshInventoryQuery(forceRefresh: true);
  }

  Future<void> _refreshInventoryQuery({bool forceRefresh = false}) {
    return context.read<WarehouseStockState>().setInventoryQuery(
      company: _selectedCompany,
      warehouse: _selectedWarehouse,
      itemGroup: _selectedItemGroup,
      search: _stockSearchController.text,
      status: _statusQuery(_stockStatusFilter),
      sort: _sortQuery(_stockSortOption),
      forceRefresh: forceRefresh,
    );
  }

  void _scheduleInventorySearch(String value) {
    setState(() {});
    _searchDebounce?.cancel();
    final query = value.trim();
    if (query.isEmpty) {
      unawaited(_refreshInventoryQuery());
      return;
    }
    _searchDebounce = Timer(const Duration(milliseconds: 900), () {
      if (!mounted) return;
      unawaited(_refreshInventoryQuery());
    });
  }

  void _submitInventorySearch(String value) {
    _searchDebounce?.cancel();
    setState(() {});
    unawaited(_refreshInventoryQuery());
  }

  String _statusQuery(_StockStatusFilter filter) {
    return switch (filter) {
      _StockStatusFilter.all => 'all',
      _StockStatusFilter.urgent => 'urgent',
      _StockStatusFilter.lowStock => 'low_stock',
      _StockStatusFilter.inStock => 'in_stock',
    };
  }

  String _sortQuery(_StockSortOption option) {
    return switch (option) {
      _StockSortOption.urgentFirst => 'urgent_first',
      _StockSortOption.quantityLow => 'quantity_low',
      _StockSortOption.quantityHigh => 'quantity_high',
      _StockSortOption.name => 'name',
    };
  }

  _StockStatusFilter _statusFromQuery(String value) {
    return switch (value) {
      'urgent' => _StockStatusFilter.urgent,
      'low_stock' => _StockStatusFilter.lowStock,
      'in_stock' => _StockStatusFilter.inStock,
      _ => _StockStatusFilter.all,
    };
  }

  _StockSortOption _sortFromQuery(String value) {
    return switch (value) {
      'quantity_low' => _StockSortOption.quantityLow,
      'quantity_high' => _StockSortOption.quantityHigh,
      'name' => _StockSortOption.name,
      _ => _StockSortOption.urgentFirst,
    };
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final appState = Provider.of<WarehouseStockState>(context);
    final companies = appState.stockCompanies;

    if (!_selectionInitialized && companies.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _applyDefaultSelection(appState);
        unawaited(_refreshInventoryQuery());
      });
    }

    final selectedCompany = _selectedCompany;
    final areas = selectedCompany != null
        ? appState.stockWarehousesForCompany(selectedCompany)
        : <StockAreaOption>[];

    if (selectedCompany != null &&
        areas.isNotEmpty &&
        _selectedWarehouse != null &&
        !areas.any((a) => a.areaId == _selectedWarehouse)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        setState(() => _selectedWarehouse = null);
        unawaited(_refreshInventoryQuery());
      });
    }

    final inventory = appState.inventory;

    const double extraBottomSpace = 140;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        bottom: true,
        child: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: _onPullRefresh,
          child: NotificationListener<ScrollNotification>(
            onNotification: (notification) {
              if (notification.metrics.extentAfter > 320) return false;
              context.read<WarehouseStockState>().loadMoreInventory();
              return false;
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 16, 16, extraBottomSpace),
              children: [
                _buildStockFilterBar(
                  companies,
                  currentItems: inventory,
                  itemGroupOptions: appState.itemGroups,
                ),

                if (areas.isEmpty && !appState.isInventoryLoading) ...[
                  const SizedBox(height: 8),
                  const Text(
                    'No warehouses loaded from ERP. Pull down to refresh.',
                    style: TextStyle(fontSize: 12, color: AppColors.slate),
                  ),
                ],

                const SizedBox(height: 14),

                if (appState.isInventoryLoading) ...[
                  const LinearProgressIndicator(),
                  const SizedBox(height: 12),
                ],
                if (appState.inventoryError != null) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.red.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: Colors.red.withValues(alpha: 0.15),
                      ),
                    ),
                    child: Text(
                      'Unable to load stock data: ${appState.inventoryError}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.red,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],

                const SizedBox(height: 8),
                _buildSectionHeader(
                  'Stock Inventory',
                  _inventoryCountLabel(
                    inventory.length,
                    appState.hasMoreInventory,
                  ),
                ),
                const SizedBox(height: 8),
                _buildInventoryControls(
                  resultCount: inventory.length,
                  hasMore: appState.hasMoreInventory,
                ),
                const SizedBox(height: 10),

                if (inventory.isEmpty && !appState.isInventoryLoading)
                  _StockEmptyState(hasActiveFilters: _hasActiveStockFilters)
                else
                  ...inventory.map(
                    (item) => _buildInventoryCard(
                      item,
                      companyLabel: _companyTitle(companies, selectedCompany),
                      areaLabel: _selectedAreaTitle(),
                    ),
                  ),
                if (appState.hasMoreInventory ||
                    appState.isMoreInventoryLoading) ...[
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: appState.isMoreInventoryLoading
                        ? null
                        : () => context
                              .read<WarehouseStockState>()
                              .loadMoreInventory(),
                    icon: appState.isMoreInventoryLoading
                        ? const SizedBox.square(
                            dimension: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.expand_more_rounded),
                    label: Text(
                      appState.isMoreInventoryLoading
                          ? 'Loading stock...'
                          : 'Load more stock',
                    ),
                  ),
                ],

                const SizedBox(height: 22),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title, String detail) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontFamily: 'HankenGrotesk',
            fontSize: 16,
            fontWeight: FontWeight.w900,
            color: AppColors.navy,
          ),
        ),
        Text(
          detail,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: AppColors.slate,
          ),
        ),
      ],
    );
  }

  bool get _hasActiveStockFilters {
    return _stockSearchController.text.trim().isNotEmpty ||
        _stockStatusFilter != _StockStatusFilter.all ||
        _stockSortOption != _StockSortOption.urgentFirst ||
        _selectedItemGroup != null;
  }

  String _inventoryCountLabel(int loadedCount, bool hasMore) {
    if (hasMore) return '$loadedCount+ items';
    return '$loadedCount items';
  }

  Widget _buildInventoryControls({
    required int resultCount,
    required bool hasMore,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.06)),
      ),
      child: Column(
        children: [
          TextField(
            controller: _stockSearchController,
            onChanged: _scheduleInventorySearch,
            onSubmitted: _submitInventorySearch,
            textInputAction: TextInputAction.search,
            style: const TextStyle(
              fontFamily: 'HankenGrotesk',
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.navy,
            ),
            decoration: InputDecoration(
              isDense: true,
              hintText: 'Search SKU or item name',
              hintStyle: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.slate,
              ),
              prefixIcon: const Icon(
                Icons.search_rounded,
                size: 19,
                color: AppColors.slate,
              ),
              suffixIcon: _stockSearchController.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear search',
                      icon: const Icon(Icons.close_rounded, size: 18),
                      color: AppColors.slate,
                      onPressed: () {
                        _stockSearchController.clear();
                        _scheduleInventorySearch('');
                      },
                    ),
              filled: true,
              fillColor: AppColors.background,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 12,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 34,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: _StockStatusFilter.values.map((filter) {
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: _buildStatusFilterChip(filter),
                      );
                    }).toList(),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _buildSortMenu(),
            ],
          ),
          if (_hasActiveStockFilters) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    hasMore
                        ? '$resultCount result${resultCount == 1 ? '' : 's'} loaded'
                        : '$resultCount result${resultCount == 1 ? '' : 's'}',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.slate,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () {
                    _stockSearchController.clear();
                    setState(() {
                      _stockStatusFilter = _StockStatusFilter.all;
                      _stockSortOption = _StockSortOption.urgentFirst;
                      _selectedItemGroup = null;
                    });
                    unawaited(_refreshInventoryQuery());
                  },
                  style: TextButton.styleFrom(
                    minimumSize: const Size(0, 30),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Text(
                    'Atur ulang',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStatusFilterChip(_StockStatusFilter filter) {
    final isSelected = _stockStatusFilter == filter;
    final color = _statusFilterColor(filter);

    return ChoiceChip(
      label: Text(_statusFilterLabel(filter)),
      selected: isSelected,
      onSelected: (_) {
        setState(() => _stockStatusFilter = filter);
        unawaited(_refreshInventoryQuery());
      },
      showCheckmark: false,
      visualDensity: VisualDensity.compact,
      labelStyle: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w900,
        color: isSelected ? AppColors.white : color,
      ),
      selectedColor: color,
      backgroundColor: color.withValues(alpha: 0.09),
      side: BorderSide(
        color: isSelected ? color : color.withValues(alpha: 0.16),
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    );
  }

  Widget _buildSortMenu() {
    return Container(
      height: 34,
      padding: const EdgeInsets.only(left: 10, right: 4),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.06)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<_StockSortOption>(
          value: _stockSortOption,
          isDense: true,
          dropdownColor: AppColors.white,
          icon: const Icon(
            Icons.keyboard_arrow_down_rounded,
            color: AppColors.primary,
            size: 18,
          ),
          style: const TextStyle(
            fontFamily: 'HankenGrotesk',
            fontSize: 11,
            fontWeight: FontWeight.w900,
            color: AppColors.navy,
          ),
          items: _StockSortOption.values.map((option) {
            return DropdownMenuItem<_StockSortOption>(
              value: option,
              child: Text(_sortLabel(option)),
            );
          }).toList(),
          onChanged: (option) {
            if (option == null) return;
            setState(() => _stockSortOption = option);
            unawaited(_refreshInventoryQuery());
          },
        ),
      ),
    );
  }

  String _sortLabel(_StockSortOption option) {
    return switch (option) {
      _StockSortOption.urgentFirst => 'Mendesak dulu',
      _StockSortOption.quantityLow => 'Qty rendah-tinggi',
      _StockSortOption.quantityHigh => 'Qty tinggi-rendah',
      _StockSortOption.name => 'Nama A-Z',
    };
  }

  String _statusFilterLabel(_StockStatusFilter filter) {
    return switch (filter) {
      _StockStatusFilter.all => 'Semua',
      _StockStatusFilter.urgent => 'Mendesak',
      _StockStatusFilter.lowStock => 'Rendah',
      _StockStatusFilter.inStock => 'Aman',
    };
  }

  Color _statusFilterColor(_StockStatusFilter filter) {
    return switch (filter) {
      _StockStatusFilter.all => AppColors.primary,
      _StockStatusFilter.urgent => Colors.red,
      _StockStatusFilter.lowStock => Colors.orange,
      _StockStatusFilter.inStock => Colors.green,
    };
  }

  Widget _buildStockFilterBar(
    List<MapEntry<String, String>> companies, {
    required List<InventoryItem> currentItems,
    required List<String> itemGroupOptions,
  }) {
    final companyLabel =
        _companyTitle(companies, _selectedCompany) ?? 'Semua perusahaan';
    final warehouseLabel = _selectedWarehouse == null
        ? 'Semua area'
        : _selectedWarehouse!;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.08)),
        boxShadow: [
          BoxShadow(
            color: AppColors.primaryDark.withValues(alpha: 0.05),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.softGreen,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.inventory_2_rounded,
              color: AppColors.primary,
              size: 20,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$companyLabel | $warehouseLabel',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.navy,
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 2),
                const Text(
                  'Cek stok realtime sesuai akses gudang',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.slate,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            tooltip: 'Refresh',
            onPressed: _onPullRefresh,
            icon: const Icon(Icons.refresh_rounded),
            color: AppColors.primary,
          ),
          FilledButton.icon(
            onPressed: companies.isEmpty
                ? null
                : () => _openStockFilterSheet(
                    companies,
                    currentItems: currentItems,
                    itemGroupOptions: itemGroupOptions,
                  ),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.softGreen,
              foregroundColor: AppColors.primary,
              disabledBackgroundColor: AppColors.background,
              disabledForegroundColor: AppColors.slate,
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

  Future<void> _openStockFilterSheet(
    List<MapEntry<String, String>> companies, {
    required List<InventoryItem> currentItems,
    required List<String> itemGroupOptions,
  }) async {
    final appState = context.read<WarehouseStockState>();
    final result = await showModalBottomSheet<_StockFilterValue>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _StockFilterSheet(
        companies: companies,
        areasForCompany: appState.stockWarehousesForCompany,
        currentItems: currentItems,
        itemGroupOptions: itemGroupOptions,
        selectedCompany: _selectedCompany,
        selectedWarehouse: _selectedWarehouse,
        selectedItemGroup: _selectedItemGroup,
      ),
    );
    if (result == null) return;
    setState(() {
      _selectedCompany = result.company;
      _selectedWarehouse = result.warehouse;
      _selectedItemGroup = result.itemGroup;
    });
    unawaited(_refreshInventoryQuery());
  }

  String? _companyTitle(
    List<MapEntry<String, String>> companies,
    String? company,
  ) {
    if (company == null) return null;
    for (final entry in companies) {
      if (entry.key == company) return entry.value;
    }
    return company;
  }

  void _openItemDetail(
    InventoryItem item, {
    String? companyLabel,
    String? areaLabel,
  }) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ItemStockDetailScreen(
          item: item,
          companyLabel: companyLabel,
          areaLabel: areaLabel,
        ),
      ),
    );
  }

  Widget _buildInventoryCard(
    InventoryItem item, {
    String? companyLabel,
    String? areaLabel,
  }) {
    Color badgeColor = Colors.green;
    String badgeLabel = 'IN STOCK';

    if (item.status == StockStatus.lowStock) {
      badgeColor = Colors.orange;
      badgeLabel = 'LOW STOCK';
    } else if (item.status == StockStatus.urgent) {
      badgeColor = Colors.red;
      badgeLabel = 'URGENT';
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _openItemDetail(
          item,
          companyLabel: companyLabel,
          areaLabel: areaLabel,
        ),
        borderRadius: BorderRadius.circular(16),
        child: Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: AppColors.primary.withValues(alpha: 0.06),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        _smallBadge(item.sku, AppColors.slate),
                        const SizedBox(width: 6),
                        _smallBadge(badgeLabel, badgeColor),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      item.name,
                      style: const TextStyle(
                        fontFamily: 'HankenGrotesk',
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                        color: AppColors.navy,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      item.minStockThreshold > 0
                          ? 'Reorder level: ${item.minStockThreshold} units'
                          : 'Reorder level not set',
                      style: const TextStyle(
                        fontSize: 9,
                        color: AppColors.slate,
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${item.quantity}',
                    style: TextStyle(
                      fontFamily: 'HankenGrotesk',
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: item.status == StockStatus.urgent
                          ? Colors.red
                          : AppColors.navy,
                    ),
                  ),
                  if (item.uom.trim().isNotEmpty)
                    Text(
                      item.uom.trim(),
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: AppColors.slate,
                      ),
                    ),
                  if (item.alternateUoms.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Container(
                      width: 72,
                      height: 1,
                      color: AppColors.primary.withValues(alpha: 0.18),
                    ),
                    const SizedBox(height: 4),
                    for (final conversion in item.alternateUoms)
                      Text(
                        '→ ${formatStockQty(conversion.quantityFromStock(item.quantity))} ${conversion.uom}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primary,
                        ),
                      ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _smallBadge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 7,
          fontWeight: FontWeight.w900,
          color: color,
        ),
      ),
    );
  }

  String _selectedAreaTitle() {
    return _selectedWarehouse ?? 'Semua Warehouse';
  }
}

class _StockFilterValue {
  const _StockFilterValue({
    required this.company,
    required this.warehouse,
    required this.itemGroup,
  });

  final String company;
  final String? warehouse;
  final String? itemGroup;
}

class _StockFilterSheet extends StatefulWidget {
  const _StockFilterSheet({
    required this.companies,
    required this.areasForCompany,
    required this.currentItems,
    required this.itemGroupOptions,
    required this.selectedCompany,
    required this.selectedWarehouse,
    required this.selectedItemGroup,
  });

  final List<MapEntry<String, String>> companies;
  final List<StockAreaOption> Function(String company) areasForCompany;
  final List<InventoryItem> currentItems;
  final List<String> itemGroupOptions;
  final String? selectedCompany;
  final String? selectedWarehouse;
  final String? selectedItemGroup;

  @override
  State<_StockFilterSheet> createState() => _StockFilterSheetState();
}

class _StockFilterSheetState extends State<_StockFilterSheet> {
  late String _company =
      widget.selectedCompany ??
      (widget.companies.isEmpty ? '' : widget.companies.first.key);
  late String? _warehouse = widget.selectedWarehouse;
  late String? _itemGroup = widget.selectedItemGroup;

  @override
  Widget build(BuildContext context) {
    final areas = _company.isEmpty
        ? const <StockAreaOption>[]
        : widget.areasForCompany(_company);
    if (_warehouse != null && !areas.any((area) => area.areaId == _warehouse)) {
      _warehouse = null;
    }
    final itemGroups = _itemGroups();
    if (_itemGroup != null && !itemGroups.contains(_itemGroup)) {
      _itemGroup = null;
    }

    return SafeArea(
      child: Container(
        margin: const EdgeInsets.all(12),
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 16,
          bottom: 16 + MediaQuery.of(context).viewInsets.bottom,
        ),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(22),
          boxShadow: AppColors.cardShadow,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Filter Stock',
                      style: TextStyle(
                        color: AppColors.navy,
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ErpSearchableFilterField(
                label: 'Perusahaan',
                selectedId: _company,
                decoration: _sheetInputDecoration(
                  label: 'Perusahaan',
                  icon: Icons.business_rounded,
                ),
                options: [
                  for (final entry in widget.companies)
                    ErpItemOption(id: entry.key, label: entry.value),
                ],
                onSelected: (value) {
                  if (value == null) return;
                  setState(() {
                    _company = value;
                    _warehouse = null;
                  });
                },
              ),
              const SizedBox(height: 12),
              _buildWarehousePickerField(areas),
              const SizedBox(height: 12),
              _buildItemGroupPickerField(itemGroups),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => setState(() {
                        _company = widget.companies.isEmpty
                            ? ''
                            : widget.companies.first.key;
                        _warehouse = null;
                        _itemGroup = null;
                      }),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text('Atur ulang'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: _company.isEmpty
                          ? null
                          : () => Navigator.of(context).pop(
                              _StockFilterValue(
                                company: _company,
                                warehouse: _warehouse,
                                itemGroup: _itemGroup,
                              ),
                            ),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: AppColors.white,
                        minimumSize: const Size.fromHeight(48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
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

  List<String> _itemGroups() {
    final groups = {
      ...widget.itemGroupOptions
          .map((group) => group.trim())
          .where((group) => group.isNotEmpty),
      ...widget.currentItems
          .map((item) => item.category?.trim() ?? '')
          .where((group) => group.isNotEmpty),
    }.toList();
    groups.sort();
    return groups;
  }

  Widget _buildWarehousePickerField(List<StockAreaOption> areas) {
    final selectedLabel = _warehouseTitle(areas, _warehouse);
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => _openWarehousePicker(areas),
      child: InputDecorator(
        decoration: _sheetInputDecoration(
          label: 'Warehouse',
          icon: Icons.warehouse_rounded,
        ).copyWith(suffixIcon: const Icon(Icons.keyboard_arrow_down_rounded)),
        child: Text(
          selectedLabel,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: AppColors.navy,
            fontSize: 14,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }

  Future<void> _openWarehousePicker(List<StockAreaOption> areas) async {
    final result = await showModalBottomSheet<_WarehousePickerValue>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) =>
          _WarehousePickerSheet(areas: areas, selectedWarehouse: _warehouse),
    );
    if (!mounted || result == null || result.warehouse == _warehouse) return;
    setState(() => _warehouse = result.warehouse);
  }

  Widget _buildItemGroupPickerField(List<String> itemGroups) {
    final selectedLabel = (_itemGroup == null || _itemGroup!.isEmpty)
        ? 'Semua item group'
        : _itemGroup!;
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => _openItemGroupPicker(itemGroups),
      child: InputDecorator(
        decoration: _sheetInputDecoration(
          label: 'Item Group',
          icon: Icons.category_outlined,
        ).copyWith(suffixIcon: const Icon(Icons.keyboard_arrow_down_rounded)),
        child: Text(
          selectedLabel,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: AppColors.navy,
            fontSize: 14,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }

  Future<void> _openItemGroupPicker(List<String> itemGroups) async {
    final result = await showModalBottomSheet<_ItemGroupPickerValue>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _ItemGroupPickerSheet(
        itemGroups: itemGroups,
        selectedItemGroup: _itemGroup,
      ),
    );
    if (!mounted || result == null || result.itemGroup == _itemGroup) return;
    setState(() => _itemGroup = result.itemGroup);
  }

  String _warehouseTitle(List<StockAreaOption> areas, String? warehouse) {
    if (warehouse == null || warehouse.isEmpty) return 'Semua warehouse';
    for (final area in areas) {
      if (area.areaId == warehouse) return area.title;
    }
    return warehouse;
  }

  InputDecoration _sheetInputDecoration({
    required String label,
    required IconData icon,
  }) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon),
      filled: true,
      fillColor: AppColors.background,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(
          color: AppColors.primary.withValues(alpha: 0.35),
        ),
      ),
    );
  }
}

class _ItemGroupPickerValue {
  const _ItemGroupPickerValue(this.itemGroup);

  final String? itemGroup;
}

class _ItemGroupPickerSheet extends StatefulWidget {
  const _ItemGroupPickerSheet({
    required this.itemGroups,
    required this.selectedItemGroup,
  });

  final List<String> itemGroups;
  final String? selectedItemGroup;

  @override
  State<_ItemGroupPickerSheet> createState() => _ItemGroupPickerSheetState();
}

class _ItemGroupPickerSheetState extends State<_ItemGroupPickerSheet> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = _query.trim().toLowerCase();
    final filteredGroups = query.isEmpty
        ? widget.itemGroups
        : widget.itemGroups
              .where((group) => group.toLowerCase().contains(query))
              .toList(growable: false);

    return SafeArea(
      child: Container(
        margin: const EdgeInsets.all(12),
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.78,
        ),
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 16,
          bottom: 16 + MediaQuery.of(context).viewInsets.bottom,
        ),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(22),
          boxShadow: AppColors.cardShadow,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Pilih Item Group',
                    style: TextStyle(
                      color: AppColors.navy,
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _searchController,
              onChanged: (value) => setState(() => _query = value),
              decoration: InputDecoration(
                hintText: 'Cari item group...',
                prefixIcon: const Icon(Icons.search_rounded),
                filled: true,
                fillColor: AppColors.background,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _query = '');
                        },
                        icon: const Icon(Icons.close_rounded),
                      ),
              ),
            ),
            const SizedBox(height: 12),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: filteredGroups.length + 1,
                itemBuilder: (context, index) {
                  if (index == 0) {
                    return _WarehousePickerTile(
                      title: 'Semua item group',
                      selected: widget.selectedItemGroup == null,
                      onTap: () => Navigator.of(
                        context,
                      ).pop(const _ItemGroupPickerValue(null)),
                    );
                  }
                  final group = filteredGroups[index - 1];
                  return _WarehousePickerTile(
                    title: group,
                    selected: widget.selectedItemGroup == group,
                    onTap: () =>
                        Navigator.of(context).pop(_ItemGroupPickerValue(group)),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WarehousePickerValue {
  const _WarehousePickerValue(this.warehouse);

  final String? warehouse;
}

class _WarehousePickerSheet extends StatefulWidget {
  const _WarehousePickerSheet({
    required this.areas,
    required this.selectedWarehouse,
  });

  final List<StockAreaOption> areas;
  final String? selectedWarehouse;

  @override
  State<_WarehousePickerSheet> createState() => _WarehousePickerSheetState();
}

class _WarehousePickerSheetState extends State<_WarehousePickerSheet> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = _query.trim().toLowerCase();
    final filteredAreas = query.isEmpty
        ? widget.areas
        : widget.areas
              .where((area) {
                return area.title.toLowerCase().contains(query) ||
                    area.subtitle.toLowerCase().contains(query) ||
                    area.areaId.toLowerCase().contains(query);
              })
              .toList(growable: false);

    return SafeArea(
      child: Container(
        margin: const EdgeInsets.all(12),
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.78,
        ),
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 16,
          bottom: 16 + MediaQuery.of(context).viewInsets.bottom,
        ),
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(22),
          boxShadow: AppColors.cardShadow,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Pilih Warehouse',
                    style: TextStyle(
                      color: AppColors.navy,
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _searchController,
              onChanged: (value) => setState(() => _query = value),
              decoration: InputDecoration(
                hintText: 'Cari warehouse...',
                prefixIcon: const Icon(Icons.search_rounded),
                filled: true,
                fillColor: AppColors.background,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _query = '');
                        },
                        icon: const Icon(Icons.close_rounded),
                      ),
              ),
            ),
            const SizedBox(height: 12),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: filteredAreas.length + 1,
                itemBuilder: (context, index) {
                  if (index == 0) {
                    return _WarehousePickerTile(
                      title: 'Semua warehouse',
                      selected: widget.selectedWarehouse == null,
                      onTap: () => Navigator.of(
                        context,
                      ).pop(const _WarehousePickerValue(null)),
                    );
                  }
                  final area = filteredAreas[index - 1];
                  return _WarehousePickerTile(
                    title: area.title,
                    subtitle: area.subtitle.isEmpty ? null : area.subtitle,
                    selected: widget.selectedWarehouse == area.areaId,
                    onTap: () => Navigator.of(
                      context,
                    ).pop(_WarehousePickerValue(area.areaId)),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WarehousePickerTile extends StatelessWidget {
  const _WarehousePickerTile({
    required this.title,
    required this.selected,
    required this.onTap,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.softGreen : Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          child: Row(
            children: [
              Icon(
                selected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_off_rounded,
                color: selected ? AppColors.primary : AppColors.slate,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: selected ? AppColors.primary : AppColors.navy,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.slate,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StockEmptyState extends StatelessWidget {
  const _StockEmptyState({required this.hasActiveFilters});

  final bool hasActiveFilters;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
      child: Column(
        children: [
          const Icon(
            Icons.inventory_2_outlined,
            size: 48,
            color: AppColors.slate,
          ),
          const SizedBox(height: 12),
          Text(
            hasActiveFilters
                ? 'No stock items match your filters'
                : 'No stock items in this area',
            style: TextStyle(
              fontWeight: FontWeight.w900,
              color: AppColors.navy,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            hasActiveFilters
                ? 'Try a different keyword or reset the status filter.'
                : 'Try another warehouse area or pull down to refresh.',
            style: TextStyle(color: AppColors.slate, fontSize: 12),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
