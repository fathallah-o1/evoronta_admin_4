import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../config/env.dart';

class ApiService {
  ApiService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;
  Duration timeout = const Duration(seconds: 25);

  String _absUrl(String url) => Env.url(url);

  /* ==================== GET ==================== */
  Future<dynamic> get(
    String url, {
    Map<String, String>? query,
    bool includeToken = false,
    String? token,
    Map<String, String>? headers,
  }) async {
    final abs = _absUrl(url);
    final uri = Uri.parse(abs).replace(
      queryParameters: {
        if (query != null) ...query,
        if (includeToken && token != null && token.isNotEmpty) 'token': token,
      },
    );
    debugPrint('[GET] $uri');

    final r = await _client.get(uri, headers: _mergedHeaders(headers)).timeout(timeout);
    return _decode(r, uri, unwrap: true);
  }

  /* ==================== POST: FORM ==================== */
  Future<dynamic> postForm(
    String url,
    Map<String, String> body, {
    bool includeToken = false,
    String? token,
    Map<String, String>? headers,
  }) async {
    final uri = Uri.parse(_absUrl(url));
    final b = <String, String>{
      ...body,
      if (includeToken && token != null && token.isNotEmpty) 'token': token,
    };

    debugPrint('[POST:FORM] $uri body=$b');

    final r = await _client
        .post(
          uri,
          headers: _mergedHeaders({
            'Content-Type': 'application/x-www-form-urlencoded',
            ...?headers,
          }),
          body: b,
        )
        .timeout(timeout);

    return _decode(r, uri, unwrap: false);
  }

  /* ==================== POST: JSON ==================== */
  Future<dynamic> postJson(
    String url,
    Map<String, dynamic> body, {
    bool includeToken = false,
    String? token,
    Map<String, String>? headers,
  }) async {
    final uri = Uri.parse(_absUrl(url));
    final payload = {
      ...body,
      if (includeToken && token != null && token.isNotEmpty) 'token': token,
    };

    debugPrint('[POST:JSON] $uri body=$payload');

    final r = await _client
        .post(
          uri,
          headers: _mergedHeaders({
            'Content-Type': 'application/json',
            ...?headers,
          }),
          body: jsonEncode(payload),
        )
        .timeout(timeout);

    return _decode(r, uri, unwrap: false);
  }

  /* ==================== post() المتوافق ==================== */
  Future<dynamic> post(
    String url, {
    Map<String, String>? body,
    bool json = false,
    bool includeToken = false,
    String? token,
    Map<String, String>? headers,
  }) async {
    if (json) {
      return await postJson(
        url,
        Map<String, dynamic>.from(body ?? {}),
        includeToken: includeToken,
        token: token,
        headers: headers,
      );
    } else {
      return await postForm(
        url,
        body ?? {},
        includeToken: includeToken,
        token: token,
        headers: headers,
      );
    }
  }

  /* ==================== Upload (ملف فقط) ==================== */
  Future<dynamic> uploadFile(
    String url, {
    required String filePath,
    String fieldName = 'image',
    Map<String, String>? extraFields,
  }) async {
    final uri = Uri.parse(_absUrl(url));

    final req = http.MultipartRequest('POST', uri)
      ..files.add(await http.MultipartFile.fromPath(fieldName, filePath));

    if (extraFields != null && extraFields.isNotEmpty) {
      req.fields.addAll(extraFields);
    }

    final streamed = await req.send();
    final body = await streamed.stream.bytesToString();

    try {
      return json.decode(body);
    } catch (_) {
      return body;
    }
  }

  /* ==================== POST: MULTIPART (حقول + ملف) ==================== */
  Future<dynamic> postMultipart(
    String url, {
    required Map<String, String> fields,
    required String filePath,
    String fieldName = 'image',
    Map<String, String>? headers,
  }) async {final uri = Uri.parse(_absUrl(url));

    final req = http.MultipartRequest('POST', uri);
    if (headers != null && headers.isNotEmpty) {
      req.headers.addAll(headers);
    }
    req.fields.addAll(fields);
    req.files.add(await http.MultipartFile.fromPath(fieldName, filePath));

    final streamed = await req.send();
    final body = await streamed.stream.bytesToString();

    final resp = http.Response(body, streamed.statusCode, request: http.Request('POST', uri));
    return _decode(resp, uri, unwrap: false);
  }

  /* ==================== داخلي ==================== */
  Map<String, String> _mergedHeaders(Map<String, String>? extra) {
    return {'Accept': 'application/json', ...?extra};
  }

  bool _isHtml(String text) {
    if (text.isEmpty) return false;
    final t = text.trimLeft();
    return t.startsWith('<!DOCTYPE') || t.startsWith('<html') || t.startsWith('<');
  }

  // محاولة تفكيك JSON مزدوج التشفير على مستوى النص بالكامل
  dynamic _tryTopLevelDoubleDecode(String text) {
    final t = text.trim();
    // حالات شائعة: يبدأ بـ "{"\, أو "\"{"
    final looksQuotedJson = (t.startsWith('"') && (t.contains(r'\"{') || t.contains(r'\\"{')));
                            t.startsWith('"{') || t.startsWith("'{" );
    if (!looksQuotedJson) return null;
    try {
      final once = jsonDecode(t); // يصبح String بلا backslashes
      if (once is String) {
        final twice = jsonDecode(once);
        return twice;
      }
    } catch (_) {}
    return null;
  }

  dynamic _decode(http.Response r, Uri uri, {required bool unwrap}) {
    // اطبع جزء من الرد لتشخيص فروقات الجهاز الحقيقي
    final raw0 = r.body;
    final text0 = raw0.isNotEmpty && raw0.codeUnitAt(0) == 0xFEFF
        ? raw0.substring(1) // إزالة BOM لو موجود
        : raw0;
    final text = text0.trim();

    debugPrint('[HTTP ${r.statusCode}] ${uri.toString()} BODY: ${_peek(text)}');

    if (r.statusCode < 200 || r.statusCode >= 300) {
      throw 'HTTP ${r.statusCode} for $uri\n${_peek(text)}';
    }

    if (_isHtml(text)) {
      throw 'Non-JSON response from $uri\n${_peek(text)}';
    }

    // جرّب أولاً التفكيك الكامل لو كان النص كله JSON مقتبس
    final topLevel = _tryTopLevelDoubleDecode(text);
    if (topLevel != null) {
      // بعد التفكيك لو احتجنا unwrap
      final j = topLevel;
      if (unwrap && j is Map && j.containsKey('status') && j.containsKey('data')) {
        return j['data'];
      }
      return j;
    }

    try {
      var j = jsonDecode(text);

      // لو data رجعت كنص JSON داخلي -> فكها
      if (j is Map && j['data'] is String) {
        final inner = (j['data'] as String).trim();
        if (inner.isNotEmpty && (inner.startsWith('{') || inner.startsWith('['))) {
          try {
            j['data'] = jsonDecode(inner);
          } catch (_) {
            // تجاهل إن لم يكن JSON حقيقي
          }
        }
      }

      if (unwrap && j is Map && j.containsKey('status') && j.containsKey('data')) {
        return j['data'];
      }

      return j;
    } catch (_) {
      throw 'JSON parse error from $uri\n${_peek(text)}';
    }
  }

  String _peek(String s) => s.length <= 300 ? s : ('${s.substring(0, 300)} …');
}