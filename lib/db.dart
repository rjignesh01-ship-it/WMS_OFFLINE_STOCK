import 'dart:convert';
import 'dart:io';
import 'package:archive/archive.dart';
import 'package:excel/excel.dart' as xl;
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:xml/xml.dart';

const rooms = {'CR1': 'CR1 (C1)', 'CR2': 'CR2 (C2)', 'D1': 'D1 (Dry 1)'};
const newBat = '__NEW__';
const ownerMobile = '9574483578';
const defaultPin = '23052017';
const ownerOtpCode = '23072026';

String normRoom(String s) {
  final v = s.trim().toUpperCase();
  if (v == 'C1' || v == 'CR1') return 'CR1';
  if (v == 'C2' || v == 'CR2') return 'CR2';
  if (v == 'D1' || v == 'DR1' || v.startsWith('DB4') || v.startsWith('DB5') || v.startsWith('DR4') || v.startsWith('DR5') || v == 'D4' || v == 'D5' || v.contains('DRY')) return 'D1';
  return v;
}

int natCmp(String a, String b) {
  final re = RegExp(r'(\d+|\D+)');
  final ap = re.allMatches(a).map((m) => m.group(0) ?? '').toList();
  final bp = re.allMatches(b).map((m) => m.group(0) ?? '').toList();
  final n = ap.length < bp.length ? ap.length : bp.length;
  for (int i = 0; i < n; i++) {
    final an = int.tryParse(ap[i]), bn = int.tryParse(bp[i]);
    if (an != null && bn != null && an != bn) return an.compareTo(bn);
    final c = ap[i].compareTo(bp[i]);
    if (c != 0) return c;
  }
  return ap.length.compareTo(bp.length);
}

class Db {
  static Database? _d;
  static Future<void> _ensureCfg(Database d) async {
    await d.execute('CREATE TABLE IF NOT EXISTS cfg (k TEXT PRIMARY KEY, v TEXT)');
  }

  static Future<Database> get get async => _d ??= await openDatabase(
    p.join(await getDatabasesPath(), 'wms_v3.db'),
    version: 3,
    onCreate: (d, _) async {
      await d.execute('CREATE TABLE s (id INTEGER PRIMARY KEY AUTOINCREMENT, rm TEXT, fl TEXT, loc TEXT, sku TEXT, dsc TEXT, bat TEXT, qty REAL, ok TEXT, psku TEXT, pbat TEXT, pqty REAL, chk INTEGER DEFAULT 0, exp INTEGER DEFAULT 0)');
      await _ensureCfg(d);
    },
    onUpgrade: (d, oldV, _) async {
      if (oldV < 2) await d.execute('ALTER TABLE s ADD COLUMN dsc TEXT');
      if (oldV < 3) await _ensureCfg(d);
    },
  );

  static Future<String> getCfg(String k, String def) async {
    final d = await get;
    await _ensureCfg(d);
    final r = await d.query('cfg', where: 'k = ?', whereArgs: [k]);
    return r.isEmpty ? def : '${r.first['v'] ?? def}';
  }

  static Future<void> setCfg(String k, String v) async {
    final d = await get;
    await _ensureCfg(d);
    await d.insert('cfg', {'k': k, 'v': v}, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  static int _colIdx(String ref) {
    int col = 0;
    for (final ch in ref.toUpperCase().codeUnits) {
      if (ch >= 65 && ch <= 90) { col = col * 26 + (ch - 64); } else { break; }
    }
    return col > 0 ? col - 1 : -1;
  }

  static List<List<String>> _readXlsxRows(List<int> bytes) {
    final zip = ZipDecoder().decodeBytes(bytes);
    ArchiveFile? sf, shf;
    for (final f in zip.files) {
      final n = f.name.toLowerCase();
      if (n == 'xl/sharedstrings.xml') sf = f;
      if (shf == null && n.startsWith('xl/worksheets/sheet') && n.endsWith('.xml')) shf = f;
    }
    final sh = <String>[];
    if (sf != null) {
      for (final si in XmlDocument.parse(utf8.decode(sf.content as List<int>, allowMalformed: true)).findAllElements('si')) {
        sh.add(si.findAllElements('t').map((t) => t.innerText).join());
      }
    }
    if (shf == null) return [];
    final out = <List<String>>[];
    for (final row in XmlDocument.parse(utf8.decode(shf.content as List<int>, allowMalformed: true)).findAllElements('row')) {
      final cells = <int, String>{};
      int mx = -1;
      for (final c in row.findAllElements('c')) {
        final ref = c.getAttribute('r') ?? '';
        final idx = ref.isNotEmpty ? _colIdx(ref) : (mx + 1);
        if (idx < 0) continue;
        if (idx > mx) mx = idx;
        final t = c.getAttribute('t') ?? '';
        String v = '';
        if (t == 's') {
          final si = int.tryParse(c.findElements('v').firstOrNull?.innerText.trim() ?? '') ?? -1;
          if (si >= 0 && si < sh.length) v = sh[si];
        } else if (t == 'inlineStr') {
          v = c.findAllElements('t').map((x) => x.innerText).join();
        } else {
          v = c.findElements('v').firstOrNull?.innerText ?? '';
        }
        cells[idx] = v.trim();
      }
      if (mx >= 0) out.add(List.generate(mx + 1, (i) => cells[i] ?? ''));
    }
    return out;
  }

  static int _findCol(List<String> hdr, List<String> keys) {
    for (int i = 0; i < hdr.length; i++) {
      final h = hdr[i].trim().toLowerCase();
      for (final k in keys) { if (h.contains(k)) return i; }
    }
    return -1;
  }

  static Future<String> importXlsx() async {
    final f = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['xlsx']);
    if (f == null || f.files.isEmpty) return 'રદ કર્યું.';
    final path = f.files.first.path;
    if (path == null || path.isEmpty) return 'ફાઇલનો પાથ મળ્યો નહીં.';
    final rows = _readXlsxRows(await File(path).readAsBytes());
    if (rows.length <= 1) return 'Excel માં ડેટા મળ્યો નહીં.';
    final hdr = rows[0];
    int rmCol = _findCol(hdr, ['storage type', 'room']);
    int lcCol = _findCol(hdr, ['storage bin', 'location', 'bin']);
    int skCol = _findCol(hdr, ['material', 'sku', 'item']);
    int dsCol = _findCol(hdr, ['desc', 'maktx']);
    int btCol = _findCol(hdr, ['batch', 'lot']);
    int qtCol = _findCol(hdr, ['available', 'stock', 'qty', 'quantity']);
    if (skCol == dsCol && dsCol != -1) {
      skCol = hdr.indexWhere((h) => (h.toLowerCase().contains('material') || h.toLowerCase().contains('sku')) && !h.toLowerCase().contains('desc'));
    }
    final d = await get;
    int n = 0;
    await d.transaction((tx) async {
      await tx.delete('s');
      for (int i = 1; i < rows.length; i++) {
        final r = rows[i];
        if (r.length < 4) continue;
        final hasRm = rmCol >= 0 ? true : r.length >= 5;
        final iLc = lcCol >= 0 ? lcCol : (hasRm ? 1 : 0);
        final iSk = skCol >= 0 ? skCol : (hasRm ? 2 : 1);
        final iBt = btCol >= 0 ? btCol : (hasRm ? 3 : 2);
        final iQt = qtCol >= 0 ? qtCol : (hasRm ? 4 : 3);
        final iDs = dsCol >= 0 ? dsCol : (r.length >= 6 ? 5 : -1);
        String at(int idx) => (idx >= 0 && idx < r.length) ? r[idx].trim() : '';
        final lc = at(iLc).toUpperCase(), sk = at(iSk).toUpperCase(), bt = at(iBt).toUpperCase(), ds = at(iDs);
        final qt = double.tryParse(at(iQt).replaceAll(',', ''));
        if (lc.isEmpty || sk.isEmpty || qt == null) continue;
        final ps = lc.split('-');
        final rmRaw = rmCol >= 0 ? at(rmCol) : (hasRm ? at(0) : (ps.isNotEmpty ? ps[0] : 'CR1'));
        await tx.insert('s', {'rm': normRoom(rmRaw), 'fl': ps.length >= 2 ? ps[1].trim().toUpperCase() : 'A0', 'loc': lc, 'sku': sk, 'dsc': ds, 'bat': bt, 'qty': qt, 'chk': 0, 'exp': 0});
        n++;
      }
    });
    return '$n લાઇન Import થઈ.';
  }

  static Future<String> exportXlsx() async {
    final d = await get;
    final list = await d.query('s', where: 'chk = 1 AND exp = 0', orderBy: 'rm, fl, loc, id');
    if (list.isEmpty) return 'કોઈ Location Save થયું નથી.';
    final ex = xl.Excel.createExcel();
    final sh = ex[ex.getDefaultSheet() ?? 'Sheet1'];
    sh.appendRow(['Room', 'Line_Floor', 'Location', 'Physical_Stock', 'SKU', 'Description', 'Batch', 'Qty', 'Physical_SKU', 'Physical_Batch', 'Physical_Qty'].map((x) => xl.TextCellValue(x)).toList());
    for (final r in list) {
      final y = r['ok'] == 'YES';
      sh.appendRow([xl.TextCellValue('${r['rm']}'), xl.TextCellValue('${r['fl']}'), xl.TextCellValue('${r['loc']}'), xl.TextCellValue(y ? 'Yes' : 'No'), xl.TextCellValue('${r['sku']}'), xl.TextCellValue('${r['dsc'] ?? ''}'), xl.TextCellValue('${r['bat']}'), xl.DoubleCellValue((r['qty'] as num).toDouble()), xl.TextCellValue(y ? '' : '${r['psku'] ?? ''}'), xl.TextCellValue(y ? '' : '${r['pbat'] ?? ''}'), y || r['pqty'] == null ? xl.TextCellValue('') : xl.DoubleCellValue((r['pqty'] as num).toDouble())]);
    }
    final bytes = ex.encode();
    if (bytes == null) return 'Excel ફાઇલ બની શકી નહીં.';
    final dir = Directory('/storage/emulated/0/Download');
    final out = p.join(dir.existsSync() ? dir.path : await getDatabasesPath(), 'WMS_${DateTime.now().millisecondsSinceEpoch}.xlsx');
    await File(out).writeAsBytes(bytes, flush: true);
    for (final r in list) { await d.update('s', {'exp': 1}, where: 'id = ?', whereArgs: [r['id']]); }
    return 'સેવ થઈ: $out';
  }
}
