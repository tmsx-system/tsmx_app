import '../../models/sales_workspace.dart';
import '../../services/frappe_service.dart';
import '../../utils/mobile_access.dart';
import '../app_state_proxy_notifier.dart';
import 'selling_filter_state.dart';

class SalesOverviewState extends AppStateProxyNotifier {
  SalesOverviewState({required super.appState, required this.filterState}) {
    startWatchingAppState();
  }

  SellingFilterState filterState;

  @override
  List<Object?> get watchFields => [
    appState.isAuthenticated,
    appState.isSampleMode,
    appState.mobileAccess,
    appState.currentSalesPerson,
    appState.sellingCompanies,
    appState.sellingSalesGroups,
    appState.activeSalesVisit,
    appState.selectedSiteBaseUrl,
    appState.currentUser,
  ];

  FrappeService get frappeService => appState.frappeService;
  MobileAccess get mobileAccess => appState.mobileAccess;
  String? get currentUser => appState.currentUser;
  String get selectedSiteBaseUrl => appState.selectedSiteBaseUrl;
  String? get currentSalesPerson => appState.currentSalesPerson;
  String get sellingCompanyFilter => filterState.sellingCompanyFilter;
  List<String> get sellingCompanies => filterState.sellingCompanies;
  List<String> get sellingSalesGroups => filterState.sellingSalesGroups;
  SalesVisit? get activeSalesVisit => appState.activeSalesVisit;
  bool get canUseSales => appState.canUseSales;
  bool get isSalesManagerRole => appState.isSalesManagerRole;

  void updateFilterState(SellingFilterState value) {
    filterState = value;
  }

  String? preferredCompany(Iterable<String> options) {
    return appState.preferredCompany(options);
  }

  Future<void> loadSellingFilterOptions() {
    return appState.loadSellingFilterOptions();
  }

  Future<void> refreshDataForCurrentRole() {
    return appState.refreshDataForCurrentRole();
  }

  Future<DailySalesReport> fetchDailySalesReport({
    required String doctype,
    required DateTime from,
    required DateTime to,
    String? salesPerson,
    String? parentSalesPerson,
    String? company,
    String? itemGroup,
    String? brand,
    String? customer,
    String? territory,
    bool showReturnEntries = false,
  }) {
    return appState.fetchDailySalesReport(
      doctype: doctype,
      from: from,
      to: to,
      salesPerson: salesPerson,
      parentSalesPerson: parentSalesPerson,
      company: company,
      itemGroup: itemGroup,
      brand: brand,
      customer: customer,
      territory: territory,
      showReturnEntries: showReturnEntries,
    );
  }

  Future<List<String>> searchSellingFilterNames({
    required String doctype,
    String query = '',
  }) {
    return appState.searchSellingFilterNames(doctype: doctype, query: query);
  }

  Future<List<SalesCustomerOption>> searchSalesCustomers(String query) {
    return appState.searchSalesCustomers(query);
  }

  Future<List<SalesPersonCustomerRanking>> fetchTopCustomersFromSalesAnalytics({
    required DateTime from,
    required DateTime to,
    String? company,
    String basedOn = 'Sales Order',
    String? salesPerson,
    String range = 'Monthly',
  }) {
    return appState.fetchTopCustomersFromSalesAnalytics(
      from: from,
      to: to,
      company: company,
      basedOn: basedOn,
      salesPerson: salesPerson,
      range: range,
    );
  }

  Future<List<SalesPersonCustomerRanking>> fetchTopCustomersBySalesPerson({
    required DateTime from,
    required DateTime to,
    bool scopeToCurrentSales = false,
    String? salesPerson,
    String? parentSalesPerson,
    String? company,
  }) {
    return appState.fetchTopCustomersBySalesPerson(
      from: from,
      to: to,
      scopeToCurrentSales: scopeToCurrentSales,
      salesPerson: salesPerson,
      parentSalesPerson: parentSalesPerson,
      company: company,
    );
  }

  Future<List<CollectionRanking>> fetchCollectionRanking({
    required DateTime from,
    required DateTime to,
    String? filterSalesPerson,
    String? parentSalesPerson,
    String? company,
  }) {
    return appState.fetchCollectionRanking(
      from: from,
      to: to,
      filterSalesPerson: filterSalesPerson,
      parentSalesPerson: parentSalesPerson,
      company: company,
    );
  }

  Future<void> fetchSalesVisits({bool forceRefresh = false}) {
    return appState.fetchSalesVisits(forceRefresh: forceRefresh);
  }

  Future<void> checkOutSalesVisit(String visitId) {
    return appState.checkOutSalesVisit(visitId);
  }

  Future<Map<String, dynamic>> fetchCurrentUserProfile() {
    return appState.fetchCurrentUserProfile();
  }
}
