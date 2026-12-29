import 'dart:convert';
import 'dart:io';
import 'db.dart';

const appVersion = '2.0';
const _apiKey = 'AIzaSyBhHAVfS6WyDlXg7uHK_RVxAGAeiZbyjqw';
const _project = 'jr-wms-admin';

class SyncResult {
  final String status, themeKey, bgHex, latestVersion, apkUrl;
  const SyncResult({
    required this.status,
    required this.themeKey,
    required this.bgHex,
    required this.latestVersion,
    required this.apkUrl,
  });
}

class SyncService {
  static String get _fsHost => ['firestore', 'googleapis', 'com'].join('.');
  static String get _idHost => ['identitytoolkit', 'googleapis', 'com'].join('.');
  static String get _base => 'https://$_fsHost/v1/projects/$_project/databases/(default)/documents';

  static Future<Map<String, dynamic>?> _req(
    String method,
    String url, {
    Map<String, dynamic>? body,
    String? token,
  }) async {
    final c = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final req = await c.openUrl(method, Uri.parse(url));
      req.headers.set('Content-Type', 'application/json');
      if (token != null && token.isNotEmpty) {
        req.headers.set('Authorization', 'Bearer $token');
      }
      if (body != null) req.write(jsonEncode(body));
      final res = await req.close().timeout(const Duration(seconds: 8));
      final txt = await res.transform(utf8.decoder).join();
      if (res.statusCode < 200 || res.statusCode >= 300) return null;
      return txt.isEmpty ? <String, dynamic>{} : jsonDecode(txt) as Map<String, dynamic>;
    } catch (_) {
      return null;
    } finally {
      c.close(force: true);
    }
  }

  static Future<Map<String, String>?> _auth() async {
    final savedUid = await Db.getCfg('fb_uid', '');
    final savedTok = await Db.getCfg('fb_tok', '');
    final expMs = int.tryParse(await Db.getCfg('fb_exp', '0')) ?? 0;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    if (savedUid.isNotEmpty && savedTok.isNotEmpty && nowMs < expMs) {
      return {'uid': savedUid, 'tok': savedTok};
    }
    final j = await _req('POST', 'https://$_idHost/v1/accounts:signUp?key=$_apiKey', body: {'returnSecureToken': true});
    final uid = '${j?['localId'] ?? ''}';
    final tok = '${j?['idToken'] ?? ''}';
    if (uid.isEmpty || tok.isEmpty) return null;
    await Db.setCfg('fb_uid', uid);
    await Db.setCfg('fb_tok', tok);
    await Db.setCfg('fb_exp', '${nowMs + 3000 * 1000}');
    return {'uid': uid, 'tok': tok};
  }

  static String _fv(Map<String, dynamic>? f, String k, String def) {
    final m = f?[k];
    if (m is Map && m['stringValue'] != null) return '${m['stringValue']}';
    return def;
  }

  static Future<SyncResult> syncNow() async {
    var status = await Db.getCfg('acct_status', 'pending');
    var themeKey = await Db.getCfg('theme_color', 'Teal');
    var bgHex = await Db.getCfg('bg_hex', '#f3f6f6');
    var latestVer = await Db.getCfg('latest_ver', appVersion);
    var apkUrl = await Db.getCfg('apk_url', '');
    final cfgDoc = await _req('GET', '$_base/app_config/main');
    final cf = cfgDoc?['fields'] as Map<String, dynamic>?;
    if (cf != null) {
      themeKey = _fv(cf, 'themeColor', themeKey);
      bgHex = _fv(cf, 'bgHex', bgHex);
      latestVer = _fv(cf, 'latestVersion', latestVer);
      apkUrl = _fv(cf, 'apkUrl', apkUrl);
      await Db.setCfg('theme_color', themeKey);
      await Db.setCfg('bg_hex', bgHex);
      await Db.setCfg('latest_ver', latestVer);
      await Db.setCfg('apk_url', apkUrl);
    }
    final auth = await _auth();
    if (auth != null) {
      final uid = auth['uid']!, tok = auth['tok']!;
      final name = await Db.getCfg('op_name', 'Jignesh Rathod');
      final mob = await Db.getCfg('op_mob', ownerMobile);
      var photo = '';
      final pp = await Db.getCfg('op_photo', '');
      if (pp.isNotEmpty && File(pp).existsSync()) {
        final b = await File(pp).readAsBytes();
        if (b.length <= 200000) photo = 'data:image/jpeg;base64,${base64Encode(b)}';
      }
      final uDoc = await _req('GET', '$_base/users/$uid', token: tok);
      if (uDoc == null) {
        await _req(
          'PATCH',
          '$_base/users/$uid',
          token: tok,
          body: {
            'fields': {
              'name': {'stringValue': name},
              'mobile': {'stringValue': mob},
              'photo': {'stringValue': photo},
              'status': {'stringValue': 'pending'},
            },
          },
        );
        status = 'pending';
      } else {
        final uf = uDoc['fields'] as Map<String, dynamic>?;
        status = _fv(uf, 'status', status);
        await _req(
          'PATCH',
          '$_base/users/$uid?updateMask.fieldPaths=name&updateMask.fieldPaths=mobile&updateMask.fieldPaths=photo',
          token: tok,
          body: {
            'fields': {
              'name': {'stringValue': name},
              'mobile': {'stringValue': mob},
              'photo': {'stringValue': photo},
            },
          },
        );
      }
      await Db.setCfg('acct_status', status);
      await Db.setCfg('last_sync_ms', '${DateTime.now().millisecondsSinceEpoch}');
    }
    return SyncResult(
      status: status,
      themeKey: themeKey,
      bgHex: bgHex,
      latestVersion: latestVer,
      apkUrl: apkUrl,
    );
  }
}
