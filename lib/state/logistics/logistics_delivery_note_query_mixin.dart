import '../../models/delivery_note.dart';
import '../../utils/date_range_presets.dart';
import '../app_state_proxy_notifier.dart';

mixin LogisticsDeliveryNoteQueryMixin on AppStateProxyNotifier {
  static const int documentPageSize = 50;
  static const int pageSize = 500;

  Future<({String fieldname, List<String> options})?>
  resolveDocumentStatusField() async {
    final rows = await fetchDoctypeFields('Delivery Note');
    for (final row in rows) {
      final label = row['label']?.toString().trim().toLowerCase() ?? '';
      if (label != 'status dokumen') continue;
      final fieldname = row['fieldname']?.toString().trim() ?? '';
      if (fieldname.isEmpty) continue;
      final options = (row['options']?.toString() ?? '')
          .split('\n')
          .map((option) => option.trim())
          .where((option) => option.isNotEmpty)
          .toList();
      return (fieldname: fieldname, options: options);
    }
    return null;
  }

  Future<List<DeliveryNote>> fetchDeliveryNotePage({
    required int limitStart,
    String search = '',
    String? status,
    String? documentStatusField,
    String? documentStatus,
    String? company,
    String? customer,
  }) async {
    final customerId = customer?.trim() ?? '';
    final filters = <List<dynamic>>[
      ..._sellingPeriodFilters('posting_date'),
      ..._companyScopeFilters(company ?? appState.sellingCompanyFilter),
      if (customerId.isNotEmpty) ['customer', '=', customerId],
      ...?_selectedParentSalesPersonFilter(),
      ...?_statusFilters(status),
      ...?_documentStatusFilters(documentStatusField, documentStatus),
      ...?await _salesPersonScopeFilter(),
    ];
    final documentField = documentStatusField?.trim() ?? '';
    final rows = await _fetchResourceWithFieldFallback(
      doctype: 'Delivery Note',
      fields: [
        'name',
        'owner',
        'customer',
        'customer_name',
        'status',
        'docstatus',
        'posting_date',
        'base_net_total',
        'net_total',
        'grand_total',
        'total_qty',
        'modified',
        if (documentField.isNotEmpty) documentField,
      ],
      limit: documentPageSize,
      limitStart: limitStart,
      orderBy: 'modified desc, name desc',
      filters: filters,
      orFilters: _searchFilters(search, const [
        'name',
        'customer',
        'customer_name',
      ]),
    );
    return rows.map((row) {
      if (documentField.isEmpty) return DeliveryNote.fromJson(row);
      final mapped = Map<String, dynamic>.from(row);
      mapped['document_status'] = row[documentField];
      return DeliveryNote.fromJson(mapped);
    }).toList();
  }

  Future<DeliveryNote> fetchDeliveryNoteDetail(String id) async {
    await appState.frappeService.ensureLoggedIn();
    final doc = await appState.frappeService.fetchDocument('Delivery Note', id);
    return DeliveryNote.fromJson(doc);
  }

  Future<Map<String, dynamic>> fetchDeliveryTrip(String name) async {
    await appState.frappeService.ensureLoggedIn();
    return appState.frappeService.fetchDocument('Delivery Trip', name.trim());
  }

  Future<List<Map<String, dynamic>>> fetchDoctypeFields(String doctype) async {
    await appState.frappeService.ensureLoggedIn();
    const fields = [
      'fieldname',
      'label',
      'fieldtype',
      'options',
      'idx',
    ];
    final rows = <Map<String, dynamic>>[];
    try {
      rows.addAll(
        await appState.frappeService.fetchResource(
          'DocField',
          fields: fields,
          filters: [
            ['parent', '=', doctype],
          ],
          orderBy: 'idx asc',
          limit: 300,
        ),
      );
    } catch (_) {}
    try {
      rows.addAll(
        await appState.frappeService.fetchResource(
          'Custom Field',
          fields: const [
            'fieldname',
            'label',
            'fieldtype',
            'options',
          ],
          filters: [
            ['dt', '=', doctype],
          ],
          limit: 200,
        ),
      );
    } catch (_) {}
    return rows;
  }

  Future<List<Map<String, dynamic>>> fetchLogisticsDocuments({
    required String doctype,
    required List<String> fields,
    String? search,
  }) async {
    await appState.frappeService.ensureLoggedIn();
    final filters = <List<dynamic>>[
      ..._companyScopeFilters(appState.sellingCompanyFilter),
    ];
    final query = search?.trim() ?? '';
    if (query.isNotEmpty) {
      filters.add(['name', 'like', '%$query%']);
    }

    try {
      return await _fetchResourceWithFieldFallback(
        doctype: doctype,
        fields: fields,
        limit: documentPageSize,
        orderBy: 'modified desc',
        filters: filters,
      );
    } catch (_) {
      final withoutCompany = filters
          .where((filter) => filter.isEmpty || filter.first != 'company')
          .toList();
      return _fetchResourceWithFieldFallback(
        doctype: doctype,
        fields: fields,
        limit: documentPageSize,
        orderBy: 'modified desc',
        filters: withoutCompany,
      );
    }
  }

  List<List<dynamic>> _sellingPeriodFilters(String dateField) {
    return [
      [
        dateField,
        '>=',
        DateRangePresets.toFrappeDate(appState.sellingPeriodFrom),
      ],
      [
        dateField,
        '<=',
        DateRangePresets.toFrappeDate(appState.sellingPeriodTo),
      ],
    ];
  }

  List<List<dynamic>> _companyScopeFilters(String selectedCompany) {
    final selected = selectedCompany.trim();
    if (selected.isEmpty) return const [];
    return [
      ['company', '=', selected],
    ];
  }

  List<List<dynamic>>? _selectedParentSalesPersonFilter() {
    if (appState.mobileAccess.shouldScopeSalesData) return null;
    final group = appState.sellingCustomerTypeFilter.trim();
    if (group.isEmpty || group.toLowerCase() == 'all') return null;
    return [
      ['parent_sales_person', '=', group],
    ];
  }

  Future<List<List<dynamic>>?> _salesPersonScopeFilter() async {
    if (!appState.mobileAccess.shouldScopeSalesData) return null;
    final salesPerson = await appState.resolveCurrentSalesIdentity();
    final normalized = salesPerson?.trim() ?? '';
    if (normalized.isEmpty) {
      throw Exception(
        appState.salesIdentityError ??
            'Sales Person user login belum tersedia.',
      );
    }
    return [
      ['Sales Team', 'sales_person', '=', normalized],
    ];
  }

  List<List<dynamic>>? _documentStatusFilters(String? field, String? status) {
    final fieldname = field?.trim() ?? '';
    final value = status?.trim() ?? '';
    if (fieldname.isEmpty || value.isEmpty) return null;
    return [
      [fieldname, '=', value],
    ];
  }

  List<List<dynamic>>? _statusFilters(String? status) {
    if (status == null || status.trim().isEmpty) return null;
    return [
      ['status', '=', status.trim()],
    ];
  }

  List<List<dynamic>>? _searchFilters(String search, List<String> fields) {
    final query = search.trim();
    if (query.isEmpty) return null;
    return fields
        .map<List<dynamic>>((field) => [field, 'like', '%$query%'])
        .toList();
  }

  Future<List<Map<String, dynamic>>> _fetchResourceWithFieldFallback({
    required String doctype,
    required List<String> fields,
    required int limit,
    int limitStart = 0,
    String? orderBy,
    List<List<dynamic>>? filters,
    List<List<dynamic>>? orFilters,
  }) async {
    var remainingFields = List<String>.from(fields);
    var currentOrderBy = orderBy;

    while (remainingFields.isNotEmpty) {
      try {
        if (_usesSalesTeamChildFilter(filters)) {
          return appState.frappeService.fetchReportView(
            doctype,
            fields: remainingFields,
            limit: limit,
            limitStart: limitStart,
            orderBy: currentOrderBy,
            filters: _salesTeamReportViewFilters(filters),
            orFilters: orFilters,
          );
        }
        return await appState.frappeService.fetchResource(
          doctype,
          fields: remainingFields,
          limit: limit,
          limitStart: limitStart,
          orderBy: currentOrderBy,
          filters: filters,
          orFilters: orFilters,
        );
      } catch (error) {
        final text = error.toString();
        final badField = RegExp(
          r'Field not permitted in query:\s*([a-zA-Z0-9_]+)',
        ).firstMatch(text)?.group(1);
        if (badField != null && remainingFields.contains(badField)) {
          remainingFields.remove(badField);
          continue;
        }
        if (currentOrderBy != null &&
            (text.contains('Unknown column') ||
                text.contains('Field not permitted in query'))) {
          currentOrderBy = null;
          continue;
        }
        rethrow;
      }
    }
    return const [];
  }

  bool _usesSalesTeamChildFilter(List<List<dynamic>>? filters) {
    if (filters == null) return false;
    return filters.any((filter) {
      if (filter.isEmpty) return false;
      final first = filter.first.toString().trim();
      if (first == 'parent_sales_person' || first == 'sales_person') {
        return true;
      }
      if (filter.length >= 4 && first == 'Sales Team') {
        final field = filter[1].toString().trim();
        return field == 'parent_sales_person' || field == 'sales_person';
      }
      return false;
    });
  }

  List<List<dynamic>>? _salesTeamReportViewFilters(
    List<List<dynamic>>? filters,
  ) {
    if (filters == null) return null;
    return filters.map((filter) {
      if (filter.length >= 4 &&
          filter.first.toString().trim() == 'Sales Team') {
        return filter;
      }
      if (filter.length >= 3) {
        final field = filter.first.toString().trim();
        if (field == 'parent_sales_person' || field == 'sales_person') {
          return ['Sales Team', field, filter[1], filter[2]];
        }
      }
      return filter;
    }).toList();
  }
}
