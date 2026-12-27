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

  static Future<String> importXlsx() async {
    final f = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['xlsx']);
    if (f == null || f.files.single.path == null) return 'રદ કર્યું.';
    final wb = xl.Excel.decodeBytes(await File(f.files.single.path!).readAsBytes());
    final sh = wb.tables[wb.tables.keys.first]!;
    final d = await get;
    int n = 0;
    await d.transaction((tx) async {
      await tx.delete('s');
      for (int i = 1; i < sh.rows.length; i++) {
        final r = sh.rows[i];
        if (r.length < 4) continue;
        final h = r.length >= 5;
        final lc = (r[h ? 1 : 0]?.value?.toString() ?? '').trim().toUpperCase();
        final sk = (r[h ? 2 : 1]?.value?.toString() ?? '').trim().toUpperCase();
        final bt = (r[h ? 3 : 2]?.value?.toString() ?? '').trim().toUpperCase();
        final qt = double.tryParse((r[h ? 4 : 3]?.value?.toString() ?? '').trim());
        if (lc.isEmpty || sk.isEmpty || qt == null) continue;
        final ps = lc.split('-');
        await tx.insert('s', {
          'rm': h ? normRoom('${r[0]?.value ?? ''}') : normRoom(ps[0]),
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
    final sh = ex[ex.getDefaultSheet()!];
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
    final dir = Directory('/storage/emulated/0/Download');
    final out = p.join(dir.existsSync() ? dir.path : await getDatabasesPath(), 'WMS_${DateTime.now().millisecondsSinceEpoch}.xlsx');
    await File(out).writeAsBytes(ex.encode()!, flush: true);
    for (final r in list) {
      await d.update('s', {'exp': 1}, where: 'id = ?', whereArgs: [r['id']]);
    }
    return 'સેવ થઈ: $out';
  }
}
