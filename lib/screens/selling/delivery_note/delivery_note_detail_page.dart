import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../models/delivery_note.dart';
import '../../../state/selling/delivery_note_state.dart';
import '../../../theme/app_colors.dart';
import '../../../utils/erp_doc_utils.dart';
import '../../../utils/erp_format.dart';
import '../../../widgets/erp/erp_error_box.dart';
import '../../../widgets/erp/erp_workflow_helper.dart';
import '../../../widgets/responsive/responsive_layout.dart';
import '../shared/selling_document_detail_sheet.dart';

class DeliveryNoteDetailPage extends StatefulWidget {
  const DeliveryNoteDetailPage({super.key, required this.documentId});

  final String documentId;

  static Future<void> open(BuildContext context, String documentId) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => DeliveryNoteDetailPage(documentId: documentId),
      ),
    );
  }

  @override
  State<DeliveryNoteDetailPage> createState() => _DeliveryNoteDetailPageState();
}

class _DeliveryNoteDetailPageState extends State<DeliveryNoteDetailPage> {
  DeliveryNote? _detail;
  Object? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!_loading || _error != null) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final detail = await context
          .read<DeliveryNoteState>()
          .loadDeliveryNoteDetail(widget.documentId);
      if (!mounted) return;
      setState(() {
        _detail = detail;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error;
        _loading = false;
      });
    }
  }

  Future<void> _submit(String id) async {
    if (!await confirmErpAction(
      context,
      title: 'Submit Delivery Note?',
      message: 'Submit $id?',
    )) {
      return;
    }
    if (!mounted) return;
    final ok = await runErpWorkflowAction(
      context,
      action: () => context.read<DeliveryNoteState>().submitDocument(
        'Delivery Note',
        id,
      ),
      successMessage: 'Delivery Note submitted',
    );
    if (ok && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final detail = _detail;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.white,
        foregroundColor: AppColors.navy,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          'Detail Delivery Note',
          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? ListView(
              padding: const EdgeInsets.all(16),
              children: [
                ErpErrorBox(message: _error.toString()),
                const SizedBox(height: 12),
                OutlinedButton(onPressed: _load, child: const Text('Coba lagi')),
              ],
            )
          : TmsxResponsiveBody(
              child: ListView(
                padding: TmsxResponsive.pagePadding(context, bottom: 28),
                children: [
                  SellingDocumentDetailView(
                    title: detail!.id,
                    subtitle: detail.customer,
                    statusText: detail.statusText,
                    icon: Icons.local_shipping_rounded,
                    metrics: [
                      SellingDetailMetric(
                        label: 'Total',
                        value: 'Rp ${formatErpCurrency(detail.value)}',
                        icon: Icons.payments_outlined,
                      ),
                      SellingDetailMetric(
                        label: 'Qty',
                        value: '${detail.itemsCount}',
                        icon: Icons.inventory_2_outlined,
                      ),
                    ],
                    infos: [
                      SellingDetailInfo(
                        label: 'Doc Status',
                        value: docStatusLabel(detail.docStatus),
                      ),
                      SellingDetailInfo(
                        label: 'Posting Date',
                        value: detail.date,
                      ),
                    ],
                    items: detail.items
                        .map(
                          (item) => SellingDetailItem(
                            title: item.itemName,
                            subtitle: item.itemCode,
                            qty:
                                '${formatErpCurrency(item.qty)}${item.uom.isEmpty ? '' : ' ${item.uom}'}',
                            rate: 'Rp ${formatErpCurrency(item.rate)}',
                            amount: 'Rp ${formatErpCurrency(item.amount)}',
                            note: item.warehouse,
                          ),
                        )
                        .toList(),
                    footer: isDocDraft(detail.docStatus)
                        ? erpActionButton(
                            label: 'Submit Delivery Note',
                            icon: Icons.check_circle_outline_rounded,
                            filled: true,
                            onPressed: () => _submit(detail.id),
                          )
                        : null,
                  ),
                ],
              ),
            ),
    );
  }
}
