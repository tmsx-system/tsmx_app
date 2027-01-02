import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../config/hub_features.dart';
import '../../../state/auth/auth_state.dart';
import '../../../state/selling/sales_overview_state.dart';
import '../../../theme/app_colors.dart';
import 'sales_custom_block_report_view.dart';
import 'sales_top_customers_tab.dart';

class SalesReportTab extends StatefulWidget {
  const SalesReportTab({super.key});

  @override
  State<SalesReportTab> createState() => _SalesReportTabState();
}

class _SalesReportTabState extends State<SalesReportTab>
    with SingleTickerProviderStateMixin {
  /// Tab label mapped to the ERPNext Custom HTML Block it shows.
  static const _companyReports = {
    'Store Growth': 'Same Store Sales Growth',
    'Return': 'Sales Return',
    'Margin Channel': 'Sales & Gross Margin by Channel',
    'OTIF': 'On Time In Full (OTIF)',
    'Summary': 'Sales Summary',
    'Item Group': 'Sales by Item Group & Item',
    'Customer & Item': 'Sales by Customer & Item',
    'Sales Person': 'by Sales Person',
    'Warehouse': 'by Warehouse',
    'Gross Margin': 'Gross Margin Analysis',
  };

  late final TabController _tabController;
  late final List<String> _tabs;
  late final Map<String, String> _reports;

  @override
  void initState() {
    super.initState();
    // These reports cover the whole company and have no sales person
    // filter, so scoped sales users only get Ranking.
    final scoped = context
        .read<SalesOverviewState>()
        .mobileAccess
        .shouldScopeSalesData;
    final auth = context.read<AuthState>();
    _tabs = [
      for (final label in HubFeature.salesReportTabs.keys)
        if ((label == 'Ranking' || !scoped) &&
            auth.hubFeatureEnabled(HubFeature.salesReportTabs[label]!))
          label,
    ];
    _reports = {
      for (final label in _tabs)
        if (_companyReports.containsKey(label)) label: _companyReports[label]!,
    };
    _tabController = TabController(length: _tabs.length, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_tabs.isEmpty) {
      return const ColoredBox(
        color: AppColors.background,
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Tidak ada report yang aktif untuk site ini.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.slate,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      );
    }
    return ColoredBox(
      color: AppColors.background,
      child: Column(
        children: [
          Container(
            color: AppColors.background,
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
            child: Container(
              height: 48,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: AppColors.border),
                boxShadow: AppColors.cardShadow,
              ),
              child: TabBar(
                controller: _tabController,
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                indicatorSize: TabBarIndicatorSize.tab,
                dividerColor: Colors.transparent,
                labelColor: AppColors.white,
                unselectedLabelColor: AppColors.slate,
                labelStyle: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                ),
                unselectedLabelStyle: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                ),
                indicator: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(18),
                ),
                tabs: [for (final label in _tabs) Tab(text: label)],
              ),
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              // Horizontal swipes belong to tables inside the embedded report.
              physics: const NeverScrollableScrollPhysics(),
              children: [
                for (final label in _tabs)
                  if (label == 'Ranking')
                    const SalesTopCustomersTab()
                  else
                    SalesCustomBlockReportView(blockName: _reports[label]!),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
