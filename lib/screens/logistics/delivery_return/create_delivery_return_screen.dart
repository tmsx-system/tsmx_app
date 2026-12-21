import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../models/delivery_return.dart';
import '../../../state/logistics/delivery_return_state.dart';
import '../../../theme/app_colors.dart';
import '../../../utils/document_edit_guard.dart';
import '../../../utils/erp_error_message.dart';
import '../../../utils/upload_limits.dart';
import '../../../widgets/erp/erp_item_autocomplete_field.dart';
import '../../selling/shared/sales_attachment_card.dart';
import '../../selling/shared/sales_ui.dart';

class CreateDeliveryReturnScreen extends StatefulWidget {
  final String? existingName;

  const CreateDeliveryReturnScreen({super.key, this.existingName});

  @override
  State<CreateDeliveryReturnScreen> createState() =>
      _CreateDeliveryReturnScreenState();
}

class _CreateDeliveryReturnScreenState extends State<CreateDeliveryReturnScreen> {
  final _formKey = GlobalKey<FormState>();
  final _rows = <_ItemRow>[];
  final _imagePicker = ImagePicker();
  final _photos = <XFile>[];

  bool _loading = true;
  bool _saving = false;
  String? _error;
  String? _series;
  List<String> _seriesOptions = const [];
  String? _company;
  String? _customer;
  String _customerName = '';
  String? _deliveryNote;
  String _workflowState = 'Draft';
  String? _alasan;
  static const _alasanOptions = [
    'Understep',
    'Overstep',
    'Bonyok',
    'Hitam',
    'Undersize',
    'Oversize',
    'Karat',
    'Kualitas',
    'Tidak Pesan',
    'Patah',
    'Memar',
    'Grenn Soft',
    'Jamur',
    'Under Gramasi',
    'bintik',
    'Pucat',
    'Luka',
    'Stok masih ada',
  ];
  int _docstatus = 0;
  DateTime _postingDate = DateTime.now();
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

  bool get _isDraft =>
      _docstatus == 0 && _workflowState.trim() == 'Draft';

  bool get _canCorrect =>
      _docstatus == 0 &&
      (_workflowState.trim() == 'Draft' ||
          _workflowState.trim() == 'Pending Admin Warehouse');

  @override
  void initState() {
    super.initState();
    _rows.add(_ItemRow());
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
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
      final state = context.read<DeliveryReturnState>();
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
        final canEditNow =
            _docstatus == 0 &&
            (canEditDraftDocument(
                  docStatus: _docstatus,
                  workflowState: _workflowState,
                ) ||
                _workflowState.trim() == 'Pending Admin Warehouse');
        if (!canEditNow) {
          throw Exception(
            'Delivery Return sudah masuk approval, tidak bisa diedit.',
          );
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

  Future<void> _applyExisting(DeliveryReturnState state, String name) async {
    final loaded = await Future.wait<Object>([
      state.fetchDetail(name),
      state.resolveMeta(),
      state.fetchAttachments(name),
    ]);
    final doc = loaded[0] as Map<String, dynamic>;
    final meta = loaded[1] as dynamic;
    final files = loaded[2] as List<Map<String, dynamic>>;
    _series = doc['naming_series']?.toString().trim() ?? _series;
    _company = doc['company']?.toString().trim() ?? _company;
    _customer = doc['customer']?.toString().trim() ?? _customer;
    _customerName = doc['customer_name']?.toString().trim() ?? _customerName;
    _deliveryNote = doc['delivery_asal']?.toString().trim() ??
        doc['delivery_note']?.toString().trim() ??
        _deliveryNote;
    final alasan = doc['alasan']?.toString().trim() ?? '';
    _alasan = alasan.isEmpty ? null : alasan;
    _workflowState = (doc['workflow_state']?.toString().trim().isNotEmpty == true)
        ? doc['workflow_state'].toString().trim()
        : 'Draft';
    _docstatus = int.tryParse(doc['docstatus']?.toString() ?? '') ?? 0;
    _existingAttachmentNames = attachmentDisplayNames(files);
    final parsed = DateTime.tryParse(doc['posting_date']?.toString() ?? '');
    if (parsed != null) {
      _postingDate = DateTime(parsed.year, parsed.month, parsed.day);
    }
    final rawItems =
        doc[meta.childTableField] ??
        doc['return_detail'] ??
        doc['items'] ??
        doc['delivery_return_detail'];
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
              uom: raw['uom']?.toString() ?? '',
              qtyDnText: _qtyText(
                _firstChildValue(raw, [meta.qtyDnField, 'qty_dn']),
              ),
              qtyTolakText: _qtyText(
                _firstChildValue(raw, ['qty_tolak', meta.qtyTolakField, 'qty']),
              ),
              dnDetail: raw['dn_detail']?.toString() ?? '',
            ),
      ]);
    if (_rows.isEmpty) _rows.add(_ItemRow());
    _editSignature = _formSignature();
  }

  String _formSignature() {
    return [
      _series ?? '',
      _company ?? '',
      _customer ?? '',
      _deliveryNote ?? '',
      _alasan ?? '',
      _postingDate.toIso8601String(),
      for (final row in _rows)
        [row.itemCode ?? '', row.qtyDn, row.qtyTolak, row.uom].join('|'),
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
    setState(
      () => _postingDate = DateTime(picked.year, picked.month, picked.day),
    );
  }

  Future<List<ErpItemOption>> _searchCustomers(String query) async {
    final rows = await context.read<DeliveryReturnState>().searchCustomers(
      query: query,
    );
    return [
      for (final row in rows)
        if ((row['name']?.toString() ?? '').isNotEmpty)
          () {
            final id = row['name'].toString();
            final name = row['customer_name']?.toString().trim() ?? '';
            if (name.isNotEmpty) _customerNames[id] = name;
            return ErpItemOption(
              id: id,
              label: name.isNotEmpty ? '$name ($id)' : id,
            );
          }(),
    ];
  }

  final _customerNames = <String, String>{};

  Future<void> _selectCustomer(String? value) async {
    setState(() {
      _customer = value;
      _customerName = value == null ? '' : (_customerNames[value] ?? '');
    });
    if (value == null || _customerName.isNotEmpty) return;
    final rows = await context.read<DeliveryReturnState>().searchCustomers(
      query: value,
    );
    if (!mounted || _customer != value) return;
    for (final row in rows) {
      if (row['name']?.toString() == value) {
        setState(() {
          _customerName = row['customer_name']?.toString().trim() ?? '';
        });
        break;
      }
    }
  }

  Future<List<ErpItemOption>> _searchDeliveryNotes(String query) async {
    final customer = _customer?.trim() ?? '';
    final company = _company?.trim() ?? '';
    if (customer.isEmpty || company.isEmpty) return const [];
    final rows = await context.read<DeliveryReturnState>().searchDeliveryNotes(
      customer: customer,
      company: company,
      postingDate: _postingDate,
      query: query,
    );
    return [
      for (final row in rows)
        if ((row['name']?.toString() ?? '').isNotEmpty)
          ErpItemOption(
            id: row['name'].toString(),
            label: () {
              final date = row['posting_date']?.toString().trim() ?? '';
              final id = row['name'].toString();
              return date.isEmpty ? id : '$id • $date';
            }(),
          ),
    ];
  }

  Future<void> _selectDeliveryNote(String? value) async {
    if (value == null || value.trim().isEmpty) {
      setState(() {
        _deliveryNote = null;
        if (_isDraft) _replaceRows(const []);
      });
      return;
    }
    final state = context.read<DeliveryReturnState>();
    try {
      final note = await state.fetchDeliveryNoteHeader(value);
      if (!mounted) return;
      final mismatch = state.deliveryNoteSelectionError(
        note: note,
        postingDate: _postingDate,
        customer: _customer?.trim() ?? '',
        company: _company?.trim() ?? '',
      );
      if (mismatch != null) {
        setState(() => _error = mismatch);
        return;
      }
      if (!_isDraft) {
        setState(() {
          _error = null;
          _deliveryNote = value;
        });
        return;
      }
      final items = await state.itemsFromDeliveryNote(value);
      if (!mounted) return;
      setState(() {
        _error = null;
        _deliveryNote = value;
        _replaceRows(items);
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${items.length} SKU berhasil diambil dari DN.'),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = captureErpError(context, error));
    }
  }

  void _replaceRows(List<DeliveryReturnItemDraft> items) {
    for (final row in _rows) {
      row.dispose();
    }
    _rows
      ..clear()
      ..addAll([
        for (final item in items) _rowFromDraft(item, qtyTolak: item.qtyTolak),
      ]);
    if (_rows.isEmpty) _rows.add(_ItemRow());
  }

  _ItemRow _rowFromDraft(
    DeliveryReturnItemDraft item, {
    double? qtyTolak,
  }) {
    final tolak = qtyTolak ?? item.qtyTolak;
    return _ItemRow(
      itemCode: item.itemCode,
      itemName: item.itemName,
      uom: item.uom,
      qtyDnText: _qtyText(item.qtyDn),
      qtyTolakText: _qtyText(tolak),
      dnDetail: item.dnDetail,
    );
  }

  Future<List<ErpItemOption>> _searchItems(String query) async {
    final rows =
        await context.read<DeliveryReturnState>().searchItems(query: query);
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

  Future<int> _uploadPhotos(DeliveryReturnState state, String name) async {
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
    if ((_customer ?? '').trim().isEmpty) {
      setState(() => _error = 'Customer wajib dipilih.');
      return;
    }
    if ((_deliveryNote ?? '').trim().isEmpty) {
      setState(() {
        _error = 'Pilih Delivery Asal terlebih dahulu.';
      });
      return;
    }
    var removedZero = 0;
    final kept = <_ItemRow>[];
    if (_canCorrect) {
      if (filled.isEmpty) {
        setState(() => _error = 'Return Detail tidak boleh kosong.');
        return;
      }
      for (final row in filled) {
        final name = row.itemName.trim().isNotEmpty
            ? row.itemName.trim()
            : (row.itemCode ?? 'Item');
        if (row.qtyTolak < 0) {
          setState(() => _error = 'Qty Tolak tidak boleh negatif: $name');
          return;
        }
        if (row.qtyTolak > row.qtyDn) {
          setState(
            () => _error =
                'Qty Tolak melebihi Qty DN pada $name. '
                'Qty DN: ${_qtyText(row.qtyDn)}, Qty Tolak: ${_qtyText(row.qtyTolak)}',
          );
          return;
        }
        if (row.qtyTolak > 0) {
          kept.add(row);
        } else {
          removedZero++;
        }
      }
      if (kept.isEmpty) {
        setState(
          () => _error = 'Minimal satu SKU harus memiliki Qty Tolak lebih dari 0.',
        );
        return;
      }
    } else if (filled.isEmpty) {
      setState(() => _error = 'Tambahkan minimal satu item.');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final state = context.read<DeliveryReturnState>();
      final note = await state.fetchDeliveryNoteHeader(_deliveryNote!.trim());
      if (!mounted) return;
      final mismatch = state.deliveryNoteSelectionError(
        note: note,
        postingDate: _postingDate,
        customer: _customer!.trim(),
        company: _company!.trim(),
      );
      if (mismatch != null) {
        setState(() => _error = mismatch);
        return;
      }
      final draft = DeliveryReturnDraft(
        namingSeries: _series,
        postingDate: _postingDate,
        company: _company!.trim(),
        customer: _customer!.trim(),
        customerName: _customerName,
        deliveryNote: _deliveryNote?.trim() ?? '',
        alasan: _alasan ?? '',
        items: [
          for (final row in (_canCorrect ? kept : filled))
            DeliveryReturnItemDraft(
              itemCode: row.itemCode!,
              itemName: row.itemName,
              qtyDn: row.qtyDn,
              qtyTolak: row.qtyTolak,
              uom: row.uom,
              dnDetail: row.dnDetail,
            ),
        ],
      );
      final existing = _documentName;
      final canEditNow =
          _docstatus == 0 &&
          (canEditDraftDocument(
                docStatus: _docstatus,
                workflowState: _workflowState,
              ) ||
              _workflowState.trim() == 'Pending Admin Warehouse');
      if (existing != null && !canEditNow) {
        throw Exception(
          'Delivery Return sudah masuk approval, tidak bisa diedit.',
        );
      }
      final unchanged = existing != null && _editSignature == _formSignature();
      if (unchanged && _photos.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Tidak ada perubahan. Delivery Return tidak di-update.',
            ),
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
                ? 'Delivery Return $savedName berhasil $savedLabel, tetapi $failedUploads foto gagal diunggah.'
                : removedZero > 0
                ? 'Delivery Return $savedName berhasil $savedLabel. $removedZero SKU tanpa Qty Tolak dihapus.'
                : 'Delivery Return $savedName berhasil $savedLabel.',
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
    final state = context.watch<DeliveryReturnState>();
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
          _isEdit ? 'Edit Delivery Return' : 'Buat Delivery Return',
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
                        onSelected: (value) => setState(() => _company = value),
                        validator: (value) =>
                            value == null || value.trim().isEmpty
                                ? 'Company wajib'
                                : null,
                      ),
                      const SizedBox(height: 14),
                      ErpItemAutocompleteField(
                        key: ValueKey('customer-${_customer ?? ''}'),
                        label: 'Customer *',
                        selectedId: _customer,
                        decoration: _decoration('Customer *'),
                        options: [
                          if ((_customer ?? '').isNotEmpty)
                            ErpItemOption(
                              id: _customer!,
                              label: _customer!,
                            ),
                        ],
                        onSearch: _searchCustomers,
                        onSelected: (value) => _selectCustomer(value),
                        validator: (value) =>
                            value == null || value.trim().isEmpty
                                ? 'Customer wajib'
                                : null,
                      ),
                      if (_customerName.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        InputDecorator(
                          decoration: _decoration('Customer Name'),
                          child: Text(
                            _customerName,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),
                      ErpItemAutocompleteField(
                        key: ValueKey(
                          'dn-${_company ?? ''}-${_customer ?? ''}-'
                          '${DateFormat('yyyy-MM-dd').format(_postingDate)}-'
                          '${_deliveryNote ?? ''}',
                        ),
                        label: 'Delivery Asal *',
                        selectedId: _deliveryNote,
                        decoration: _decoration(
                          'Delivery Asal *',
                          hint: (_customer ?? '').trim().isEmpty ||
                                  (_company ?? '').trim().isEmpty
                              ? 'Isi Posting Date dan Customer sebelum memilih Delivery Asal.'
                              : 'DN submitted, tanggal sama, customer sama, bukan return',
                        ),
                        options: [
                          if ((_deliveryNote ?? '').isNotEmpty)
                            ErpItemOption(
                              id: _deliveryNote!,
                              label: _deliveryNote!,
                            ),
                        ],
                        onSearch: (_customer ?? '').trim().isEmpty ||
                                (_company ?? '').trim().isEmpty
                            ? null
                            : _searchDeliveryNotes,
                        onSelected: (value) => _selectDeliveryNote(value),
                        validator: (value) =>
                            value == null || value.trim().isEmpty
                                ? 'Delivery Asal wajib'
                                : null,
                      ),
                      const SizedBox(height: 14),
                      ErpItemAutocompleteField(
                        label: 'Alasan',
                        selectedId: (_alasan ?? '').isEmpty ? null : _alasan,
                        decoration: _decoration(
                          'Alasan',
                          hint: 'Cari alasan',
                        ),
                        options: [
                          for (final option in {
                            ..._alasanOptions,
                            if ((_alasan ?? '').isNotEmpty) _alasan!,
                          })
                            ErpItemOption(id: option, label: option),
                        ],
                        onSelected: (value) => setState(() => _alasan = value),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _section(
                    title: 'Return Detail',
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
          LayoutBuilder(
            builder: (context, constraints) {
              final narrow = constraints.maxWidth < 340;
              final qtyDnField = InputDecorator(
                decoration: _decoration('Qty DN'),
                child: Text(
                  row.qtyDnCtrl.text.trim().isEmpty
                      ? '0'
                      : row.qtyDnCtrl.text.trim(),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              );
              final qtyTolakField = TextFormField(
                controller: row.qtyTolakCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: _decoration('Qty Tolak *'),
                validator: (value) {
                  if ((row.itemCode ?? '').isEmpty) return null;
                  final qty = double.tryParse(value?.trim() ?? '');
                  if (qty == null) return 'Qty Tolak tidak valid';
                  if (qty < 0) return 'Qty Tolak tidak boleh negatif';
                  return null;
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
                    qtyDnField,
                    const SizedBox(height: 12),
                    qtyTolakField,
                    const SizedBox(height: 12),
                    uomField,
                  ],
                );
              }
              return Column(
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: qtyDnField),
                      const SizedBox(width: 10),
                      Expanded(child: qtyTolakField),
                    ],
                  ),
                  const SizedBox(height: 12),
                  uomField,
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
  String uom;
  String dnDetail;
  final TextEditingController qtyDnCtrl;
  final TextEditingController qtyTolakCtrl;

  _ItemRow({
    this.itemCode,
    this.itemName = '',
    this.uom = '',
    this.dnDetail = '',
    String qtyDnText = '0',
    String qtyTolakText = '0',
  }) : qtyDnCtrl = TextEditingController(text: qtyDnText),
       qtyTolakCtrl = TextEditingController(text: qtyTolakText);

  double get qtyDn => double.tryParse(qtyDnCtrl.text.trim()) ?? 0;
  double get qtyTolak => double.tryParse(qtyTolakCtrl.text.trim()) ?? 0;

  void dispose() {
    qtyDnCtrl.dispose();
    qtyTolakCtrl.dispose();
  }
}

Object? _firstChildValue(Map raw, List<String> keys) {
  for (final key in keys) {
    if (!raw.containsKey(key)) continue;
    final value = raw[key];
    if (value == null) continue;
    if (value.toString().trim().isEmpty) continue;
    return value;
  }
  return null;
}

String _qtyText(Object? raw) {
  final qty = double.tryParse(raw?.toString() ?? '') ?? 0;
  return qty == qty.roundToDouble() ? qty.toInt().toString() : qty.toString();
}
