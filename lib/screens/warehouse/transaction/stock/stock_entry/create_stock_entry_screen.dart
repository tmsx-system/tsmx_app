import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../../../models/stock_entry.dart';
import '../../../../../models/warehouse_info.dart';
import '../../../../../state/warehouse/warehouse_stock_state.dart';
import '../../../../../theme/app_colors.dart';
import '../../../../../utils/num_parse.dart';
import '../../../../../utils/erp_error_message.dart';
import '../../../../../widgets/erp/erp_item_autocomplete_field.dart';
import '../../../../../widgets/responsive/responsive_layout.dart';
import 'stock_entry_kind.dart';

class CreateStockEntryScreen extends StatefulWidget {
  final StockEntryKind kind;
  final String? company;
  final String? sourceWarehouse;
  final String? targetWarehouse;
  final String? existingName;

  const CreateStockEntryScreen({
    super.key,
    required this.kind,
    this.company,
    this.sourceWarehouse,
    this.targetWarehouse,
    this.existingName,
  });

  @override
  State<CreateStockEntryScreen> createState() => _CreateStockEntryScreenState();
}

class _CreateStockEntryScreenState extends State<CreateStockEntryScreen> {
  final _formKey = GlobalKey<FormState>();
  final _remarksController = TextEditingController();
  final _rows = <_StockEntryItemRow>[];
  List<WarehouseInfo> _warehouses = const [];
  List<ErpItemOption> _itemOptions = const [];
  final _itemMeta = <String, _ItemMeta>{};
  String? _company;
  String? _sourceWarehouse;
  String? _targetWarehouse;
  String? _costCenter;
  String? _series;
  List<String> _seriesOptions = const [];
  DateTime _postingDate = DateTime.now();
  bool _setPostingTime = false;
  bool _loading = true;
  bool _saving = false;
  String? _error;
  String? _editSignature;

  bool get _needsSource => widget.kind.needsSource;
  bool get _needsTarget => widget.kind.needsTarget;
  bool get _itemWarehousesOptional => widget.kind.itemWarehousesOptional;
  /// Material Transfer dkk: gudang di header (Default Warehouse), bukan per item.
  bool get _useHeaderWarehouses => !_itemWarehousesOptional;
  bool get _isEdit => (widget.existingName ?? '').trim().isNotEmpty;

  String? _normalized(String? value) {
    final trimmed = value?.trim() ?? '';
    return trimmed.isEmpty ? null : trimmed;
  }

  @override
  void initState() {
    super.initState();
    _company = _normalized(widget.company);
    _sourceWarehouse = _normalized(widget.sourceWarehouse);
    _targetWarehouse = _normalized(widget.targetWarehouse);
    if (!_isEdit) {
      _rows.add(
        _StockEntryItemRow(
          sourceWarehouse: _sourceWarehouse,
          targetWarehouse: _targetWarehouse,
        ),
      );
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _remarksController.dispose();
    for (final row in _rows) {
      row.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    final state = context.read<WarehouseStockState>();
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final existingFuture = _isEdit
          ? state.fetchStockEntryDetail(widget.existingName!.trim())
          : null;
      var warehouses = await state.fetchFreshWarehouses();
      warehouses = warehouses
          .where((row) => !row.isGroup && row.isDisabled != true)
          .toList();
      if (warehouses.isEmpty) {
        throw Exception(
          'Gudang tidak terbaca dari ERP. Buka ulang form Create.',
        );
      }
      if (_isEdit) {
        await _applyExisting(state, detail: await existingFuture);
      }
      _company = _resolveCompany(state, warehouses);
      bool matchesCompany(WarehouseInfo row) =>
          (_company ?? '').isEmpty || row.company == _company;
      if (!warehouses.any(
        (row) => row.name == _sourceWarehouse && matchesCompany(row),
      )) {
        _sourceWarehouse = null;
      }
      if (!warehouses.any(
        (row) => row.name == _targetWarehouse && matchesCompany(row),
      )) {
        _targetWarehouse = null;
      }
      for (final row in _rows) {
        row.sourceWarehouse ??= _sourceWarehouse;
        row.targetWarehouse ??= _targetWarehouse;
      }
      final loaded = await Future.wait([
        _fetchItems(),
        state.appState.fetchNamingSeries('Stock Entry'),
      ]);
      final options = loaded[0] as List<ErpItemOption>;
      final series = loaded[1] as List<String>;
      if (!mounted) return;
      final mergedOptions = [...options];
      for (final row in _rows) {
        final code = row.itemCode?.trim() ?? '';
        if (code.isEmpty) continue;
        if (mergedOptions.any((option) => option.id == code)) continue;
        final label = row.itemName.trim().isEmpty
            ? code
            : '${row.itemName} - $code';
        mergedOptions.insert(0, ErpItemOption(id: code, label: label));
      }
      setState(() {
        _warehouses = warehouses;
        _itemOptions = mergedOptions;
        _seriesOptions = series;
        _series ??= series.isEmpty ? null : series.first;
      });
      if (_isEdit) {
        _editSignature = _currentEditSignature();
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = captureErpError(
            context,
            error,
            action: 'memuat form ${widget.kind.title}',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _applyExisting(
    WarehouseStockState state, {
    StockEntryDetail? detail,
  }) async {
    final name = widget.existingName?.trim() ?? '';
    if (name.isEmpty) return;
    detail ??= await state.fetchStockEntryDetail(name);
    _company = _normalized(detail.company) ?? _company;
    _sourceWarehouse = _normalized(detail.fromWarehouse) ?? _sourceWarehouse;
    _targetWarehouse = _normalized(detail.toWarehouse) ?? _targetWarehouse;
    _series = _normalized(detail.namingSeries) ?? _series;
    _costCenter = null;
    for (final item in detail.items) {
      final costCenter = _normalized(item.costCenter);
      if (costCenter != null) {
        _costCenter = costCenter;
        break;
      }
    }
    final parsedDate = DateTime.tryParse(detail.postingDate);
    if (parsedDate != null) {
      final timeParts = detail.postingTime.split(':');
      final hour = timeParts.isNotEmpty ? int.tryParse(timeParts[0]) ?? 0 : 0;
      final minute = timeParts.length > 1 ? int.tryParse(timeParts[1]) ?? 0 : 0;
      final second = timeParts.length > 2 ? int.tryParse(timeParts[2]) ?? 0 : 0;
      _postingDate = DateTime(
        parsedDate.year,
        parsedDate.month,
        parsedDate.day,
        hour,
        minute,
        second,
      );
    }
    _setPostingTime = detail.setPostingTime;
    _remarksController.text = detail.remarks;
    for (final row in _rows) {
      row.dispose();
    }
    _rows
      ..clear()
      ..addAll([
        for (final item in detail.items)
          _StockEntryItemRow(
            itemCode: _normalized(item.itemCode),
            itemName: item.itemName,
            uom: item.uom,
            sourceWarehouse: _normalized(item.sourceWarehouse),
            targetWarehouse: _normalized(item.targetWarehouse),
            basicRate: item.basicRate,
            qtyText: item.qty == item.qty.roundToDouble()
                ? item.qty.toInt().toString()
                : item.qty.toString(),
          ),
      ]);
    if (_rows.isEmpty) {
      _rows.add(
        _StockEntryItemRow(
          sourceWarehouse: _sourceWarehouse,
          targetWarehouse: _targetWarehouse,
        ),
      );
    }
    for (final row in _rows) {
      final code = row.itemCode;
      if (code == null || code.isEmpty) continue;
      _itemMeta[code] = _ItemMeta(
        name: row.itemName,
        uom: row.uom,
        rate: row.basicRate,
      );
    }
  }

  Future<List<ErpItemOption>> _fetchItems([String query = '']) async {
    final state = context.read<WarehouseStockState>();
      final q = query.trim();
    final filters = <List<dynamic>>[
      ['disabled', '=', 0],
      ['is_stock_item', '=', 1],
    ];
    final orFilters = q.isEmpty
        ? null
        : [
            ['item_code', 'like', '%$q%'],
            ['item_name', 'like', '%$q%'],
          ];
    List<Map<String, dynamic>> itemRows;
    try {
      itemRows = await state.frappeService.fetchResource(
        'Item',
        fields: const [
          'name',
          'item_name',
          'stock_uom',
          'valuation_rate',
          'standard_rate',
        ],
        filters: filters,
        orFilters: orFilters,
        orderBy: 'item_name asc',
        limit: 80,
      );
    } catch (_) {
      itemRows = await state.frappeService.fetchResource(
        'Item',
        fields: const ['name', 'item_name', 'stock_uom'],
        orFilters: orFilters,
        orderBy: 'item_name asc',
        limit: 80,
      );
    }

    final options = <ErpItemOption>[];
    for (final row in itemRows) {
      final id = row['name']?.toString().trim() ?? '';
      if (id.isEmpty) continue;
      final name = row['item_name']?.toString().trim().isNotEmpty == true
          ? row['item_name'].toString().trim()
          : id;
      _itemMeta[id] = _ItemMeta(
        name: name,
        uom: row['stock_uom']?.toString() ?? '',
        rate: NumParse.asDouble(row['valuation_rate'] ?? row['standard_rate']),
      );
      options.add(ErpItemOption(id: id, label: '$name - $id'));
    }
    return options;
  }

  Future<List<ErpItemOption>> _fetchCostCenters([String query = '']) async {
    final filters = <List<dynamic>>[
      ['is_group', '=', 0],
      if ((_company ?? '').trim().isNotEmpty) ['company', '=', _company],
    ];
    final q = query.trim();
    final orFilters = q.isEmpty
        ? null
        : [
            ['name', 'like', '%$q%'],
            ['cost_center_name', 'like', '%$q%'],
          ];
    final rows = await context.read<WarehouseStockState>().frappeService
        .fetchResource(
          'Cost Center',
          fields: const ['name'],
          filters: filters,
          orFilters: orFilters,
          orderBy: 'name asc',
          limit: 50,
        );
    return [
      for (final row in rows)
        if ((row['name']?.toString() ?? '').trim().isNotEmpty)
          ErpItemOption(
            id: row['name'].toString().trim(),
            label: row['name'].toString().trim(),
          ),
    ];
  }

  List<String> get _companies {
    final fromStock = context
        .read<WarehouseStockState>()
        .stockCompanies
        .map((entry) => entry.key)
        .where((company) => company.trim().isNotEmpty)
        .toList();
    if (fromStock.isNotEmpty) return fromStock;
    final fromWarehouses = <String>{};
    for (final warehouse in _warehouses) {
      if (warehouse.company.trim().isNotEmpty) {
        fromWarehouses.add(warehouse.company);
      }
    }
    return fromWarehouses.toList()..sort();
  }

  List<WarehouseInfo> get _companyWarehouses {
    final company = _company?.trim() ?? '';
    final filtered = _warehouses
        .where(
          (row) =>
              company.isEmpty ||
              row.company.isEmpty ||
              row.company == company,
        )
        .toList();
    if (filtered.isNotEmpty) return filtered;
    return _warehouses;
  }

  String? _resolveCompany(
    WarehouseStockState state,
    List<WarehouseInfo> warehouses,
  ) {
    bool hasWarehouse(String? company) {
      final value = company?.trim() ?? '';
      if (value.isEmpty) return warehouses.isNotEmpty;
      return warehouses.any((row) => row.company == value);
    }

    final current = _company?.trim() ?? '';
    if (current.isNotEmpty && hasWarehouse(current)) return current;

    final preferred = state.preferredCompany(
      warehouses
          .map((row) => row.company)
          .where((company) => company.trim().isNotEmpty),
    );
    if (preferred != null && hasWarehouse(preferred)) return preferred;

    for (final warehouse in warehouses) {
      if (warehouse.company.trim().isNotEmpty) return warehouse.company;
    }
    return current.isEmpty ? null : current;
  }

  void _addRow() {
    setState(() {
      _rows.add(
        _StockEntryItemRow(
          sourceWarehouse: _sourceWarehouse,
          targetWarehouse: _targetWarehouse,
        ),
      );
    });
  }

  void _removeRow(int index) {
    if (_rows.length <= 1) {
      final first = _rows.first;
      first.dispose();
      setState(() {
        _rows
          ..clear()
          ..add(
            _StockEntryItemRow(
              sourceWarehouse: _sourceWarehouse,
              targetWarehouse: _targetWarehouse,
            ),
          );
      });
      return;
    }
    final row = _rows.removeAt(index);
    row.dispose();
    setState(() {});
  }

  void _applyItem(int index, String? itemCode) {
    final row = _rows[index];
    row.itemCode = itemCode;
    final meta = itemCode == null ? null : _itemMeta[itemCode];
    row.itemName = meta?.name ?? '';
    row.uom = meta?.uom ?? '';
    row.basicRate = meta?.rate ?? 0;
    row.sourceWarehouse ??= _sourceWarehouse;
    row.targetWarehouse ??= _targetWarehouse;
    setState(() {});
    if (itemCode != null) unawaited(_refreshRowRate(index));
  }

  Future<void> _refreshRowRate(int index) async {
    if (index < 0 || index >= _rows.length) return;
    final row = _rows[index];
    final itemCode = row.itemCode;
    if (itemCode == null || itemCode.isEmpty) return;
    try {
      final details = await context
          .read<WarehouseStockState>()
          .fetchStockEntryItemDetails(
            itemCode: itemCode,
            company: _company,
            sourceWarehouse: row.sourceWarehouse ?? _sourceWarehouse,
            targetWarehouse: row.targetWarehouse ?? _targetWarehouse,
            postingDate: _postingDate,
            qty: row.qty > 0 ? row.qty : 1,
          );
      if (!mounted || index >= _rows.length) return;
      final current = _rows[index];
      if (current.itemCode != itemCode) return;
      final name = details['item_name']?.toString().trim() ?? '';
      final uom =
          (details['uom'] ?? details['stock_uom'])?.toString().trim() ?? '';
      final rate = NumParse.asDouble(
        details['basic_rate'] ?? details['valuation_rate'] ?? details['rate'],
      );
      setState(() {
        if (name.isNotEmpty) current.itemName = name;
        if (uom.isNotEmpty) current.uom = uom;
        if (rate > 0 || details.containsKey('basic_rate')) {
          current.basicRate = rate;
        }
      });
    } catch (_) {}
  }

  void _refreshFilledItemRates() {
    for (var i = 0; i < _rows.length; i++) {
      if ((_rows[i].itemCode ?? '').isNotEmpty) {
        unawaited(_refreshRowRate(i));
      }
    }
  }

  String _warehouseOptionLabel(WarehouseInfo warehouse) {
    final display = warehouse.displayName.trim();
    final name = warehouse.name.trim();
    if (display.isEmpty || display == name) return name;
    return '$display · $name';
  }

  Future<List<ErpItemOption>> _searchWarehouses(String query) async {
    final state = context.read<WarehouseStockState>();
    final rows = await state.searchWarehouses(query);
    if (!mounted) return const [];
    if (rows.isNotEmpty) {
      setState(() {
        final byName = {for (final warehouse in _warehouses) warehouse.name: warehouse};
        for (final warehouse in rows) {
          byName[warehouse.name] = warehouse;
        }
        _warehouses = byName.values.toList()
          ..sort((a, b) => a.name.compareTo(b.name));
      });
    }
    return [
      for (final warehouse in rows)
        ErpItemOption(
          id: warehouse.name,
          label: _warehouseOptionLabel(warehouse),
        ),
    ];
  }

  String? _rowSource(_StockEntryItemRow row) {
    if (_useHeaderWarehouses) {
      final fallback = _sourceWarehouse?.trim() ?? '';
      return fallback.isEmpty ? null : fallback;
    }
    final value = row.sourceWarehouse?.trim() ?? '';
    if (value.isNotEmpty) return value;
    final fallback = _sourceWarehouse?.trim() ?? '';
    return fallback.isEmpty ? null : fallback;
  }

  String? _rowTarget(_StockEntryItemRow row) {
    if (_useHeaderWarehouses) {
      final fallback = _targetWarehouse?.trim() ?? '';
      return fallback.isEmpty ? null : fallback;
    }
    final value = row.targetWarehouse?.trim() ?? '';
    if (value.isNotEmpty) return value;
    final fallback = _targetWarehouse?.trim() ?? '';
    return fallback.isEmpty ? null : fallback;
  }

  void _applyHeaderSourceWarehouse(String? value) {
    setState(() {
      _sourceWarehouse = value;
      for (final row in _rows) {
        row.sourceWarehouse = value;
      }
    });
    _refreshFilledItemRates();
  }

  void _applyHeaderTargetWarehouse(String? value) {
    setState(() {
      _targetWarehouse = value;
      for (final row in _rows) {
        row.targetWarehouse = value;
      }
    });
  }

  String _currentEditSignature() {
    return [
      _company ?? '',
      _sourceWarehouse ?? '',
      _targetWarehouse ?? '',
      _costCenter ?? '',
      _postingDate.toIso8601String(),
      _setPostingTime.toString(),
      _remarksController.text.trim(),
      for (final row in _rows)
        [
          row.itemCode ?? '',
          row.qty,
          row.sourceWarehouse ?? '',
          row.targetWarehouse ?? '',
          row.basicRate,
        ].join('|'),
    ].join('||');
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final filled = _rows
        .where((row) => (row.itemCode ?? '').isNotEmpty)
        .toList();
    if (filled.isEmpty) {
      setState(() => _error = 'Tambahkan minimal satu item.');
      return;
    }
    if (_useHeaderWarehouses) {
      if (_needsSource && (_sourceWarehouse ?? '').trim().isEmpty) {
        setState(() => _error = 'Default Source Warehouse wajib dipilih.');
        return;
      }
      if (_needsTarget && (_targetWarehouse ?? '').trim().isEmpty) {
        setState(() => _error = 'Default Target Warehouse wajib dipilih.');
        return;
      }
      if (_needsSource &&
          _needsTarget &&
          !widget.kind.allowSameWarehouse &&
          (_sourceWarehouse ?? '') == (_targetWarehouse ?? '')) {
        setState(() => _error = 'Gudang asal dan tujuan harus berbeda.');
        return;
      }
    } else {
      if (_needsSource &&
          _needsTarget &&
          !widget.kind.allowSameWarehouse &&
          (_sourceWarehouse ?? '') == (_targetWarehouse ?? '') &&
          (_sourceWarehouse ?? '').isNotEmpty) {
        setState(() => _error = 'Gudang asal dan tujuan harus berbeda.');
        return;
      }
      for (var i = 0; i < filled.length; i++) {
        final row = filled[i];
        final source = _rowSource(row);
        final target = _rowTarget(row);
        if ((source ?? '').isEmpty && (target ?? '').isEmpty) {
          setState(
            () => _error =
                'Item ${i + 1}: isi Source Warehouse, Target Warehouse, atau keduanya.',
          );
          return;
        }
      }
    }
    if ((_costCenter ?? '').trim().isEmpty) {
      setState(() => _error = 'Cost Center wajib dipilih sebelum save/submit.');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final costCenter = _costCenter!.trim();
      final payload = [
        for (final row in filled)
          {
            'item_code': row.itemCode,
            'item_name': row.itemName,
            'qty': row.qty,
            'uom': row.uom,
            'conversion_factor': 1,
            if (row.basicRate > 0) 'basic_rate': row.basicRate,
            if (_needsSource && (_rowSource(row) ?? '').isNotEmpty)
              's_warehouse': _rowSource(row),
            if (_needsTarget && (_rowTarget(row) ?? '').isNotEmpty)
              't_warehouse': _rowTarget(row),
            'cost_center': costCenter,
          },
      ];
      final stockState = context.read<WarehouseStockState>();
      if (_isEdit && _editSignature == _currentEditSignature()) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Tidak ada perubahan. Stock Entry tidak di-update.'),
          ),
        );
        Navigator.pop(context, false);
        return;
      }
      if (_isEdit) {
        await stockState.updateStockEntry(
          name: widget.existingName!.trim(),
          stockEntryType: widget.kind.stockEntryType,
          purpose: widget.kind.purpose,
          company: _company,
          postingDate: _postingDate,
          setPostingTime: _setPostingTime,
          fromWarehouse: _needsSource ? _sourceWarehouse : null,
          toWarehouse: _needsTarget ? _targetWarehouse : null,
          remarks: _remarksController.text,
          items: payload,
        );
      } else {
        await stockState.createStockEntry(
          stockEntryType: widget.kind.stockEntryType,
          purpose: widget.kind.purpose,
          company: _company,
          postingDate: _postingDate,
          setPostingTime: _setPostingTime,
          fromWarehouse: _needsSource ? _sourceWarehouse : null,
          toWarehouse: _needsTarget ? _targetWarehouse : null,
          namingSeries: _series,
          remarks: _remarksController.text,
          items: payload,
        );
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isEdit
                ? '${widget.kind.title} berhasil diupdate.'
                : '${widget.kind.title} berhasil dibuat sebagai draft.',
          ),
          backgroundColor: AppColors.primary,
        ),
      );
      Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = captureErpError(
            context,
            error,
            action: _isEdit
                ? 'memperbarui ${widget.kind.title}'
                : 'membuat ${widget.kind.title}',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  InputDecoration _fieldDecoration(
    String label, {
    String? hint,
    Widget? prefixIcon,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: prefixIcon,
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: AppColors.background,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: AppColors.primary.withValues(alpha: 0.2)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(
          color: AppColors.primary.withValues(alpha: 0.2),
        ),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    );
  }

  BoxDecoration get _cardDecoration => BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(12),
    boxShadow: [
      BoxShadow(
        color: Colors.black.withValues(alpha: 0.05),
        blurRadius: 8,
        offset: const Offset(0, 2),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final companies = _companies;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.white,
        elevation: 1,
        shadowColor: Colors.black.withValues(alpha: 0.08),
        centerTitle: false,
        titleSpacing: 16,
        title: Text(
          _isEdit ? 'Edit Stock Entry' : 'New Stock Entry',
          style: const TextStyle(
            color: AppColors.primary,
            fontSize: 18,
            fontWeight: FontWeight.w900,
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: AppColors.primary),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: TmsxResponsive.pagePadding(context, top: 16, bottom: 24),
              child: TmsxResponsiveBody(
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        decoration: _cardDecoration,
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Text(
                              'Informasi Stock Entry',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: AppColors.slate,
                              ),
                            ),
                            const SizedBox(height: 12),
                            if (!_isEdit && _seriesOptions.isNotEmpty) ...[
                              ErpItemAutocompleteField(
                                label: 'Series',
                                selectedId: _seriesOptions.contains(_series)
                                    ? _series
                                    : null,
                                decoration: _fieldDecoration('Series'),
                                options: [
                                  for (final series in _seriesOptions)
                                    ErpItemOption(id: series, label: series),
                                ],
                                onSelected: (value) =>
                                    setState(() => _series = value),
                                validator: (value) =>
                                    value == null || value.trim().isEmpty
                                    ? 'Series wajib dipilih'
                                    : null,
                              ),
                              const SizedBox(height: 12),
                            ],
                            TextFormField(
                              initialValue: widget.kind.title,
                              readOnly: true,
                              enabled: false,
                              decoration: _fieldDecoration(
                                'Stock Entry Type',
                              ).copyWith(
                                prefixIcon: const Icon(
                                  Icons.lock_outline_rounded,
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            ErpItemAutocompleteField(
                              label: 'Company',
                              selectedId: companies.contains(_company)
                                  ? _company
                                  : null,
                              decoration: _fieldDecoration('Company'),
                              options: [
                                for (final company in companies)
                                  ErpItemOption(id: company, label: company),
                              ],
                              onSelected: (value) {
                                setState(() {
                                  _company = value;
                                  _sourceWarehouse = null;
                                  _targetWarehouse = null;
                                  _costCenter = null;
                                  for (final row in _rows) {
                                    row.sourceWarehouse = null;
                                    row.targetWarehouse = null;
                                  }
                                });
                                _refreshFilledItemRates();
                              },
                              validator: (value) =>
                                  value == null || value.trim().isEmpty
                                  ? 'Company wajib dipilih'
                                  : null,
                            ),
                            const SizedBox(height: 12),
                            CheckboxListTile(
                              contentPadding: EdgeInsets.zero,
                              dense: true,
                              controlAffinity: ListTileControlAffinity.leading,
                              value: _setPostingTime,
                              activeColor: AppColors.primary,
                              title: const Text(
                                'Edit Posting Date and Time',
                                style: TextStyle(
                                  color: AppColors.navy,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              onChanged: (value) {
                                setState(() {
                                  _setPostingTime = value ?? false;
                                  if (!_setPostingTime) {
                                    _postingDate = DateTime.now();
                                  }
                                });
                                if (!_setPostingTime) {
                                  _refreshFilledItemRates();
                                }
                              },
                            ),
                            const SizedBox(height: 4),
                            GestureDetector(
                              onTap: !_setPostingTime
                                  ? null
                                  : () async {
                                      final picked = await showDatePicker(
                                        context: context,
                                        initialDate: _postingDate,
                                        firstDate: DateTime(2020),
                                        lastDate: DateTime.now().add(
                                          const Duration(days: 365),
                                        ),
                                      );
                                      if (picked == null) return;
                                      setState(() {
                                        _postingDate = DateTime(
                                          picked.year,
                                          picked.month,
                                          picked.day,
                                          _postingDate.hour,
                                          _postingDate.minute,
                                          _postingDate.second,
                                        );
                                        _setPostingTime = true;
                                      });
                                      _refreshFilledItemRates();
                                    },
                              child: Container(
                                decoration: BoxDecoration(
                                  color: AppColors.background,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: AppColors.primary.withValues(
                                      alpha: _setPostingTime ? 0.2 : 0.12,
                                    ),
                                  ),
                                ),
                                padding: const EdgeInsets.all(12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Icon(
                                          Icons.calendar_today,
                                          size: 14,
                                          color: _setPostingTime
                                              ? AppColors.slate
                                              : AppColors.slate.withValues(
                                                  alpha: 0.5,
                                                ),
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          'Posting Date',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: _setPostingTime
                                                ? AppColors.slate
                                                : AppColors.slate.withValues(
                                                    alpha: 0.5,
                                                  ),
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      DateFormat(
                                        'dd-MM-yyyy',
                                      ).format(_postingDate),
                                      style: TextStyle(
                                        fontSize: 14,
                                        color: _setPostingTime
                                            ? AppColors.navy
                                            : AppColors.slate,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            ErpItemAutocompleteField(
                              key: ValueKey(
                                'cc:${_company ?? ''}:${_costCenter ?? ''}',
                              ),
                              label: 'Cost Center',
                              selectedId: _costCenter,
                              decoration: _fieldDecoration(
                                'Cost Center',
                                hint: 'Pilih Cost Center',
                              ),
                              options: [
                                if ((_costCenter ?? '').isNotEmpty)
                                  ErpItemOption(
                                    id: _costCenter!,
                                    label: _costCenter!,
                                  ),
                              ],
                              onSearch: _fetchCostCenters,
                              onSelected: (value) =>
                                  setState(() => _costCenter = value),
                              validator: (value) =>
                                  value == null || value.trim().isEmpty
                                  ? 'Cost Center wajib dipilih'
                                  : null,
                            ),
                            if (_useHeaderWarehouses) ...[
                              if (_needsSource) ...[
                                const SizedBox(height: 12),
                                _headerWarehouseField(
                                  label: 'Default Source Warehouse',
                                  selectedId: _sourceWarehouse,
                                  onSelected: _applyHeaderSourceWarehouse,
                                  requiredField: true,
                                ),
                              ],
                              if (_needsTarget) ...[
                                const SizedBox(height: 12),
                                _headerWarehouseField(
                                  label: 'Default Target Warehouse',
                                  selectedId: _targetWarehouse,
                                  onSelected: _applyHeaderTargetWarehouse,
                                  requiredField: true,
                                ),
                              ],
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Container(
                        decoration: _cardDecoration,
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Text(
                              'Items',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: AppColors.navy,
                              ),
                            ),
                            const SizedBox(height: 12),
                            ..._rows.indexed.map(
                              (entry) => _itemRowCard(entry.$1, entry.$2),
                            ),
                            OutlinedButton.icon(
                              onPressed: _addRow,
                              icon: const Icon(Icons.add_rounded),
                              label: const Text('Add Row'),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Container(
                        decoration: _cardDecoration,
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Text(
                              'Other Info',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: AppColors.navy,
                              ),
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _remarksController,
                              minLines: 3,
                              maxLines: 6,
                              textInputAction: TextInputAction.newline,
                              decoration: _fieldDecoration(
                                'Remarks',
                                hint: 'Catatan tambahan (opsional)',
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 12),
                        Text(
                          _error!,
                          style: const TextStyle(
                            color: Colors.redAccent,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: _saving ? null : _save,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          minimumSize: const Size.fromHeight(48),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text(
                          _saving
                              ? 'Menyimpan...'
                              : (_isEdit
                                    ? 'Update Stock Entry'
                                    : 'Save Stock Entry'),
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }

  Widget _itemRowCard(int index, _StockEntryItemRow row) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Item ${index + 1}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: AppColors.navy,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Hapus item',
                onPressed: () => _removeRow(index),
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  color: Colors.redAccent,
                ),
              ),
            ],
          ),
          ErpItemAutocompleteField(
            label: 'Nama Item / Kode',
            selectedId: row.itemCode,
            options: _itemOptions,
            onSearch: _fetchItems,
            decoration: InputDecoration(
              labelText: 'Nama Item / Kode',
              hintText: 'Pilih atau search item',
              prefixIcon: const Icon(Icons.inventory_2_rounded),
              filled: true,
              fillColor: AppColors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18),
                borderSide: BorderSide(
                  color: AppColors.primary.withValues(alpha: 0.16),
                ),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18),
                borderSide: BorderSide(
                  color: AppColors.primary.withValues(alpha: 0.10),
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(18),
                borderSide: BorderSide(
                  color: AppColors.primary.withValues(alpha: 0.36),
                  width: 1.4,
                ),
              ),
            ),
            onSelected: (value) => _applyItem(index, value),
          ),
          if (row.itemName.isNotEmpty) ...[
            const SizedBox(height: 10),
            TextFormField(
              key: ValueKey('name-${row.itemCode}-$index'),
              initialValue: row.itemName,
              readOnly: true,
              enabled: false,
              decoration: _fieldDecoration('Item Name'),
            ),
          ],
          const SizedBox(height: 10),
          TextFormField(
            controller: row.qtyCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: _fieldDecoration(
              'Qty',
              prefixIcon: IconButton(
                tooltip: 'Kurangi quantity',
                onPressed: () {
                  final next = (row.qty - 1).clamp(0, 999999);
                  row.qtyCtrl.text = next == 0 ? '1' : '$next';
                  setState(() {});
                },
                icon: const Icon(Icons.remove_rounded),
              ),
              suffixIcon: IconButton(
                tooltip: 'Tambah quantity',
                onPressed: () {
                  row.qtyCtrl.text = '${row.qty + 1}';
                  setState(() {});
                },
                icon: const Icon(Icons.add_rounded),
              ),
            ),
            validator: (value) {
              if ((row.itemCode ?? '').isEmpty) return null;
              final qty = double.tryParse(value?.trim() ?? '');
              return qty == null || qty <= 0 ? 'Qty > 0' : null;
            },
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  key: ValueKey('uom-${row.itemCode}-$index-${row.uom}'),
                  initialValue: row.uom,
                  readOnly: true,
                  enabled: false,
                  decoration: _fieldDecoration('UOM'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextFormField(
                  key: ValueKey('rate-${row.itemCode}-$index-${row.basicRate}'),
                  initialValue: _formatRate(row.basicRate),
                  readOnly: true,
                  enabled: false,
                  decoration: _fieldDecoration('Basic Rate'),
                ),
              ),
            ],
          ),
          if (!_useHeaderWarehouses && _needsSource) ...[
            const SizedBox(height: 10),
            _itemWarehouseField(
              index: index,
              label: 'Source Warehouse',
              selectedId: row.sourceWarehouse,
              onSelected: (value) {
                setState(() => row.sourceWarehouse = value);
                unawaited(_refreshRowRate(index));
              },
            ),
          ],
          if (!_useHeaderWarehouses && _needsTarget) ...[
            const SizedBox(height: 10),
            _itemWarehouseField(
              index: index,
              label: 'Target Warehouse',
              selectedId: row.targetWarehouse,
              onSelected: (value) {
                setState(() => row.targetWarehouse = value);
                unawaited(_refreshRowRate(index));
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _headerWarehouseField({
    required String label,
    required String? selectedId,
    required ValueChanged<String?> onSelected,
    bool requiredField = false,
  }) {
    final warehouses = _companyWarehouses;
    final selected = selectedId?.trim() ?? '';
    return ErpItemAutocompleteField(
      key: ValueKey('header-$label-$selected'),
      label: requiredField ? '$label *' : label,
      selectedId: warehouses.any((row) => row.name == selected)
          ? selected
          : (selected.isEmpty ? null : selected),
      decoration: _fieldDecoration(
        requiredField ? '$label *' : label,
        hint: 'Pilih gudang default',
      ),
      options: [
        if (selected.isNotEmpty &&
            !warehouses.any((row) => row.name == selected))
          ErpItemOption(id: selected, label: selected),
        for (final warehouse in warehouses)
          ErpItemOption(
            id: warehouse.name,
            label: _warehouseOptionLabel(warehouse),
          ),
      ],
      onSearch: _searchWarehouses,
      onSelected: onSelected,
      validator: requiredField
          ? (value) => value == null || value.trim().isEmpty
                ? '$label wajib dipilih'
                : null
          : null,
    );
  }

  Widget _itemWarehouseField({
    required int index,
    required String label,
    required String? selectedId,
    required ValueChanged<String?> onSelected,
  }) {
    final warehouses = _companyWarehouses;
    final selected = selectedId?.trim() ?? '';
    return ErpItemAutocompleteField(
      key: ValueKey('item-$label-$index-$selected'),
      label: label,
      selectedId: warehouses.any((row) => row.name == selected)
          ? selected
          : (selected.isEmpty ? null : selected),
      decoration: _fieldDecoration(
        label,
        hint: _itemWarehousesOptional
            ? 'Opsional per item'
            : 'Pilih gudang',
      ),
      options: [
        if (selected.isNotEmpty &&
            !warehouses.any((row) => row.name == selected))
          ErpItemOption(id: selected, label: selected),
        for (final warehouse in warehouses)
          ErpItemOption(
            id: warehouse.name,
            label: _warehouseOptionLabel(warehouse),
          ),
      ],
      onSearch: _searchWarehouses,
      onSelected: onSelected,
    );
  }

  String _formatRate(double value) {
    return NumberFormat('#,##0.##', 'id_ID').format(value);
  }
}

class _ItemMeta {
  final String name;
  final String uom;
  final double rate;

  const _ItemMeta({required this.name, required this.uom, required this.rate});
}

class _StockEntryItemRow {
  String? itemCode;
  String itemName;
  String uom;
  String? sourceWarehouse;
  String? targetWarehouse;
  double basicRate;
  final TextEditingController qtyCtrl;

  _StockEntryItemRow({
    this.itemCode,
    this.itemName = '',
    this.uom = '',
    this.sourceWarehouse,
    this.targetWarehouse,
    this.basicRate = 0,
    String qtyText = '1',
  }) : qtyCtrl = TextEditingController(text: qtyText);

  double get qty => double.tryParse(qtyCtrl.text.trim()) ?? 0;

  void dispose() {
    qtyCtrl.dispose();
  }
}
