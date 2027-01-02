import 'mobile_role_registry.dart';

/// Feature keys stored on developer.willshine Fitur.feature_key.
class HubFeature {
  HubFeature._();

  static const salesOrder = 'sales_order';
  static const deliveryNote = 'delivery_note';
  static const salesInvoice = 'sales_invoice';
  static const salesVisit = 'sales_visit';
  static const nooRequest = 'noo_request';
  static const promoRequest = 'promo_request';
  static const tukarGuling = 'tukar_guling';
  static const customer = 'customer';
  static const spgVisit = 'spg_visit';
  static const spgDailyActivity = 'spg_daily_activity';
  static const spgDailyReport = 'spg_daily_report';
  static const spgAssignment = 'spg_assignment';
  static const storeTargetBySpg = 'store_target_by_spg';
  static const posProfile = 'pos_profile';
  static const posOpening = 'pos_opening';
  static const posInvoice = 'pos_invoice';
  static const posClosing = 'pos_closing';
  static const consignmentSalesOrder = 'consignment_sales_order';
  static const consignmentPosInvoice = 'consignment_pos_invoice';
  static const consignmentTransfer = 'consignment_transfer';
  static const consignmentStockReport = 'consignment_stock_report';
  static const collectionInvoice = 'collection_invoice';
  static const janjiBayar = 'janji_bayar';
  static const arAging = 'ar_aging';
  static const materialRequest = 'material_request';
  static const purchaseOrder = 'purchase_order';
  static const purchaseReceipt = 'purchase_receipt';
  static const purchaseInvoice = 'purchase_invoice';
  static const stock = 'stock';
  static const stockEntry = 'stock_entry';
  static const stockReconciliation = 'stock_reconciliation';
  static const stockOpname = 'stock_opname';
  static const reject = 'reject';
  static const qualityInspection = 'quality_inspection';
  static const ripeningMonitoring = 'ripening_monitoring';
  static const delivery = 'delivery';
  static const deliveryReturn = 'delivery_return';
  static const deliveryTrip = 'delivery_trip';
  static const bank = 'bank';
  static const arAp = 'ar_ap';
  static const generalLedger = 'general_ledger';
  static const journalEntry = 'journal_entry';
  static const todo = 'todo';
  static const salesReportRanking = 'sales_report_ranking';
  static const salesReportStoreGrowth = 'sales_report_store_growth';
  static const salesReportReturn = 'sales_report_return';
  static const salesReportMarginChannel = 'sales_report_margin_channel';
  static const salesReportOtif = 'sales_report_otif';
  static const salesReportSummary = 'sales_report_summary';
  static const salesReportItemGroup = 'sales_report_item_group';
  static const salesReportCustomerItem = 'sales_report_customer_item';
  static const salesReportSalesPerson = 'sales_report_sales_person';
  static const salesReportWarehouse = 'sales_report_warehouse';
  static const salesReportGrossMargin = 'sales_report_gross_margin';

  /// Sales Report tab label mapped to its feature key, in tab order.
  static const salesReportTabs = <String, String>{
    'Ranking': salesReportRanking,
    'Store Growth': salesReportStoreGrowth,
    'Return': salesReportReturn,
    'Margin Channel': salesReportMarginChannel,
    'OTIF': salesReportOtif,
    'Summary': salesReportSummary,
    'Item Group': salesReportItemGroup,
    'Customer & Item': salesReportCustomerItem,
    'Sales Person': salesReportSalesPerson,
    'Warehouse': salesReportWarehouse,
    'Gross Margin': salesReportGrossMargin,
  };

  static const byModule = <String, Set<String>>{
    MobileModule.sales: {
      salesOrder,
      deliveryNote,
      salesInvoice,
      salesVisit,
      nooRequest,
      promoRequest,
      tukarGuling,
      customer,
      salesReportRanking,
      salesReportStoreGrowth,
      salesReportReturn,
      salesReportMarginChannel,
      salesReportOtif,
      salesReportSummary,
      salesReportItemGroup,
      salesReportCustomerItem,
      salesReportSalesPerson,
      salesReportWarehouse,
      salesReportGrossMargin,
    },
    MobileModule.spg: {
      spgVisit,
      spgDailyActivity,
      spgDailyReport,
      spgAssignment,
      storeTargetBySpg,
      tukarGuling,
    },
    MobileModule.collection: {collectionInvoice, janjiBayar, arAging},
    MobileModule.pos: {posProfile, posOpening, posInvoice, posClosing},
    MobileModule.consignment: {
      consignmentSalesOrder,
      consignmentPosInvoice,
      consignmentTransfer,
      consignmentStockReport,
    },
    MobileModule.purchase: {
      materialRequest,
      purchaseOrder,
      purchaseReceipt,
      purchaseInvoice,
    },
    MobileModule.warehouse: {
      stock,
      stockEntry,
      stockReconciliation,
      stockOpname,
      reject,
      qualityInspection,
      ripeningMonitoring,
    },
    MobileModule.stock: {
      stock,
      stockEntry,
      stockReconciliation,
      stockOpname,
    },
    MobileModule.qualityControl: {qualityInspection, ripeningMonitoring},
    MobileModule.logistics: {delivery, deliveryReturn, deliveryTrip},
    MobileModule.finance: {bank, arAp},
    MobileModule.accounting: {generalLedger, journalEntry},
    MobileModule.approvals: {todo},
  };

  static bool moduleAllowed(String module, Set<String> enabled) {
    final keys = byModule[module.trim().toLowerCase()];
    if (keys == null || keys.isEmpty) return true;
    return keys.any(enabled.contains);
  }
}
