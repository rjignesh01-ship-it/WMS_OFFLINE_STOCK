import 'dart:io';
import 'package:excel/excel.dart' as xl;
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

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

  static String _cellStr(List<xl.Data?> r, int idx) {
    if (idx < 0 || idx >= r.length) return '';
    final v = r[idx]?.value;
    return v == null ? '' : v.toString().trim();
  }

  static Future<String> importXlsx() async {
    final f = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['xlsx']);
    if (f == null || f.files.isEmpty) return 'રદ કર્યું.';
    final path = f.files.first.path;
    if (path == null || path.isEmpty) return 'ફાઇલનો પાથ મળ્યો નહીં.';
    final wb = xl.Excel.decodeBytes(await File(path).readAsBytes());
    if (wb.tables.isEmpty) return 'Excel માં કોઈ શીટ મળી નહીં.';
    xl.Sheet? sh;
    for (final entry in wb.tables.entries) {
      if (entry.value.rows.length > 1) {
        sh = entry.value;
        break;
      }
    }
    sh ??= wb.tables.values.first;
    final d = await get;
    int n = 0;
    await d.transaction((tx) async {
      await tx.delete('s');
      for (int i = 1; i < sh!.rows.length; i++) {
        final r = sh.rows[i];
        if (r.length < 4) continue;
        final h = r.length >= 5;
        final lc = _cellStr(r, h ? 1 : 0).toUpperCase();
        final sk = _cellStr(r, h ? 2 : 1).toUpperCase();
        final bt = _cellStr(r, h ? 3 : 2).toUpperCase();
        final qRaw = _cellStr(r, h ? 4 : 3).replaceAll(',', '');
        final qt = double.tryParse(qRaw);
        if (lc.isEmpty || sk.isEmpty || qt == null) continue;
        final ps = lc.split('-');
        final rmRaw = h ? _cellStr(r, 0) : (ps.isNotEmpty ? ps[0] : 'CR1');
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
    final defSheet = ex.getDefaultSheet() ?? 'Sheet1';
    final sh = ex[defSheet];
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
