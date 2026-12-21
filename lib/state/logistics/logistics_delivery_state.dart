import 'dart:async';

import '../../models/delivery_note.dart';
import '../../services/frappe_service.dart';
import '../app_state_proxy_notifier.dart';
import 'logistics_delivery_note_query_mixin.dart';

class LogisticsDeliveryState extends AppStateProxyNotifier
    with LogisticsDeliveryNoteQueryMixin {
  LogisticsDeliveryState({required super.appState}) {
    startWatchingAppState();
  }

  List<DeliveryNote> _deliveryNotes = const [];
  bool _isDeliveryNotesLoading = false;
  bool _isMoreDeliveryNotesLoading = false;
  bool _hasMoreDeliveryNotes = true;
  String? _deliveryNotesError;
  String _deliveryNoteSearch = '';
  String? _deliveryNoteStatus;
  static const _documentStatusFieldName = 'custom_status_dokumen';
  static const _defaultDocumentStatusOptions = [
    'Pending SPG',
    'Faktur Hilang',
    'Pending Driver',
    'Dokumen Tidak Lengkap',
    'Selisih Harga',
    'Surat Jalan Hanya Sementara',
    'Kurang RN',
    'RN Tidak Sesuai / Salah',
    'Selesai',
  ];
  String _companyFilter = '';
  bool _companyInitialized = false;
  String _customerFilter = '';
  String _customerLabel = '';
  String _documentStatusFilter = '';
  String _documentStatusField = _documentStatusFieldName;
  List<String> _documentStatusOptions = _defaultDocumentStatusOptions;
  int _deliveryNoteQueryVersion = 0;
  Future<void>? _deliveryNotesFetchInFlight;

  @override
  List<Object?> get watchFields => [
    appState.isAuthenticated,
    appState.isSampleMode,
    appState.mobileAccess,
    appState.sellingPeriodYear,
    appState.sellingPeriodMonth,
    appState.sellingCompanyFilter,
    appState.sellingCustomerTypeFilter,
    appState.currentSalesPerson,
    appState.selectedSiteBaseUrl,
    appState.currentUser,
    appState.sellingListEpoch,
  ];

  List<DeliveryNote> get deliveryNotes => _deliveryNotes;
  bool get isDeliveryNotesLoading => _isDeliveryNotesLoading;
  bool get isMoreDeliveryNotesLoading => _isMoreDeliveryNotesLoading;
  bool get hasMoreDeliveryNotes => _hasMoreDeliveryNotes;
  String? get deliveryNotesError => _deliveryNotesError;
  String get documentStatusFilter => _documentStatusFilter;
  String get companyFilter => _companyFilter;
  String get customerFilter => _customerFilter;
  String get customerLabel => _customerLabel;
  List<String> get companies => appState.sellingCompanies;
  List<String> get documentStatusOptions => _documentStatusOptions;
  FrappeService get frappeService => appState.frappeService;

  @override
  void handleWatchedFieldsChanged(List<Object?> previous, List<Object?> next) {
    if (didAuthScopeChange(
      previous,
      next,
      authIndex: 0,
      siteIndex: 9,
      userIndex: 10,
    )) {
      _resetLocalDeliveryNotes();
      return;
    }
    if (previous.length > 10 && previous[10] != next[10]) {
      unawaited(refreshDeliveryNotes());
    }
  }

  void _resetLocalDeliveryNotes() {
    _deliveryNotes = const [];
    _isDeliveryNotesLoading = false;
    _isMoreDeliveryNotesLoading = false;
    _hasMoreDeliveryNotes = true;
    _deliveryNotesError = null;
    _documentStatusField = _documentStatusFieldName;
    _documentStatusOptions = _defaultDocumentStatusOptions;
    _documentStatusFilter = '';
    _companyFilter = '';
    _companyInitialized = false;
    _customerFilter = '';
    _customerLabel = '';
    _deliveryNoteQueryVersion++;
    _deliveryNotesFetchInFlight = null;
  }

  Future<void> refreshDeliveryNotes() {
    final inFlight = _deliveryNotesFetchInFlight;
    if (inFlight != null) return inFlight;
    final request = _fetchDeliveryNotes();
    _deliveryNotesFetchInFlight = request;
    return request.whenComplete(() {
      if (identical(_deliveryNotesFetchInFlight, request)) {
        _deliveryNotesFetchInFlight = null;
      }
    });
  }

  Future<void> loadMoreDeliveryNotes() async {
    if (_isDeliveryNotesLoading ||
        _isMoreDeliveryNotesLoading ||
        !_hasMoreDeliveryNotes) {
      return;
    }

    _isMoreDeliveryNotesLoading = true;
    final version = _deliveryNoteQueryVersion;
    notifyListeners();

    try {
      final page = await fetchDeliveryNotePage(
        limitStart: _deliveryNotes.length,
        search: _deliveryNoteSearch,
        status: _deliveryNoteStatus,
        documentStatusField: _documentStatusField,
        documentStatus: _documentStatusFilter,
        company: _companyFilter,
        customer: _customerFilter,
      );
      if (version != _deliveryNoteQueryVersion) return;
      final ids = _deliveryNotes.map((note) => note.id).toSet();
      _deliveryNotes = [
        ..._deliveryNotes,
        ...page.where((note) => ids.add(note.id)),
      ];
      _hasMoreDeliveryNotes =
          page.length >= LogisticsDeliveryNoteQueryMixin.documentPageSize;
      _deliveryNotesError = null;
    } catch (error) {
      if (version != _deliveryNoteQueryVersion) return;
      _deliveryNotesError = error.toString();
    } finally {
      if (version == _deliveryNoteQueryVersion) {
        _isMoreDeliveryNotesLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> setDeliveryNoteQuery({String? search, String? status}) async {
    final nextSearch = search?.trim() ?? _deliveryNoteSearch;
    final nextStatus = status;
    if (_deliveryNoteSearch == nextSearch &&
        _deliveryNoteStatus == nextStatus) {
      return;
    }
    _deliveryNoteSearch = nextSearch;
    _deliveryNoteStatus = nextStatus;
    _deliveryNotesFetchInFlight = null;
    await refreshDeliveryNotes();
  }

  Future<void> setCompanyFilter(String value) async {
    final next = value.trim();
    _companyInitialized = true;
    if (_companyFilter == next) return;
    _companyFilter = next;
    _deliveryNotesFetchInFlight = null;
    await refreshDeliveryNotes();
  }

  Future<void> setCustomerFilter(String value, {String label = ''}) async {
    final next = value.trim();
    if (_customerFilter == next &&
        (next.isEmpty || _customerLabel == label.trim())) {
      return;
    }
    _customerFilter = next;
    _customerLabel = next.isEmpty ? '' : (label.trim().isEmpty ? next : label.trim());
    _deliveryNotesFetchInFlight = null;
    await refreshDeliveryNotes();
  }

  Future<List<Map<String, dynamic>>> searchCustomers({
    String query = '',
    int limit = 40,
  }) async {
    await frappeService.ensureLoggedIn();
    final text = query.trim();
    return frappeService.fetchResource(
      'Customer',
      fields: const ['name', 'customer_name'],
      filters: const [
        ['disabled', '=', 0],
      ],
      orFilters: text.isEmpty
          ? null
          : [
              ['name', 'like', '%$text%'],
              ['customer_name', 'like', '%$text%'],
            ],
      orderBy: 'customer_name asc',
      limit: limit,
    );
  }

  Future<void> setDocumentStatusFilter(String value) async {
    final next = value.trim();
    if (_documentStatusFilter == next) return;
    _documentStatusFilter = next;
    _deliveryNotesFetchInFlight = null;
    await refreshDeliveryNotes();
  }

  Future<DeliveryNote> loadDeliveryNoteDetail(String id) async {
    final note = await fetchDeliveryNoteDetail(id);
    _replaceDeliveryNoteSnapshot(note);
    return note;
  }

  Future<List<Map<String, dynamic>>> fetchDocumentAttachments({
    required String doctype,
    required String documentName,
  }) {
    return appState.frappeService.fetchResource(
      'File',
      fields: const ['name', 'file_name', 'file_url', 'creation'],
      filters: [
        ['attached_to_doctype', '=', doctype],
        ['attached_to_name', '=', documentName],
      ],
      orderBy: 'creation desc',
      limit: 200,
    );
  }

  Future<void> uploadDeliveryNoteProof({
    required String deliveryNoteId,
    required String filePath,
  }) async {
    await appState.frappeService.uploadFile(
      doctype: 'Delivery Note',
      documentName: deliveryNoteId,
      filePath: filePath,
    );
  }

  Future<void> _fetchDeliveryNotes() async {
    if (appState.isSampleMode) {
      _deliveryNotes = appState.deliveryNotes;
      _deliveryNotesError = null;
      notifyListeners();
      return;
    }

    _isDeliveryNotesLoading = true;
    _deliveryNotesError = null;
    _hasMoreDeliveryNotes = true;
    _isMoreDeliveryNotesLoading = false;
    final version = ++_deliveryNoteQueryVersion;
    notifyListeners();

    try {
      await appState.frappeService.ensureLoggedIn();
      await _ensureCompanyFilter();
      await _ensureDocumentStatusField();
      final docs = await fetchDeliveryNotePage(
        limitStart: 0,
        search: _deliveryNoteSearch,
        status: _deliveryNoteStatus,
        documentStatusField: _documentStatusField,
        documentStatus: _documentStatusFilter,
        company: _companyFilter,
        customer: _customerFilter,
      );
      if (version != _deliveryNoteQueryVersion) return;
      _deliveryNotes = docs;
      _hasMoreDeliveryNotes =
          docs.length >= LogisticsDeliveryNoteQueryMixin.documentPageSize;
      _deliveryNotesError = null;
    } catch (error) {
      if (version != _deliveryNoteQueryVersion) return;
      _hasMoreDeliveryNotes = false;
      _deliveryNotesError = error.toString();
    } finally {
      if (version == _deliveryNoteQueryVersion) {
        _isDeliveryNotesLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> _ensureCompanyFilter() async {
    if (appState.sellingCompanies.isEmpty) {
      await appState.loadSellingFilterOptions();
    }
    if (_companyInitialized) return;
    _companyInitialized = true;
    final preferred = appState.preferredCompany(appState.sellingCompanies);
    if ((preferred ?? '').trim().isNotEmpty) {
      _companyFilter = preferred!.trim();
    }
  }

  Future<void> _ensureDocumentStatusField() async {
    _documentStatusField = _documentStatusFieldName;
    if (_documentStatusOptions.isNotEmpty) return;
    try {
      final resolved = await resolveDocumentStatusField();
      final options = resolved?.options ?? const <String>[];
      _documentStatusOptions = options.isEmpty
          ? _defaultDocumentStatusOptions
          : options;
    } catch (_) {
      _documentStatusOptions = _defaultDocumentStatusOptions;
    }
  }

  void _replaceDeliveryNoteSnapshot(DeliveryNote note) {
    final index = _deliveryNotes.indexWhere((item) => item.id == note.id);
    if (index < 0) return;
    _deliveryNotes = List<DeliveryNote>.from(_deliveryNotes)..[index] = note;
    notifyListeners();
  }
}
