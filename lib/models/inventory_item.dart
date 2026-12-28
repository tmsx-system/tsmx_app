import '../utils/num_parse.dart';

enum StockStatus { inStock, lowStock, urgent }

class StockUomConversion {
  final String uom;
  final double conversionFactor;

  const StockUomConversion({required this.uom, required this.conversionFactor});

  double quantityFromStock(num stockQty) {
    if (conversionFactor <= 0) return 0;
    return stockQty / conversionFactor;
  }
}

String formatStockQty(num value) {
  final negative = value < 0;
  final abs = value.abs();
  final raw = abs == abs.roundToDouble()
      ? abs.round().toString()
      : abs.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
  final parts = raw.split('.');
  final grouped = _groupStockThousands(parts.first);
  final formatted = parts.length == 2 ? '$grouped,${parts[1]}' : grouped;
  return negative ? '-$formatted' : formatted;
}

String _groupStockThousands(String digits) {
  final buffer = StringBuffer();
  var count = 0;
  for (var i = digits.length - 1; i >= 0; i--) {
    buffer.write(digits[i]);
    count++;
    if (count == 3 && i > 0) {
      buffer.write('.');
      count = 0;
    }
  }
  return buffer.toString().split('').reversed.join('');
}

class InventoryItem {
  final String sku;
  final String name;
  final String warehouseId;
  final String? category;

  final int quantity;
  final int minStockThreshold;
  final double unitValue;
  final String uom;
  final List<StockUomConversion> alternateUoms;
  final StockStatus status;

  InventoryItem({
    required this.sku,
    required this.name,
    required this.warehouseId,
    required this.quantity,
    required this.minStockThreshold,
    this.category,
    this.unitValue = 0,
    this.uom = '',
    this.alternateUoms = const [],
    required this.status,
  });

  InventoryItem copyWith({
    String? sku,
    String? name,
    String? warehouseId,
    int? quantity,
    int? minStockThreshold,
    String? category,
    double? unitValue,
    String? uom,
    List<StockUomConversion>? alternateUoms,
    StockStatus? status,
  }) {
    return InventoryItem(
      sku: sku ?? this.sku,
      name: name ?? this.name,
      warehouseId: warehouseId ?? this.warehouseId,
      quantity: quantity ?? this.quantity,
      minStockThreshold: minStockThreshold ?? this.minStockThreshold,
      category: category ?? this.category,
      unitValue: unitValue ?? this.unitValue,
      uom: uom ?? this.uom,
      alternateUoms: alternateUoms ?? this.alternateUoms,
      status: status ?? this.status,
    );
  }

  InventoryItem withRecalculatedStatus() {
    if (minStockThreshold <= 0) {
      return copyWith(
        status: quantity > 0 ? StockStatus.inStock : StockStatus.urgent,
      );
    }

    StockStatus next;
    if (quantity <= (minStockThreshold * 0.25)) {
      next = StockStatus.urgent;
    } else if (quantity <= minStockThreshold) {
      next = StockStatus.lowStock;
    } else {
      next = StockStatus.inStock;
    }
    return copyWith(status: next);
  }

  factory InventoryItem.fromJson(Map<String, dynamic> json) {
    final sku = json['item_code']?.toString() ?? json['sku']?.toString() ?? '';
    final name =
        json['item_name']?.toString() ?? json['name']?.toString() ?? sku;

    final warehouseRaw =
        json['warehouse']?.toString() ?? json['warehouse_id']?.toString() ?? '';

    final quantity = NumParse.asInt(
      json['actual_qty'] ?? json['quantity'] ?? json['projected_qty'],
    );

    final minThreshold = NumParse.asInt(
      json['min_stock_threshold'] ?? json['reorder_level'],
      fallback: 0,
    );

    StockStatus status;
    if (minThreshold <= 0) {
      status = quantity > 0 ? StockStatus.inStock : StockStatus.urgent;
    } else if (quantity <= (minThreshold * 0.25)) {
      status = StockStatus.urgent;
    } else if (quantity <= minThreshold) {
      status = StockStatus.lowStock;
    } else {
      status = StockStatus.inStock;
    }

    final valuationRate = NumParse.asDouble(json['valuation_rate']);
    final stockValue = NumParse.asDouble(json['stock_value']);
    final unitValue = valuationRate > 0
        ? valuationRate
        : stockValue > 0 && quantity != 0
        ? stockValue / quantity.abs()
        : 0.0;

    final category =
        json['item_group']?.toString() ??
        json['category']?.toString() ??
        json['group']?.toString();
    final uom = json['stock_uom']?.toString().trim().isNotEmpty == true
        ? json['stock_uom'].toString().trim()
        : json['uom']?.toString().trim() ?? '';

    return InventoryItem(
      sku: sku,
      name: name,
      warehouseId: warehouseRaw,
      quantity: quantity,
      minStockThreshold: minThreshold,
      category: category,
      unitValue: unitValue,
      uom: uom,
      alternateUoms: const [],
      status: status,
    );
  }
}
