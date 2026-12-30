import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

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
  late final TabController _tabController;
  late final bool _showCompanyReports;

  @override
  void initState() {
    super.initState();
    // Same Store Sales Growth covers the whole company and has no sales
    // person filter, so scoped sales users only get Ranking.
    _showCompanyReports = !context
        .read<SalesOverviewState>()
        .mobileAccess
        .shouldScopeSalesData;
    _tabController = TabController(
      length: _showCompanyReports ? 2 : 1,
      vsync: this,
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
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
                tabs: [
                  const Tab(text: 'Ranking'),
                  if (_showCompanyReports)
                    const Tab(text: 'Same Store Sales Growth'),
                ],
              ),
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              // Horizontal swipes belong to tables inside the embedded report.
              physics: const NeverScrollableScrollPhysics(),
              children: [
                const SalesTopCustomersTab(),
                if (_showCompanyReports)
                  const SalesCustomBlockReportView(
                    blockName: 'Same Store Sales Growth',
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
