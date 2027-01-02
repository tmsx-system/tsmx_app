import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/hub_features.dart';
import '../../state/auth/auth_state.dart';
import '../../state/selling/sales_order_state.dart';
import '../../state/selling/selling_summary_state.dart';
import '../../state/todo/todo_state.dart';
import '../../theme/app_colors.dart';
import '../shared/role_main_screen.dart';
import '../tabs/selling_tab.dart';
import 'sales_order/create_sales_order_screen.dart';
import 'customer/customer_request_tab.dart';
import 'overview/sales_overview_tab.dart';
import 'overview/sales_report_tab.dart';
import 'tukar_guling/tukar_guling_tab.dart';
import '../spg/spg_main_screen.dart';

class SalesMainScreen extends StatefulWidget {
  const SalesMainScreen({super.key});

  @override
  State<SalesMainScreen> createState() => _SalesMainScreenState();
}

class _SalesMainScreenState extends State<SalesMainScreen> {
  final _orderTabIndex = ValueNotifier<int>(0);
  Future<_SalesDoctypePermissions>? _permissionsFuture;
  static const _sellingSegments = ['so', 'dn', 'si'];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _permissionsFuture ??= _loadPermissions();
  }

  @override
  void dispose() {
    _orderTabIndex.dispose();
    super.dispose();
  }

  void _selectOrderTab(int index) {
    _orderTabIndex.value = index.clamp(0, _sellingSegments.length - 1);
  }

  void _handleSellingSegmentChanged(String segment) {
    final nextIndex = _sellingSegments.indexOf(segment);
    if (nextIndex < 0 || _orderTabIndex.value == nextIndex) return;
    _orderTabIndex.value = nextIndex;
  }

  @override
  Widget build(BuildContext context) {
    if (context.watch<AuthState>().mobileAccess.isSpg) {
      return const SpgMainScreen();
    }
    return FutureBuilder<_SalesDoctypePermissions>(
      future: _permissionsFuture,
      builder: (context, snapshot) {
        final permissions = snapshot.data;
        if (permissions == null) {
          return const Scaffold(
            backgroundColor: AppColors.background,
            body: Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            ),
          );
        }
        return _buildRoleScreen(permissions);
      },
    );
  }

  Widget _buildRoleScreen(_SalesDoctypePermissions permissions) {
    final sellingSegments = permissions.sellingSegments;
    final entries = _buildMenuEntries(permissions, sellingSegments);
    if (entries.isEmpty) return const _NoSalesAccessScreen();

    final orderIndex = entries.indexWhere((entry) => entry.key == 'order');

    return RoleMainScreen(
      // Rebuild the cached menu when the site's feature list changes.
      key: ValueKey(context.read<AuthState>().hubFeatureSignature),
      title: permissions.canReadSalesOrder ? 'Sales' : 'Collection',
      fallbackUsername: 'Salesman',
      onInitialize: (context) async {
        if (context.read<AuthState>().mobileAccess.isSalesManager) {
          await context.read<TodoState>().fetchApprovalTodos();
        }
      },
      screensBuilder: (onMenuSelected) => entries
          .map(
            (entry) => entry.builder(
              _SalesMenuRouter(
                onMenuSelected: onMenuSelected,
                entries: entries,
              ),
            ),
          )
          .toList(growable: false),
      floatingActionButtonBuilder: (context, currentIndex) =>
          _buildSalesFab(context, currentIndex, orderIndex, permissions),
      destinations: entries.map((entry) => entry.destination).toList(),
    );
  }

  List<_SalesMenuEntry> _buildMenuEntries(
    _SalesDoctypePermissions permissions,
    List<String> sellingSegments,
  ) {
    final entries = <_SalesMenuEntry>[];
    final canShowOverview =
        permissions.canReadSalesOrder && permissions.canReadSalesInvoice;
    if (canShowOverview) {
      entries.add(
        _SalesMenuEntry(
          key: 'home',
          destination: const NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Beranda',
          ),
          builder: (router) => SalesOverviewTab(
            onMenuSelected: router.selectLegacySalesIndex,
            onOrderTabSelected: _selectOrderTab,
          ),
        ),
      );
    }
    if (sellingSegments.isNotEmpty && _hasReportTab(permissions)) {
      entries.add(
        _SalesMenuEntry(
          key: 'top_customers',
          destination: const NavigationDestination(
            icon: Icon(Icons.assessment_outlined),
            selectedIcon: Icon(Icons.assessment_rounded),
            label: 'Report',
          ),
          builder: (_) => const SalesReportTab(),
        ),
      );
    }
    if (sellingSegments.isNotEmpty) {
      entries.add(
        _SalesMenuEntry(
          key: 'order',
          destination: const NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long_rounded),
            label: 'Order',
          ),
          builder: (_) => ValueListenableBuilder<int>(
            valueListenable: _orderTabIndex,
            builder: (context, index, _) {
              final selected =
                  sellingSegments[index.clamp(0, sellingSegments.length - 1)];
              return SellingTab(
                selectedSegment: selected,
                allowedSegments: sellingSegments,
                onSegmentChanged: _handleSellingSegmentChanged,
              );
            },
          ),
        ),
      );
    }
    if (permissions.canReadTukarGuling) {
      entries.add(
        _SalesMenuEntry(
          key: 'tukar_guling',
          destination: const NavigationDestination(
            icon: Icon(Icons.swap_horiz_outlined),
            selectedIcon: Icon(Icons.swap_horiz_rounded),
            label: 'Tukar Guling',
          ),
          builder: (_) => const TukarGulingTab(),
        ),
      );
    }
    if (permissions.canReadCustomer) {
      entries.add(
        _SalesMenuEntry(
          key: 'customer',
          destination: const NavigationDestination(
            icon: Icon(Icons.groups_2_outlined),
            selectedIcon: Icon(Icons.groups_2_rounded),
            label: 'Customer',
          ),
          builder: (_) => const CustomerRequestTab(),
        ),
      );
    }
    return entries;
  }

  /// The Report menu shows while at least one of its tabs is enabled.
  bool _hasReportTab(_SalesDoctypePermissions permissions) {
    final auth = context.read<AuthState>();
    // Company-wide report tabs stay hidden for scoped sales users.
    final scoped = auth.mobileAccess.shouldScopeSalesData;
    return HubFeature.salesReportTabs.entries.any(
      (tab) =>
          (tab.key == 'Ranking' || !scoped) && auth.hubFeatureEnabled(tab.value),
    );
  }

  Future<_SalesDoctypePermissions> _loadPermissions() async {
    final state = context.read<AuthState>();
    final results = await Future.wait([
      state.canReadDoctype('Sales Order'),
      state.canCreateDoctype('Sales Order'),
      state.canReadDoctype('Delivery Note'),
      state.canReadDoctype('Sales Invoice'),
      state.canReadDoctype('Customer'),
      state.canReadDoctype('Tukar Guling'),
      state.canReadReport('Inactive Customers'),
      state.canReadDoctype('Item Price'),
      state.canReadDoctype('NOO Request'),
      state.canReadDoctype('Promo Request'),
    ]);
    final canOpenCustomer =
        results[4] && (results[6] || results[7] || results[8] || results[9]);
    final customerFeature =
        state.hubFeatureEnabled(HubFeature.customer) ||
        state.hubFeatureEnabled(HubFeature.nooRequest) ||
        state.hubFeatureEnabled(HubFeature.promoRequest);
    return _SalesDoctypePermissions(
      canReadSalesOrder:
          results[0] && state.hubFeatureEnabled(HubFeature.salesOrder),
      canCreateSalesOrder:
          results[1] && state.hubFeatureEnabled(HubFeature.salesOrder),
      canReadDeliveryNote:
          results[2] && state.hubFeatureEnabled(HubFeature.deliveryNote),
      canReadSalesInvoice:
          results[3] && state.hubFeatureEnabled(HubFeature.salesInvoice),
      canReadCustomer: canOpenCustomer && customerFeature,
      canReadTukarGuling:
          results[5] && state.hubFeatureEnabled(HubFeature.tukarGuling),
    );
  }

  Widget? _buildSalesFab(
    BuildContext context,
    int currentIndex,
    int orderIndex,
    _SalesDoctypePermissions permissions,
  ) {
    if (orderIndex < 0 || currentIndex != orderIndex) return null;
    if (!permissions.canCreateSalesOrder) return null;
    return ValueListenableBuilder<int>(
      valueListenable: _orderTabIndex,
      builder: (context, orderTabIndex, _) {
        if (orderTabIndex != 0) return const SizedBox.shrink();
        return FloatingActionButton.extended(
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.white,
          elevation: 10,
          extendedPadding: const EdgeInsets.symmetric(horizontal: 18),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          onPressed: () => _openCreateSalesOrder(context),
          icon: const Icon(Icons.add_rounded),
          label: const Text(
            'Buat SO',
            style: TextStyle(fontWeight: FontWeight.w900),
          ),
        );
      },
    );
  }

  Future<void> _openCreateSalesOrder(BuildContext context) async {
    final salesOrderState = context.read<SalesOrderState>();
    final sellingSummaryState = context.read<SellingSummaryState>();
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const CreateSalesOrderScreen()));
    if (!context.mounted) return;
    await Future.wait([
      salesOrderState.refreshSalesOrders(),
      sellingSummaryState.refreshSellingSummaries(documentType: 'Sales Order'),
    ]);
  }
}

class _SalesDoctypePermissions {
  final bool canReadSalesOrder;
  final bool canCreateSalesOrder;
  final bool canReadDeliveryNote;
  final bool canReadSalesInvoice;
  final bool canReadCustomer;
  final bool canReadTukarGuling;

  const _SalesDoctypePermissions({
    required this.canReadSalesOrder,
    required this.canCreateSalesOrder,
    required this.canReadDeliveryNote,
    required this.canReadSalesInvoice,
    required this.canReadCustomer,
    required this.canReadTukarGuling,
  });

  List<String> get sellingSegments => [
    if (canReadSalesOrder) 'so',
    if (canReadDeliveryNote) 'dn',
    if (canReadSalesInvoice) 'si',
  ];

  bool get hasAnyAccess =>
      canReadSalesOrder ||
      canReadDeliveryNote ||
      canReadSalesInvoice ||
      canReadCustomer ||
      canReadTukarGuling;
}

class _SalesMenuEntry {
  final String key;
  final NavigationDestination destination;
  final Widget Function(_SalesMenuRouter router) builder;

  const _SalesMenuEntry({
    required this.key,
    required this.destination,
    required this.builder,
  });
}

class _SalesMenuRouter {
  final ValueChanged<int> onMenuSelected;
  final List<_SalesMenuEntry> entries;

  const _SalesMenuRouter({required this.onMenuSelected, required this.entries});

  void selectLegacySalesIndex(int legacyIndex) {
    final key = switch (legacyIndex) {
      1 => 'order',
      2 => 'tukar_guling',
      3 => 'customer',
      _ => 'home',
    };
    final index = entries.indexWhere((entry) => entry.key == key);
    if (index >= 0) onMenuSelected(index);
  }
}

class _NoSalesAccessScreen extends StatelessWidget {
  const _NoSalesAccessScreen();

  @override
  Widget build(BuildContext context) => const Scaffold(
    backgroundColor: AppColors.background,
    body: Center(
      child: Padding(
        padding: EdgeInsets.all(24),
        child: Text(
          'Tidak ada akses Sales yang tersedia untuk user ini.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppColors.slate,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    ),
  );
}
