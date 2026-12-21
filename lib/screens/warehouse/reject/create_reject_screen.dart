import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../models/reject.dart';
import '../../../state/selling/reject_state.dart';
import '../../../theme/app_colors.dart';
import '../../../utils/document_edit_guard.dart';
import '../../../utils/erp_error_message.dart';
import '../../../utils/upload_limits.dart';
import '../../../widgets/erp/erp_item_autocomplete_field.dart';
import '../../selling/shared/sales_attachment_card.dart';
import '../../selling/shared/sales_ui.dart';
import '../transaction/stock/stock_entry/stock_entry_detail_screen.dart';

class CreateRejectScreen extends StatefulWidget {
  final String? existingName;

  const CreateRejectScreen({super.key, this.existingName});

  @override
  State<CreateRejectScreen> createState() =>
      _CreateRejectScreenState();
}

class _CreateRejectScreenState extends State<CreateRejectScreen> {
  final _formKey = GlobalKey<FormState>();
  final _keteranganCtrl = TextEditingController();
  final _rows = <_ItemRow>[];
  final _imagePicker = ImagePicker();
  final _photos = <XFile>[];

  bool _loading = true;
  bool _saving = false;
  String? _error;
  String? _series;
  List<String> _seriesOptions = const [];
  String? _company;
  DateTime _postingDate = DateTime.now();
  String? _stockEntry;
  String _workflowState = 'Draft';
  int _docstatus = 0;
  String? _savedName;
  final _itemMeta = <String, ({String name, String uom})>{};
  List<String> _existingAttachmentNames = const [];
  String? _editSignature;

  bool get _isEdit =>
      (widget.existingName ?? '').trim().isNotEmpty ||
      (_savedName ?? '').trim().isNotEmpty;

  String? get _documentName {
    final existing = widget.existingName?.trim() ?? '';
    if (existing.isNotEmpty) return existing;
    final saved = _savedName?.trim() ?? '';
    return saved.isEmpty ? null : saved;
  }

  @override
  void initState() {
    super.initState();
    _rows.add(_ItemRow());
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _keteranganCtrl.dispose();
    for (final row in _rows) {
      row.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final state = context.read<RejectState>();
      final companies = state.sellingCompanies;
      _company ??= state.preferredCompany(companies) ??
          (companies.isNotEmpty ? companies.first : null);

      // Meta + naming series in parallel (create/edit bootstrap).
      final boot = await Future.wait<Object?>([
        state.resolveMeta().then<Object?>((_) => null).catchError((_) => null),
        state.fetchNamingSeries().then<Object?>((v) => v).catchError((_) => null),
      ]);
      final series = boot[1];
      if (series is List<String>) {
        _seriesOptions = series;
        _series ??= _seriesOptions.isNotEmpty ? _seriesOptions.first : null;
      } else {
        _seriesOptions = const [];
      }

      if (_documentName != null) {
        await _applyExisting(state, _documentName!);
        if (!canEditDraftDocument(
          docStatus: _docstatus,
          workflowState: _workflowState,
        )) {
          throw Exception('Reject sudah masuk approval, tidak bisa diedit.');
        }
      }
    } catch (error) {
      if (mounted) {
        setState(() => _error = captureErpError(context, error));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _applyExisting(RejectState state, String name) async {
    final loaded = await Future.wait<Object>([
      state.fetchDetail(name),
      state.fetchAttachments(name),
    ]);
    final doc = loaded[0] as Map<String, dynamic>;
    final files = loaded[1] as List<Map<String, dynamic>>;
    _series = doc['naming_series']?.toString().trim() ?? _series;
    _company = doc['company']?.toString().trim() ?? _company;
    _stockEntry = doc['stock_entry']?.toString().trim();
    _workflowState = (doc['workflow_state']?.toString().trim().isNotEmpty == true)
        ? doc['workflow_state'].toString().trim()
        : 'Draft';
    _docstatus = int.tryParse(doc['docstatus']?.toString() ?? '') ?? 0;
    _keteranganCtrl.text = doc['keterangan']?.toString() ?? '';
    _existingAttachmentNames = attachmentDisplayNames(files);
    final parsed = DateTime.tryParse(doc['posting_date']?.toString() ?? '');
    if (parsed != null) {
      _postingDate = DateTime(parsed.year, parsed.month, parsed.day);
    }
    final rawItems =
        doc['reject_item'] ?? doc['items'] ?? doc['reject_items'];
    for (final row in _rows) {
      row.dispose();
    }
    _rows
      ..clear()
      ..addAll([
        if (rawItems is List)
          for (final raw in rawItems.whereType<Map>())
            _ItemRow(
              itemCode: raw['item_code']?.toString(),
              itemName: raw['item_name']?.toString() ?? '',
              sourceWarehouse: raw['source_warehouse']?.toString() ??
                  raw['s_warehouse']?.toString() ??
                  raw['warehouse']?.toString(),
              uom: raw['uom']?.toString() ?? '',
              qtyText: () {
                final qty = double.tryParse(raw['qty']?.toString() ?? '') ?? 1;
                return qty == qty.roundToDouble()
                    ? qty.toInt().toString()
                    : qty.toString();
              }(),
            ),
      ]);
    if (_rows.isEmpty) _rows.add(_ItemRow());
    _editSignature = _formSignature();
  }

  String _formSignature() {
    return [
      _series ?? '',
      _company ?? '',
      _keteranganCtrl.text.trim(),
      _postingDate.toIso8601String(),
      for (final row in _rows)
        [
          row.itemCode ?? '',
          row.sourceWarehouse ?? '',
          row.qty,
          row.uom,
        ].join('|'),
    ].join('||');
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _postingDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked == null || !mounted) return;
    setState(() => _postingDate = picked);
  }

  Future<List<ErpItemOption>> _searchItems(String query) async {
    final rows =
        await context.read<RejectState>().searchItems(query: query);
    for (final row in rows) {
      final id = row['name']?.toString().trim() ?? '';
      if (id.isEmpty) continue;
      _itemMeta[id] = (
        name: row['item_name']?.toString() ?? '',
        uom: row['stock_uom']?.toString() ?? '',
      );
    }
    return [
      for (final row in rows)
        if ((row['name']?.toString() ?? '').isNotEmpty)
          ErpItemOption(
            id: row['name'].toString(),
            label: (row['item_name']?.toString().trim().isNotEmpty == true)
                ? '${row['item_name']} (${row['name']})'
                : row['name'].toString(),
          ),
    ];
  }

  Future<List<ErpItemOption>> _searchWarehouses(String query) async {
    final rows = await context.read<RejectState>().searchWarehouses(
      query: query,
      company: _company,
    );
    return [
      for (final row in rows)
        if ((row['name']?.toString() ?? '').isNotEmpty)
          ErpItemOption(
            id: row['name'].toString(),
            label: (row['warehouse_name']?.toString().trim().isNotEmpty == true)
                ? '${row['warehouse_name']} (${row['name']})'
                : row['name'].toString(),
          ),
    ];
  }

  Future<void> _pickCamera() async {
    final photo = await _imagePicker.pickImage(source: ImageSource.camera);
    if (photo == null || !mounted) return;
    final allowed = await UploadLimits.keepAllowed(context, [photo]);
    if (allowed.isEmpty || !mounted) return;
    setState(() => _photos.add(allowed.first));
  }

  Future<void> _pickGallery() async {
    final photos = await _imagePicker.pickMultiImage();
    if (photos.isEmpty || !mounted) return;
    final allowed = await UploadLimits.keepAllowed(context, photos);
    if (allowed.isEmpty || !mounted) return;
    setState(() => _photos.addAll(allowed));
  }

  Future<int> _uploadPhotos(RejectState state, String name) async {
    var failed = 0;
    for (final photo in List<XFile>.of(_photos)) {
      try {
        await state.uploadAttachment(name, photo.path);
        if (!mounted) return failed;
        setState(() {
          _photos.remove(photo);
          _existingAttachmentNames = [..._existingAttachmentNames, photo.name];
        });
      } catch (_) {
        failed++;
      }
    }
    return failed;
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    final filled = _rows
        .where((row) => (row.itemCode ?? '').trim().isNotEmpty)
        .toList();
    if ((_company ?? '').trim().isEmpty) {
      setState(() => _error = 'Company wajib dipilih.');
      return;
    }
    if (filled.isEmpty) {
      setState(() => _error = 'Tambahkan minimal satu item.');
      return;
    }
    for (var i = 0; i < filled.length; i++) {
      final row = filled[i];
      if ((row.sourceWarehouse ?? '').trim().isEmpty) {
        setState(() => _error = 'Item ${i + 1}: Source Warehouse wajib.');
        return;
      }
      if (row.qty <= 0) {
        setState(() => _error = 'Item ${i + 1}: Qty harus lebih dari 0.');
        return;
      }
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final draft = RejectDraft(
        namingSeries: _series,
        postingDate: _postingDate,
        company: _company!.trim(),
        keterangan: _keteranganCtrl.text,
        items: [
          for (final row in filled)
            RejectItemDraft(
              itemCode: row.itemCode!,
              itemName: row.itemName,
              sourceWarehouse: row.sourceWarehouse!,
              qty: row.qty,
              uom: row.uom,
            ),
        ],
      );
      final state = context.read<RejectState>();
      final existing = _documentName;
      if (existing != null &&
          !canEditDraftDocument(
            docStatus: _docstatus,
            workflowState: _workflowState,
          )) {
        throw Exception('Reject sudah masuk approval, tidak bisa diedit.');
      }
      final unchanged = existing != null && _editSignature == _formSignature();
      if (unchanged && _photos.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Tidak ada perubahan. Reject tidak di-update.'),
          ),
        );
        Navigator.pop(context, false);
        return;
      }
      final String savedName;
      final bool createdNew;
      if (existing != null) {
        if (!unchanged) await state.update(existing, draft);
        savedName = existing;
        createdNew = false;
      } else {
        final created = await state.create(draft);
        final name = created['name']?.toString().trim() ?? '';
        if (name.isEmpty) {
          throw Exception('ERP tidak mengembalikan nomor dokumen.');
        }
        savedName = name;
        createdNew = true;
        if (!mounted) return;
        setState(() => _savedName = name);
      }
      final failedUploads = await _uploadPhotos(state, savedName);
      if (!mounted) return;
      final savedLabel = createdNew ? 'dibuat' : 'diperbarui';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            failedUploads > 0
                ? 'Reject $savedName berhasil $savedLabel, tetapi $failedUploads foto gagal diunggah.'
                : 'Reject $savedName berhasil $savedLabel.',
          ),
          backgroundColor: failedUploads > 0
              ? AppColors.warning
              : AppColors.primary,
        ),
      );
      Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = captureErpError(context, error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }


  InputDecoration _decoration(String label, {String? hint, Widget? suffix}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      floatingLabelBehavior: FloatingLabelBehavior.auto,
      filled: true,
      fillColor: AppColors.background,
      isDense: true,
      suffixIcon: suffix,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.4),
      ),
      contentPadding: const EdgeInsets.fromLTRB(14, 16, 14, 14),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<RejectState>();
    final companies = state.sellingCompanies;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Scaffold(
      backgroundColor: AppColors.background,
      resizeToAvoidBottomInset: true,
      appBar: AppBar(
        backgroundColor: AppColors.white,
        foregroundColor: AppColors.primary,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Text(
          _isEdit ? 'Edit Reject' : 'Buat Reject',
          style: const TextStyle(fontWeight: FontWeight.w900),
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Form(
              key: _formKey,
              child: ListView(
                padding: SalesUi.compactScreenPaddingOf(context).copyWith(
                  bottom: 24 + bottomInset,
                ),
                children: [
                  _section(
                    title: 'Informasi Dokumen',
                    children: [
                      if (_seriesOptions.isNotEmpty) ...[
                        DropdownButtonFormField<String>(
                          key: ValueKey('series-${_series ?? 'none'}'),
                          initialValue: _seriesOptions.contains(_series)
                              ? _series
                              : null,
                          isExpanded: true,
                          decoration: _decoration('Series'),
                          items: [
                            for (final series in _seriesOptions)
                              DropdownMenuItem(
                                value: series,
                                child: Text(
                                  series,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                          ],
                          onChanged: (value) =>
                              setState(() => _series = value),
                        ),
                        const SizedBox(height: 14),
                      ],
                      InkWell(
                        onTap: _pickDate,
                        borderRadius: BorderRadius.circular(14),
                        child: InputDecorator(
                          decoration: _decoration(
                            'Posting Date *',
                            suffix: const Icon(
                              Icons.calendar_today_rounded,
                              size: 18,
                              color: AppColors.slate,
                            ),
                          ),
                          child: Text(
                            DateFormat('dd-MM-yyyy').format(_postingDate),
                            style: const TextStyle(
                              color: AppColors.navy,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      ErpItemAutocompleteField(
                        label: 'Company *',
                        selectedId: companies.contains(_company)
                            ? _company
                            : null,
                        decoration: _decoration('Company *'),
                        options: [
                          for (final company in companies)
                            ErpItemOption(id: company, label: company),
                        ],
                        onSelected: (value) => setState(() {
                          _company = value;
                          for (final row in _rows) {
                            row.sourceWarehouse = null;
                          }
                        }),
                        validator: (value) =>
                            value == null || value.trim().isEmpty
                                ? 'Company wajib'
                                : null,
                      ),
                      if ((_stockEntry ?? '').isNotEmpty) ...[
                        const SizedBox(height: 14),
                        InputDecorator(
                          decoration: _decoration('Stock Entry'),
                          child: Text(
                            _stockEntry!,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                      if (_documentName != null &&
                          _workflowState.trim() == 'Approved' &&
                          _docstatus == 1) ...[
                        const SizedBox(height: 14),
                        RejectWarehouseActions(
                          rejectName: _documentName!,
                          workflowState: _workflowState,
                          docstatus: _docstatus,
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 12),
                  _section(
                    title: 'Reject Item',
                    children: [
                      for (var i = 0; i < _rows.length; i++) ...[
                        _itemCard(i),
                        const SizedBox(height: 12),
                      ],
                      OutlinedButton.icon(
                        onPressed: () => setState(() => _rows.add(_ItemRow())),
                        icon: const Icon(Icons.add_rounded),
                        label: const Text('Add Row'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SalesAttachmentCard(
                    title: 'Attachment',
                    existingNames: _existingAttachmentNames,
                    photos: _photos,
                    onCamera: _saving ? null : _pickCamera,
                    onGallery: _saving ? null : _pickGallery,
                    onRemove: (index) => setState(() => _photos.removeAt(index)),
                  ),
                  const SizedBox(height: 12),
                  _section(
                    title: 'Keterangan',
                    children: [
                      TextFormField(
                        controller: _keteranganCtrl,
                        minLines: 2,
                        maxLines: 4,
                        decoration: _decoration(
                          'Keterangan',
                          hint: 'Catatan (opsional)',
                        ),
                      ),
                    ],
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF1F2),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFFECACA)),
                      ),
                      child: Text(
                        _error!,
                        style: const TextStyle(
                          color: AppColors.danger,
                          fontWeight: FontWeight.w700,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _saving ? null : _save,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      minimumSize: const Size.fromHeight(50),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: Text(
                      _saving
                          ? 'Menyimpan...'
                          : (_isEdit ? 'Update' : 'Simpan'),
                      style: const TextStyle(fontWeight: FontWeight.w900),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _section({
    required String title,
    required List<Widget> children,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: AppColors.navy,
              fontWeight: FontWeight.w900,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    );
  }


  Widget _itemCard(int index) {
    final row = _rows[index];
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                'Item ${index + 1}',
                style: const TextStyle(
                  color: AppColors.navy,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const Spacer(),
              if (_rows.length > 1)
                IconButton(
                  tooltip: 'Hapus baris',
                  visualDensity: VisualDensity.compact,
                  onPressed: () {
                    setState(() {
                      _rows.removeAt(index).dispose();
                    });
                  },
                  icon: const Icon(Icons.delete_outline_rounded),
                ),
            ],
          ),
          const SizedBox(height: 4),
          ErpItemAutocompleteField(
            key: ValueKey('item-$index-${row.itemCode ?? ''}'),
            label: 'Item Code *',
            selectedId: row.itemCode,
            decoration: _decoration('Item Code *'),
            options: [
              if ((row.itemCode ?? '').isNotEmpty)
                ErpItemOption(
                  id: row.itemCode!,
                  label: row.itemName.isEmpty
                      ? row.itemCode!
                      : '${row.itemName} (${row.itemCode})',
                ),
            ],
            onSearch: _searchItems,
            onSelected: (value) async {
              if (value == null) {
                setState(() {
                  row.itemCode = null;
                  row.itemName = '';
                  row.uom = '';
                });
                return;
              }
              if (!_itemMeta.containsKey(value)) {
                await _searchItems(value);
              }
              final meta = _itemMeta[value];
              setState(() {
                row.itemCode = value;
                row.itemName = meta?.name ?? '';
                row.uom = meta?.uom ?? row.uom;
              });
            },
          ),
          if (row.itemName.isNotEmpty) ...[
            const SizedBox(height: 12),
            InputDecorator(
              decoration: _decoration('Item Name'),
              child: Text(
                row.itemName,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ],
          const SizedBox(height: 12),
          ErpItemAutocompleteField(
            key: ValueKey('wh-$index-${row.sourceWarehouse ?? ''}'),
            label: 'Source Warehouse *',
            selectedId: row.sourceWarehouse,
            decoration: _decoration('Source Warehouse *'),
            options: [
              if ((row.sourceWarehouse ?? '').isNotEmpty)
                ErpItemOption(
                  id: row.sourceWarehouse!,
                  label: row.sourceWarehouse!,
                ),
            ],
            onSearch: _searchWarehouses,
            onSelected: (value) =>
                setState(() => row.sourceWarehouse = value),
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final narrow = constraints.maxWidth < 340;
              final qtyField = TextFormField(
                controller: row.qtyCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: _decoration('Qty *'),
                validator: (value) {
                  if ((row.itemCode ?? '').isEmpty) return null;
                  final qty = double.tryParse(value?.trim() ?? '');
                  return qty == null || qty <= 0 ? 'Qty > 0' : null;
                },
              );
              final uomField = InputDecorator(
                decoration: _decoration('UOM'),
                child: Text(
                  row.uom.isEmpty ? '-' : row.uom,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              );
              if (narrow) {
                return Column(
                  children: [
                    qtyField,
                    const SizedBox(height: 12),
                    uomField,
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: qtyField),
                  const SizedBox(width: 10),
                  Expanded(child: uomField),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _ItemRow {
  String? itemCode;
  String itemName;
  String? sourceWarehouse;
  String uom;
  final TextEditingController qtyCtrl;

  _ItemRow({
    this.itemCode,
    this.itemName = '',
    this.sourceWarehouse,
    this.uom = '',
    String qtyText = '1',
  }) : qtyCtrl = TextEditingController(text: qtyText);

  double get qty => double.tryParse(qtyCtrl.text.trim()) ?? 0;

  void dispose() => qtyCtrl.dispose();
}

class RejectWarehouseActions extends StatefulWidget {
  final String rejectName;
  final String workflowState;
  final int docstatus;

  const RejectWarehouseActions({
    super.key,
    required this.rejectName,
    required this.workflowState,
    required this.docstatus,
  });

  @override
  State<RejectWarehouseActions> createState() => _RejectWarehouseActionsState();
}

class _RejectWarehouseActionsState extends State<RejectWarehouseActions> {
  bool _loading = true;
  bool _busy = false;
  bool _canCreate = false;
  bool _canWrite = false;
  String? _error;
  RejectStockEntryStatus? _status;

  bool get _visible =>
      widget.workflowState.trim() == 'Approved' && widget.docstatus == 1;

  @override
  void initState() {
    super.initState();
    if (_visible) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _load());
    } else {
      _loading = false;
    }
  }

  Future<void> _load() async {
    final state = context.read<RejectState>();
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      var canCreate = false;
      var canWrite = false;
      try {
        canCreate = await state.canCreateStockEntry();
      } catch (_) {}
      try {
        canWrite = await state.canWriteStockEntry();
      } catch (_) {}
      final status = await state.fetchStockEntryStatus(widget.rejectName);
      if (!mounted) return;
      setState(() {
        _canCreate = canCreate;
        _canWrite = canWrite;
        _status = status;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = captureErpError(context, error));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openStockEntry(String name) {
    return Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => StockEntryDetailScreen(stockEntryId: name),
      ),
    );
  }

  Future<void> _sync(String stockEntry) async {
    setState(() => _busy = true);
    try {
      final result = await context.read<RejectState>().syncRejectPhotos(
        rejectName: widget.rejectName,
        stockEntryName: stockEntry,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Sync berhasil. ${result.copied} lampiran disalin, ${result.skipped} dilewati.',
          ),
        ),
      );
      await _load();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(captureErpError(context, error))),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _create() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Create Stock Entry'),
        content: Text(
          'Buat Stock Entry Material Issue untuk Reject ${widget.rejectName}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Buat'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final state = context.read<RejectState>();
    setState(() => _busy = true);
    try {
      final current = await state.fetchStockEntryStatus(widget.rejectName);
      if (!mounted) return;
      final existing = current.stockEntry;
      if (existing != null) {
        setState(() => _status = current);
        await _openStockEntry(existing);
        return;
      }
      final created = await state.createRejectStockEntry(widget.rejectName);
      var copied = 0;
      var synced = false;
      try {
        final sync = await state.syncRejectPhotos(
          rejectName: widget.rejectName,
          stockEntryName: created,
        );
        copied = sync.copied;
        synced = true;
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _status = RejectStockEntryStatus(stockEntry: created, docstatus: 0);
      });
      if (synced) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Stock Entry berhasil dibuat. $copied foto disalin.',
            ),
          ),
        );
      } else {
        await showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Stock Entry Dibuat'),
            content: Text(
              'Stock Entry $created sudah dibuat, tetapi sinkronisasi foto gagal. '
              'Jangan membuat Stock Entry lagi. Gunakan Sync Foto setelah error diperbaiki.',
            ),
            actions: [
              FilledButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('OK'),
              ),
            ],
          ),
        );
      }
      if (!mounted) return;
      await _openStockEntry(created);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(captureErpError(context, error))),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_visible) return const SizedBox.shrink();
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: LinearProgressIndicator(),
      );
    }
    final linked = _status?.stockEntry;
    final submitted = _status?.docstatus == 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_error != null)
          _banner(
            'Tidak dapat membaca status Stock Entry.',
            AppColors.warning,
          )
        else if (linked != null)
          _banner(
            submitted ? 'Barang Sudah Keluar' : 'Stock Entry masih Draft',
            submitted ? AppColors.primary : AppColors.warning,
          ),
        if (linked != null) ...[
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _busy ? null : () => _openStockEntry(linked),
            icon: const Icon(Icons.open_in_new_rounded),
            label: const Text('Open Stock Entry'),
          ),
          if (_canWrite) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _busy ? null : () => _sync(linked),
              icon: const Icon(Icons.photo_library_outlined),
              label: Text(_busy ? 'Menyalin foto...' : 'Sync Foto'),
            ),
          ],
        ] else if (_canCreate) ...[
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: _busy ? null : _create,
            icon: const Icon(Icons.add_rounded),
            label: Text(_busy ? 'Membuat Stock Entry...' : 'Create Stock Entry'),
          ),
        ],
      ],
    );
  }

  Widget _banner(String message, Color color) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        message,
        style: TextStyle(color: color, fontWeight: FontWeight.w700),
      ),
    );
  }
}
