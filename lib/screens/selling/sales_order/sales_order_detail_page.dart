import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../models/sales_order.dart';
import '../../../state/selling/sales_order_state.dart';
import '../../../theme/app_colors.dart';
import '../../../utils/erp_doc_utils.dart';
import '../../../utils/erp_format.dart';
import '../../../widgets/erp/erp_attachment_photos.dart';
import '../../../widgets/erp/erp_error_box.dart';
import '../../../widgets/erp/erp_workflow_helper.dart';
import '../../../widgets/responsive/responsive_layout.dart';
import '../delivery_note/delivery_note_detail_page.dart';
import '../sales_invoice/sales_invoice_detail_page.dart';
import '../shared/selling_document_detail_sheet.dart';

class SalesOrderDetailPage extends StatefulWidget {
  const SalesOrderDetailPage({
    super.key,
    required this.orderId,
    required this.canEdit,
    required this.canPrint,
    required this.onDuplicate,
    required this.onEdit,
    required this.onDownload,
    required this.onPrint,
    required this.onWorkflow,
    required this.onSubmit,
  });

  final String orderId;
  final bool canEdit;
  final bool canPrint;
  final void Function(SalesOrder detail) onDuplicate;
  final VoidCallback onEdit;
  final VoidCallback onDownload;
  final VoidCallback onPrint;
  final Future<void> Function(String action) onWorkflow;
  final Future<void> Function() onSubmit;

  static Future<void> open(
    BuildContext context, {
    required String orderId,
    required bool canEdit,
    required bool canPrint,
    required void Function(SalesOrder detail) onDuplicate,
    required VoidCallback onEdit,
    required VoidCallback onDownload,
    required VoidCallback onPrint,
    required Future<void> Function(String action) onWorkflow,
    required Future<void> Function() onSubmit,
  }) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => SalesOrderDetailPage(
          orderId: orderId,
          canEdit: canEdit,
          canPrint: canPrint,
          onDuplicate: onDuplicate,
          onEdit: onEdit,
          onDownload: onDownload,
          onPrint: onPrint,
          onWorkflow: onWorkflow,
          onSubmit: onSubmit,
        ),
      ),
    );
  }

  @override
  State<SalesOrderDetailPage> createState() => _SalesOrderDetailPageState();
}

class _SalesOrderDetailPageState extends State<SalesOrderDetailPage> {
  SalesOrder? _detail;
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
          .read<SalesOrderState>()
          .loadSalesOrderDetail(widget.orderId);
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
          'Detail Sales Order',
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
                    statusText: detail.effectiveStatusText,
                    statusBeside: detail.warehouseStatus,
                    icon: Icons.point_of_sale_rounded,
                    metrics: [
                      SellingDetailMetric(
                        label: 'Total',
                        value: 'Rp ${formatErpCurrency(detail.value)}',
                        icon: Icons.payments_outlined,
                      ),
                      SellingDetailMetric(
                        label: 'Items',
                        value: '${detail.itemsCount}',
                        icon: Icons.inventory_2_outlined,
                      ),
                      SellingDetailMetric(
                        label: 'Delivered',
                        value: '${detail.perDelivered.toStringAsFixed(1)}%',
                        icon: Icons.local_shipping_outlined,
                      ),
                      SellingDetailMetric(
                        label: 'Billed',
                        value: '${detail.perBilled.toStringAsFixed(1)}%',
                        icon: Icons.receipt_long_outlined,
                      ),
                    ],
                    infos: [
                      SellingDetailInfo(
                        label: 'Doc Status',
                        value: docStatusLabel(detail.docStatus),
                      ),
                      SellingDetailInfo(label: 'Date', value: detail.date),
                      if (detail.sellingPriceList.isNotEmpty)
                        SellingDetailInfo(
                          label: 'Price List',
                          value: detail.sellingPriceList,
                        ),
                      if (detail.currency.isNotEmpty)
                        SellingDetailInfo(
                          label: 'Currency',
                          value: detail.currency,
                        ),
                      if (detail.poNo.isNotEmpty)
                        SellingDetailInfo(
                          label: "Customer's Purchase Order",
                          value: detail.poNo,
                        ),
                      SellingDetailInfo(
                        label: 'Noted',
                        value: detail.noted.trim().isEmpty
                            ? '-'
                            : detail.noted.trim(),
                      ),
                    ],
                    items: detail.items
                        .map(
                          (item) => SellingDetailItem(
                            title: item.itemName,
                            subtitle: item.itemCode,
                            qty: item.uom.trim().isEmpty
                                ? '${item.qty}'
                                : '${item.qty} ${item.uom.trim()}',
                            rate: 'Rp ${formatErpCurrency(item.rate)}',
                            discount:
                                'Rp ${formatErpCurrency(item.discountAmount)}',
                            description: item.description,
                            amount: 'Rp ${formatErpCurrency(item.qty * item.rate)}',
                          ),
                        )
                        .toList(),
                    afterItems: _LoadSectionButton(
                      label: 'Lampiran',
                      icon: Icons.attach_file_rounded,
                      load: () => _loadAttachments(detail.id),
                    ),
                    footer: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _LoadSectionButton(
                          label: 'Delivery Notes',
                          icon: Icons.local_shipping_outlined,
                          load: () => _loadDeliveryNotes(detail.id),
                        ),
                        _LoadSectionButton(
                          label: 'Sales Invoices',
                          icon: Icons.receipt_long_outlined,
                          load: () => _loadInvoices(detail.id),
                        ),
                        _LoadSectionButton(
                          label: 'Aksi',
                          icon: Icons.rule_rounded,
                          load: () => _loadActions(detail),
                        ),
                        const SizedBox(height: 12),
                        erpActionButton(
                          label: 'Duplicate Sales Order',
                          icon: Icons.copy_rounded,
                          onPressed: () => widget.onDuplicate(detail),
                        ),
                        if (widget.canPrint)
                          erpActionButton(
                            label: 'Print',
                            icon: Icons.print_outlined,
                            onPressed: widget.onPrint,
                          ),
                        if (widget.canPrint)
                          erpActionButton(
                            label: 'Download PDF / Share',
                            icon: Icons.picture_as_pdf_outlined,
                            onPressed: widget.onDownload,
                          ),
                        if (widget.canEdit)
                          erpActionButton(
                            label: 'Edit Sales Order',
                            icon: Icons.edit_outlined,
                            onPressed: widget.onEdit,
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Future<Widget> _loadAttachments(String id) async {
    final appState = context.read<SalesOrderState>().appState;
    final photos = await appState.fetchDocumentAttachments(
      doctype: 'Sales Order',
      documentName: id,
    );
    if (photos.isEmpty) return const _EmptyLine('Belum ada lampiran.');
    return ErpAttachmentPhotos(
      files: photos,
      baseUrl: appState.frappeService.baseUrl,
      cookie: appState.frappeService.sessionCookieHeader,
    );
  }

  Future<Widget> _loadDeliveryNotes(String id) async {
    final notes = await context
        .read<SalesOrderState>()
        .fetchDeliveryNotesForSalesOrder(id);
    if (notes.isEmpty) return const _EmptyLine('Belum ada Delivery Note.');
    return erpWorkflowSection(
      title: 'Delivery Notes',
      children: erpRelatedDocChips(
        docIds: notes.map((note) => note.id).toList(),
        onTap: (noteId) => DeliveryNoteDetailPage.open(context, noteId),
      ),
    );
  }

  Future<Widget> _loadInvoices(String id) async {
    final invoices = await context
        .read<SalesOrderState>()
        .fetchSalesInvoicesForSalesOrder(id);
    if (invoices.isEmpty) return const _EmptyLine('Belum ada Sales Invoice.');
    return erpWorkflowSection(
      title: 'Sales Invoices',
      children: erpRelatedDocChips(
        docIds: invoices.map((invoice) => invoice.id).toList(),
        onTap: (invoiceId) => SalesInvoiceDetailPage.open(context, invoiceId),
      ),
    );
  }

  Future<Widget> _loadActions(SalesOrder detail) async {
    final sellingState = context.read<SalesOrderState>();
    final workflowActions = await sellingState
        .fetchDocumentWorkflowActions(doctype: 'Sales Order', name: detail.id)
        .catchError((_) => <String>[]);
    final canSubmit = isDocDraft(detail.docStatus)
        ? await sellingState.canSubmitDoctype('Sales Order')
        : false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ...workflowActions.map(
          (action) => erpActionButton(
            label: action,
            icon: _workflowActionIcon(action),
            filled: _isPositiveWorkflowAction(action),
            onPressed: () => widget.onWorkflow(action),
          ),
        ),
        if (workflowActions.isEmpty && canSubmit)
          erpActionButton(
            label: 'Submit Sales Order',
            icon: Icons.check_circle_outline_rounded,
            filled: true,
            onPressed: widget.onSubmit,
          ),
        if (workflowActions.isEmpty && !canSubmit)
          const _EmptyLine('No workflow actions available for this document.'),
      ],
    );
  }
}

class _EmptyLine extends StatelessWidget {
  const _EmptyLine(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(fontSize: 12, color: AppColors.slate),
    );
  }
}

class _LoadSectionButton extends StatefulWidget {
  const _LoadSectionButton({
    required this.label,
    required this.icon,
    required this.load,
  });

  final String label;
  final IconData icon;
  final Future<Widget> Function() load;

  @override
  State<_LoadSectionButton> createState() => _LoadSectionButtonState();
}

class _LoadSectionButtonState extends State<_LoadSectionButton> {
  bool _loading = false;
  Widget? _child;
  String? _error;

  Future<void> _run() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final child = await widget.load();
      if (!mounted) return;
      setState(() {
        _child = child;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_child != null) return _child!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        erpActionButton(
          label: _loading ? 'Memuat...' : widget.label,
          icon: widget.icon,
          onPressed: _loading ? null : _run,
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              _error!,
              style: const TextStyle(fontSize: 12, color: AppColors.slate),
            ),
          ),
      ],
    );
  }
}

bool _isRejectWorkflowAction(String action) {
  final value = action.toLowerCase();
  return value.contains('reject') ||
      value.contains('tolak') ||
      value.contains('return') ||
      value.contains('decline');
}

bool _isPositiveWorkflowAction(String action) {
  final value = action.toLowerCase();
  return value.contains('approve') ||
      value.contains('submit') ||
      value.contains('deliver') ||
      value.contains('bill');
}

IconData _workflowActionIcon(String action) {
  final value = action.toLowerCase();
  if (_isRejectWorkflowAction(action)) return Icons.close_rounded;
  if (value.contains('approve')) return Icons.verified_rounded;
  if (value.contains('submit')) return Icons.send_rounded;
  if (value.contains('deliver')) return Icons.local_shipping_outlined;
  if (value.contains('bill')) return Icons.receipt_long_outlined;
  return Icons.check_circle_outline_rounded;
}
