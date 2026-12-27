import 'dart:convert';
import 'dart:io';
import 'package:archive/archive.dart';
import 'package:excel/excel.dart' as xl;
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:xml/xml.dart';

const rooms = {'CR1': 'CR1 (C1)', 'CR2': 'CR2 (C2)', 'D1': 'D1 (Dry 1)'};
const floors = ['ALL', 'A0', 'A1', 'A2', 'A3', 'A4', 'A5'];
const newBat = '__NEW__';

String normRoom(String s) {
  final v = s.trim().toUpperCase();
  if (v == 'C1' || v == 'CR1') return 'CR1';
  if (v == 'C2' || v == 'CR2') return 'CR2';
  if (v == 'D1' || v == 'DR1') return 'D1';
  return v;
}

class Db {
  static Database? _d;
  static Future<Database> get get async => _d ??= await openDatabase(
    p.join(await getDatabasesPath(), 'wms_v3.db'),
    version: 1,
    onCreate: (d, _) => d.execute(
      'CREATE TABLE s (id INTEGER PRIMARY KEY AUTOINCREMENT, rm TEXT, fl TEXT, loc TEXT, sku TEXT, bat TEXT, qty REAL, ok TEXT, psku TEXT, pbat TEXT, pqty REAL, chk INTEGER DEFAULT 0, exp INTEGER DEFAULT 0)',
    ),
  );

  static int _colIdx(String ref) {
    int col = 0;
    for (final ch in ref.toUpperCase().codeUnits) {
      if (ch >= 65 && ch <= 90) {
        col = col * 26 + (ch - 64);
      } else {
        break;
      }
    }
    return col > 0 ? col - 1 : -1;
  }

  static List<List<String>> _readXlsxRows(List<int> bytes) {
    final zip = ZipDecoder().decodeBytes(bytes);
    ArchiveFile? sharedFile;
    ArchiveFile? sheetFile;
    for (final f in zip.files) {
      final name = f.name.toLowerCase();
      if (name == 'xl/sharedstrings.xml') sharedFile = f;
      if (sheetFile == null && name.startsWith('xl/worksheets/sheet') && name.endsWith('.xml')) {
        sheetFile = f;
      }
    }
    final shared = <String>[];
    if (sharedFile != null) {
      final raw = sharedFile.content as List<int>;
      final doc = XmlDocument.parse(utf8.decode(raw, allowMalformed: true));
      for (final si in doc.findAllElements('si')) {
        shared.add(si.findAllElements('t').map((t) => t.innerText).join());
      }
    }
    if (sheetFile == null) return [];
    final sRaw = sheetFile.content as List<int>;
    final sDoc = XmlDocument.parse(utf8.decode(sRaw, allowMalformed: true));
    final out = <List<String>>[];
    for (final row in sDoc.findAllElements('row')) {
      final cells = <int, String>{};
      int maxCol = -1;
      for (final c in row.findAllElements('c')) {
        final ref = c.getAttribute('r') ?? '';
        final idx = ref.isNotEmpty ? _colIdx(ref) : (maxCol + 1);
        if (idx < 0) continue;
        if (idx > maxCol) maxCol = idx;
        final t = c.getAttribute('t') ?? '';
        String val = '';
        if (t == 's') {
          final vEl = c.findElements('v').firstOrNull;
          final sIdx = int.tryParse(vEl?.innerText.trim() ?? '') ?? -1;
          if (sIdx >= 0 && sIdx < shared.length) val = shared[sIdx];
        } else if (t == 'inlineStr') {
          val = c.findAllElements('t').map((x) => x.innerText).join();
        } else {
          val = c.findElements('v').firstOrNull?.innerText ?? '';
        }
        cells[idx] = val.trim();
      }
      if (maxCol >= 0) {
        out.add(List.generate(maxCol + 1, (i) => cells[i] ?? ''));
      }
    }
    return out;
  }

  static Future<String> importXlsx() async {
    final f = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['xlsx']);
    if (f == null || f.files.isEmpty) return 'રદ કર્યું.';
    final path = f.files.first.path;
    if (path == null || path.isEmpty) return 'ફાઇલનો પાથ મળ્યો નહીં.';
    final rows = _readXlsxRows(await File(path).readAsBytes());
    if (rows.length <= 1) return 'Excel માં ડેટા મળ્યો નહીં.';
    final d = await get;
    int n = 0;
    await d.transaction((tx) async {
      await tx.delete('s');
      for (int i = 1; i < rows.length; i++) {
        final r = rows[i];
        if (r.length < 4) continue;
        final h = r.length >= 5;
        final lc = r[h ? 1 : 0].trim().toUpperCase();
        final sk = r[h ? 2 : 1].trim().toUpperCase();
        final bt = r[h ? 3 : 2].trim().toUpperCase();
        final qt = double.tryParse(r[h ? 4 : 3].replaceAll(',', '').trim());
        if (lc.isEmpty || sk.isEmpty || qt == null) continue;
        final ps = lc.split('-');
        final rmRaw = h ? r[0] : (ps.isNotEmpty ? ps[0] : 'CR1');
        await tx.insert('s', {
          'rm': normRoom(rmRaw),
          'fl': ps.length >= 2 ? ps[1].trim() : 'A0',
          'loc': lc, 'sku': sk, 'bat': bt, 'qty': qt, 'chk': 0, 'exp': 0,
        });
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
    sh.appendRow(['Room', 'Line_Floor', 'Location', 'Physical_Stock', 'SKU', 'Batch', 'Qty', 'Physical_SKU', 'Physical_Batch', 'Physical_Qty'].map((x) => xl.TextCellValue(x)).toList());
    for (final r in list) {
      final y = r['ok'] == 'YES';
      sh.appendRow([
        xl.TextCellValue('${r['rm']}'), xl.TextCellValue('${r['fl']}'), xl.TextCellValue('${r['loc']}'),
        xl.TextCellValue(y ? 'Yes' : 'No'), xl.TextCellValue('${r['sku']}'), xl.TextCellValue('${r['bat']}'),
        xl.DoubleCellValue((r['qty'] as num).toDouble()),
        xl.TextCellValue(y ? '' : '${r['psku'] ?? ''}'),
        xl.TextCellValue(y ? '' : '${r['pbat'] ?? ''}'),
        y || r['pqty'] == null ? xl.TextCellValue('') : xl.DoubleCellValue((r['pqty'] as num).toDouble()),
      ]);
    }
    final bytes = ex.encode();
    if (bytes == null) return 'Excel ફાઇલ બની શકી નહીં.';
    final dir = Directory('/storage/emulated/0/Download');
    final out = p.join(dir.existsSync() ? dir.path : await getDatabasesPath(), 'WMS_${DateTime.now().millisecondsSinceEpoch}.xlsx');
    await File(out).writeAsBytes(bytes, flush: true);
    for (final r in list) {
      await d.update('s', {'exp': 1}, where: 'id = ?', whereArgs: [r['id']]);
    }
    return 'સેવ થઈ: $out';
  }
}
