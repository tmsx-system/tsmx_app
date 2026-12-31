import 'dart:convert';

/// Builds a standalone page that hosts an ERPNext Custom HTML Block the same
/// way Frappe desk does: inside a shadow root exposed as `root_element`.
/// Report calls and navigation go through the `TmsxBridge` channel.
String buildCustomBlockDocument({
  required String html,
  required String style,
  required String script,
}) {
  final config = jsonEncode({
    'html': html,
    'style': style,
    'script': script,
  }).replaceAll('<', r'\u003c');

  return '<!DOCTYPE html><html><head><meta charset="utf-8">'
      '<meta name="viewport" content="width=device-width, initial-scale=1">'
      '<style>$_hostStyle</style></head><body>'
      '<custom-block-tmsx></custom-block-tmsx>'
      '<script>window.__tmsxConfig = $config;</script>'
      '<script>$_runtime</script>'
      '</body></html>';
}

const _hostStyle = r'''
html, body { margin: 0; background: #f8fafc; color: #1f2937; }
body { padding: 8px 16px 24px; font-family: -apple-system, "Segoe UI", Roboto, sans-serif; font-size: 14px; line-height: 1.5; -webkit-text-size-adjust: 100%; }
custom-block-tmsx { display: block; }
''';

const _runtime = r'''
(function () {
  var cfg = window.__tmsxConfig;
  var seq = 0;
  var pending = {};
  function post(msg) { TmsxBridge.postMessage(JSON.stringify(msg)); }

  window.__tmsxResolve = function (id, ok, payload) {
    var call = pending[id];
    if (!call) return;
    delete pending[id];
    if (ok) call.resolve({ message: payload });
    else call.reject(new Error(payload));
  };

  function call(opts) {
    if (typeof opts === 'string') opts = { method: opts, args: arguments[1], callback: arguments[2] };
    opts = opts || {};
    return new Promise(function (resolve, reject) {
      var id = ++seq;
      pending[id] = { resolve: resolve, reject: reject };
      post({ type: 'call', id: id, method: opts.method || '', args: opts.args || {} });
    }).then(function (r) {
      if (opts.callback) opts.callback(r);
      return r;
    }, function (err) {
      if (opts.error) opts.error(err);
      throw err;
    });
  }

  function pad(n) { return (n < 10 ? '0' : '') + n; }
  function ymd(d) {
    return d.getFullYear() + '-' + pad(d.getMonth() + 1) + '-' + pad(d.getDate());
  }
  function today() { return ymd(new Date()); }
  function monthStart() {
    var d = new Date();
    return ymd(new Date(d.getFullYear(), d.getMonth(), 1));
  }
  function monthEnd() {
    var d = new Date();
    return ymd(new Date(d.getFullYear(), d.getMonth() + 1, 0));
  }
  // Minimal frappe.model / frappe.meta so blocks can read field options.
  var metaCache = {};
  var metaDocs = {};
  function loadMeta(doctype) {
    if (!metaCache[doctype]) {
      metaCache[doctype] = call({ method: 'frappe.desk.form.load.getdoctype', args: { doctype: doctype, with_parent: 1 } })
        .then(function (r) { metaDocs[doctype] = (r && r.docs) || []; return metaDocs[doctype]; },
          function (err) { delete metaCache[doctype]; throw err; });
    }
    return metaCache[doctype];
  }

  function strToUser(value) {
    var m = /^(\d{4})-(\d{2})-(\d{2})/.exec(String(value || ''));
    return m ? m[3] + '-' + m[2] + '-' + m[1] : String(value || '');
  }

  window.frappe = {
    call: call,
    xcall: function (method, args) {
      return call({ method: method, args: args }).then(function (r) { return r.message; });
    },
    datetime: {
      get_today: today, now_date: today, nowdate: today, str_to_user: strToUser,
      month_start: monthStart, month_end: monthEnd
    },
    model: {
      with_doctype: function (doctype, callback) {
        loadMeta(doctype).then(function () { if (typeof callback === 'function') callback(); }, function () {});
      }
    },
    meta: {
      get_docfield: function (doctype, fieldname) {
        var docs = metaDocs[doctype];
        if (!docs) return null;
        for (var i = 0; i < docs.length; i++) {
          if (docs[i].doctype !== doctype || !Array.isArray(docs[i].fields)) continue;
          for (var j = 0; j < docs[i].fields.length; j++) {
            if (docs[i].fields[j].fieldname === fieldname) return docs[i].fields[j];
          }
        }
        return null;
      }
    },
    route_options: null,
    set_route: function () {
      var route = Array.isArray(arguments[0]) ? arguments[0].slice() : Array.prototype.slice.call(arguments);
      var options = window.frappe.route_options || {};
      // Frappe also accepts filters as a trailing object argument.
      var last = route[route.length - 1];
      if (last && typeof last === 'object') {
        route.pop();
        options = Object.assign({}, options);
        Object.keys(last).forEach(function (key) {
          if (last[key] !== '' && last[key] != null) options[key] = last[key];
        });
      }
      window.frappe.route_options = null;
      post({ type: 'route', route: route.map(String), options: options });
    }
  };

  // WebView cannot save blob downloads, so hand them to the app.
  var blobs = {};
  var createObjectURL = URL.createObjectURL.bind(URL);
  var revokeObjectURL = URL.revokeObjectURL.bind(URL);
  URL.createObjectURL = function (obj) {
    var url = createObjectURL(obj);
    if (obj instanceof Blob) blobs[url] = obj;
    return url;
  };
  URL.revokeObjectURL = function (url) { delete blobs[url]; revokeObjectURL(url); };
  var anchorClick = HTMLAnchorElement.prototype.click;
  HTMLAnchorElement.prototype.click = function () {
    var blob = blobs[this.href];
    if (!blob || !this.hasAttribute('download')) return anchorClick.call(this);
    var name = this.getAttribute('download') || 'report';
    var reader = new FileReader();
    reader.onload = function () {
      post({ type: 'download', name: name, mime: blob.type, data: String(reader.result).split(',')[1] || '' });
    };
    reader.readAsDataURL(blob);
  };

  window.addEventListener('error', function (e) {
    post({ type: 'error', message: String((e.error && e.error.message) || e.message || '').slice(0, 300) });
  });

  var root = document.querySelector('custom-block-tmsx').attachShadow({ mode: 'open' });
  var base = document.createElement('style');
  base.textContent = 'h1,h2,h3,h4,h5,h6,p{margin-top:0;margin-bottom:.5rem}' +
    'input,button,select,textarea{font-family:inherit;font-size:inherit;line-height:inherit;margin:0}';
  var style = document.createElement('style');
  style.textContent = cfg.style || '';
  var body = document.createElement('div');
  body.innerHTML = cfg.html || '';
  root.appendChild(base);
  root.appendChild(style);
  root.appendChild(body);

  // Plain desk links such as /app/item/<code> open through the app too.
  root.addEventListener('click', function (e) {
    if (e.defaultPrevented || !e.target || !e.target.closest) return;
    var link = e.target.closest('a[href]');
    if (!link || link.hasAttribute('download')) return;
    var url;
    try { url = new URL(link.getAttribute('href'), document.baseURI); } catch (err) { return; }
    if (url.origin !== new URL(document.baseURI).origin) return;
    var parts = url.pathname.split('/').filter(Boolean);
    if (parts.length < 2 || (parts[0] !== 'app' && parts[0] !== 'desk')) return;
    e.preventDefault();
    var options = {};
    url.searchParams.forEach(function (value, key) { options[key] = value; });
    post({
      type: 'route',
      route: parts.slice(1).map(function (part) {
        try { return decodeURIComponent(part); } catch (err) { return part; }
      }),
      options: options
    });
  });

  window.__tmsxRoot = root;
  var script = document.createElement('script');
  script.textContent = '(function(){ let root_element = window.__tmsxRoot;\n' + (cfg.script || '') + '\n})();';
  document.body.appendChild(script);
})();
''';
