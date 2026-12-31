import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../../services/frappe_service.dart';
import '../../../services/native_file_service.dart';
import '../../../state/selling/sales_overview_state.dart';
import '../../../theme/app_colors.dart';
import '../../../utils/erp_error_message.dart';
import '../../../widgets/erp/erp_empty_state.dart';
import 'custom_block_runtime.dart';

/// Renders an ERPNext Custom HTML Block that reads query reports named in
/// its script.
class SalesCustomBlockReportView extends StatefulWidget {
  const SalesCustomBlockReportView({super.key, required this.blockName});

  final String blockName;

  @override
  State<SalesCustomBlockReportView> createState() =>
      _SalesCustomBlockReportViewState();
}

class _SalesCustomBlockReportViewState extends State<SalesCustomBlockReportView>
    with AutomaticKeepAliveClientMixin {
  static const _reportMethod = 'frappe.desk.query_report.run';
  static const _listMethod = 'frappe.client.get_list';
  static const _metaMethod = 'frappe.desk.form.load.getdoctype';
  static const _lookupDoctypes = {'Customer', 'Item Group', 'Sales Person'};

  WebViewController? _controller;
  bool _loading = true;
  String? _error;
  String? _inlineError;
  int _loadVersion = 0;
  String _script = '';

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _load();
    });
  }

  Future<void> _load() async {
    final version = ++_loadVersion;
    final frappe = context.read<SalesOverviewState>().frappeService;
    setState(() {
      _loading = true;
      _error = null;
      _inlineError = null;
      _controller = null;
    });
    try {
      final block = await frappe.fetchDocument(
        'Custom HTML Block',
        widget.blockName,
      );
      final html = block['html']?.toString() ?? '';
      final script = block['script']?.toString() ?? '';
      if (!mounted || version != _loadVersion) return;
      if (html.trim().isEmpty && script.trim().isEmpty) {
        setState(() {
          _error = 'Custom HTML Block ${widget.blockName} belum memiliki isi.';
          _loading = false;
        });
        return;
      }
      _script = script;
      final baseUrl = frappe.baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
      final controller = await _createController(frappe, baseUrl, version);
      await controller.loadHtmlString(
        buildCustomBlockDocument(
          html: html,
          style: block['style']?.toString() ?? '',
          script: script,
        ),
        baseUrl: '$baseUrl/',
      );
      if (!mounted || version != _loadVersion) return;
      setState(() {
        _controller = controller;
        _loading = false;
      });
    } catch (error) {
      if (!mounted || version != _loadVersion) return;
      setState(() {
        _error = _describe(error);
        _loading = false;
      });
    }
  }

  String _describe(Object error) {
    final info = ErpErrorMessage.parse(error);
    final name = widget.blockName;
    return switch (info.kind) {
      ErpErrorKind.notFound =>
        'Custom HTML Block "$name" belum tersedia di site ERPNext ini.',
      ErpErrorKind.permission || ErpErrorKind.session =>
        'Role ini belum bisa membaca Custom HTML Block "$name". '
            'Beri izin Read pada DocType Custom HTML Block, lalu coba lagi.',
      _ => info.message,
    };
  }

  Future<WebViewController> _createController(
    FrappeService frappe,
    String baseUrl,
    int version,
  ) async {
    final controller = WebViewController();
    await controller.setJavaScriptMode(JavaScriptMode.unrestricted);
    await controller.setBackgroundColor(AppColors.background);
    await controller.setNavigationDelegate(
      NavigationDelegate(
        onNavigationRequest: (request) {
          final url = request.url;
          final isHost =
              url == '$baseUrl/' ||
              url == baseUrl ||
              url.startsWith('about:') ||
              url.startsWith('data:');
          return isHost
              ? NavigationDecision.navigate
              : NavigationDecision.prevent;
        },
      ),
    );
    await controller.addJavaScriptChannel(
      'TmsxBridge',
      onMessageReceived: (message) {
        if (!mounted || version != _loadVersion) return;
        final decoded = jsonDecode(message.message);
        if (decoded is! Map) return;
        switch (decoded['type']) {
          case 'call':
            _runReport(controller, frappe, decoded, version);
          case 'route':
            _openRoute(baseUrl, decoded);
          case 'download':
            _saveDownload(decoded);
          case 'error':
            setState(
              () => _inlineError =
                  'Report gagal ditampilkan: ${decoded['message']}',
            );
        }
      },
    );
    return controller;
  }

  Future<void> _runReport(
    WebViewController controller,
    FrappeService frappe,
    Map<dynamic, dynamic> request,
    int version,
  ) async {
    final id = request['id'];
    if (id is! int) return;
    final args = request['args'] is Map
        ? Map<String, dynamic>.from(request['args'] as Map)
        : <String, dynamic>{};
    var ok = false;
    Object? payload;
    setState(() => _inlineError = null);
    final method = request['method']?.toString() ?? '';
    final reportName = args['report_name']?.toString() ?? '';
    try {
      switch (method) {
        case _reportMethod:
          if (!_isAllowedReport(reportName)) {
            throw Exception('Report "$reportName" belum didukung di aplikasi.');
          }
          final ignorePrepared = '${args['ignore_prepared_report']}';
          payload = await frappe.callMethod(
            _reportMethod,
            args: {
              'report_name': reportName,
              'filters': _reportFilters(reportName, args['filters']),
              // Blocks that need live rows ask ERPNext to skip prepared
              // report results.
              if (ignorePrepared == '1' || ignorePrepared == 'true')
                'ignore_prepared_report': 1,
            },
            timeout: const Duration(seconds: 90),
          );
        case _listMethod:
          payload = await _lookupList(frappe, args);
        case _metaMethod:
          payload = await _doctypeMeta(frappe, args);
        default:
          // Custom API methods are allowed only when the block script names
          // them, e.g. the Sales Summary block's own data method.
          if (!_isAllowedApi(method)) {
            throw Exception('Pemanggilan $method belum didukung di aplikasi.');
          }
          payload = await frappe.callMethod(
            method,
            args: args,
            timeout: const Duration(seconds: 90),
          );
      }
      ok = true;
    } catch (error) {
      payload = ErpErrorMessage.text(error);
    }
    if (!mounted || version != _loadVersion) return;
    // Lookup and metadata failures are handled by the block itself.
    if (!ok && method != _listMethod && method != _metaMethod) {
      setState(() => _inlineError = payload.toString());
    }
    try {
      await controller.runJavaScript(
        'window.__tmsxResolve($id, $ok, ${jsonEncode(payload)});',
      );
    } catch (_) {}
  }

  Object _reportFilters(String reportName, Object? raw) {
    final filters = raw ?? const <String, dynamic>{};
    // This report rejects a blank item_code with "Item Code not found".
    if (reportName != 'Sales Detail & Gross Margin') return filters;
    final decoded = filters is String ? jsonDecode(filters) : filters;
    if (decoded is! Map) return filters;
    return {
      for (final entry in decoded.entries)
        if (entry.value != null && '${entry.value}'.trim().isNotEmpty)
          '${entry.key}': entry.value,
    };
  }

  /// Read-only suggestions for the block's Customer, Item Group, and Sales
  /// Person filter fields.
  Future<List<Map<String, dynamic>>> _lookupList(
    FrappeService frappe,
    Map<String, dynamic> args,
  ) {
    final doctype = args['doctype']?.toString() ?? '';
    if (!_lookupDoctypes.contains(doctype)) {
      throw Exception('Daftar $doctype belum didukung di aplikasi.');
    }
    final fields = args['fields'];
    final limit = int.tryParse('${args['limit_page_length']}') ?? 20;
    return frappe.fetchResource(
      doctype,
      fields: fields is List
          ? fields.map((field) => field.toString()).toList()
          : const ['name'],
      limit: limit.clamp(1, 50),
      orderBy: args['order_by']?.toString(),
      filters: _filterRows(args['filters']),
      orFilters: _filterRows(args['or_filters']),
    );
  }

  List<List<dynamic>>? _filterRows(Object? raw) {
    if (raw is! List) return null;
    return [
      for (final row in raw)
        if (row is List) List<dynamic>.from(row),
    ];
  }

  /// Field options for the block's Customer Type filter.
  Future<Map<String, dynamic>> _doctypeMeta(
    FrappeService frappe,
    Map<String, dynamic> args,
  ) async {
    final doctype = args['doctype']?.toString() ?? '';
    if (doctype != 'Customer') {
      throw Exception('Meta $doctype belum didukung di aplikasi.');
    }
    final message = await frappe.getMethod(
      _metaMethod,
      query: {'doctype': doctype, 'with_parent': '1'},
    );
    if (message is Map) return Map<String, dynamic>.from(message);
    throw Exception('Meta $doctype tidak tersedia.');
  }

  bool _isAllowedReport(String name) {
    if (name.isEmpty) return false;
    return name == widget.blockName || _isNamedInScript(name);
  }

  bool _isAllowedApi(String method) {
    return RegExp(r'^[a-z][a-z0-9_]*(\.[a-z][a-z0-9_]*)*$').hasMatch(method) &&
        _isNamedInScript(method);
  }

  bool _isNamedInScript(String name) {
    return ['"', "'", '`'].any((quote) => _script.contains('$quote$name$quote'));
  }

  Future<void> _saveDownload(Map<dynamic, dynamic> request) async {
    try {
      final name = (request['name']?.toString() ?? 'report.csv').replaceAll(
        RegExp(r'[\\/:*?"<>|]'),
        '_',
      );
      final mime = (request['mime']?.toString() ?? '').split(';').first.trim();
      final mimeType = mime.isEmpty ? 'application/octet-stream' : mime;
      final directory = await getTemporaryDirectory();
      final file = File('${directory.path}/$name');
      await file.writeAsBytes(
        base64Decode(request['data']?.toString() ?? ''),
        flush: true,
      );
      await NativeFileService.instance.saveFileToDownloads(
        sourcePath: file.path,
        fileName: name,
        mimeType: mimeType,
      );
      if (!mounted) return;
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: mimeType)],
          subject: name,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(content: Text('File report gagal diexport.')),
      );
    }
  }

  Future<void> _openRoute(String baseUrl, Map<dynamic, dynamic> request) async {
    final raw = request['route'];
    if (raw is! List || raw.isEmpty) return;
    var route = raw.map((part) => part.toString()).toList();
    if (route.first == 'Form' && route.length >= 3) {
      route = [route[1].toLowerCase().replaceAll(' ', '-'), route[2]];
    }
    final options = request['options'];
    final query = <String, String>{
      if (options is Map)
        for (final entry in options.entries)
          if (entry.value != null) '${entry.key}': '${entry.value}',
    };
    final base = Uri.parse(baseUrl);
    final uri = base.replace(
      pathSegments: ['app', ...route],
      queryParameters: query.isEmpty ? null : query,
    );

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Buka di ERPNext?'),
        content: Text('${route.last} akan dibuka di browser.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Buka'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    var opened = false;
    try {
      opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
    if (!opened && mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(content: Text('Link ERPNext tidak bisa dibuka.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      );
    }
    final controller = _controller;
    if (_error != null || controller == null) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
        children: [
          ErpEmptyState(
            title: '${widget.blockName} tidak tampil',
            message: _error ?? 'Report belum bisa dimuat.',
            icon: Icons.assessment_outlined,
            action: FilledButton.icon(
              onPressed: _load,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Coba lagi'),
            ),
          ),
        ],
      );
    }
    return Column(
      children: [
        if (_inlineError != null)
          Container(
            margin: const EdgeInsets.fromLTRB(16, 0, 16, 4),
            padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
            decoration: BoxDecoration(
              color: AppColors.danger.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.error_outline_rounded,
                  color: AppColors.danger,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _inlineError!,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.danger,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Tutup',
                  onPressed: () => setState(() => _inlineError = null),
                  icon: const Icon(Icons.close_rounded, size: 18),
                ),
              ],
            ),
          ),
        Expanded(
          child: WebViewWidget(
            key: ObjectKey(controller),
            controller: controller,
            gestureRecognizers: {
              Factory<OneSequenceGestureRecognizer>(EagerGestureRecognizer.new),
            },
          ),
        ),
      ],
    );
  }
}
