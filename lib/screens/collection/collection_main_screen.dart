import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../config/hub_features.dart';
import '../../state/auth/auth_state.dart';
import '../../state/selling/selling_filter_state.dart';
import '../../theme/app_colors.dart';
import '../selling/collection/sales_collection_tab.dart';
import '../shared/role_main_screen.dart';

class CollectionMainScreen extends StatefulWidget {
  const CollectionMainScreen({super.key});

  @override
  State<CollectionMainScreen> createState() => _CollectionMainScreenState();
}

class _CollectionMainScreenState extends State<CollectionMainScreen> {
  Future<bool>? _accessFuture;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _accessFuture ??= _loadAccess();
  }

  Future<bool> _loadAccess() async {
    final state = context.read<AuthState>();
    final invoice = await state.canReadDoctype('Sales Invoice');
    return invoice &&
        (state.hubFeatureEnabled(HubFeature.collectionInvoice) ||
            state.hubFeatureEnabled(HubFeature.janjiBayar) ||
            state.hubFeatureEnabled(HubFeature.arAging));
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: _accessFuture,
      builder: (context, snapshot) {
        final canAccess = snapshot.data;
        if (canAccess == null) {
          return const Scaffold(
            backgroundColor: AppColors.background,
            body: Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            ),
          );
        }
        if (!canAccess) return const _NoCollectionAccessScreen();
        return RoleMainScreen(
          title: 'Collection',
          fallbackUsername: 'Collection',
          onInitialize: (context) =>
              context.read<SellingFilterState>().loadSellingFilterOptions(),
          screensBuilder: (_) => const [SalesCollectionTab()],
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.account_balance_wallet_outlined),
              selectedIcon: Icon(Icons.account_balance_wallet_rounded),
              label: 'Koleksi',
            ),
          ],
        );
      },
    );
  }
}

class _NoCollectionAccessScreen extends StatelessWidget {
  const _NoCollectionAccessScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: AppColors.background,
      body: Center(
        child: Text(
          'Tidak ada akses Collection',
          style: TextStyle(color: AppColors.slate, fontWeight: FontWeight.w800),
        ),
      ),
    );
  }
}
