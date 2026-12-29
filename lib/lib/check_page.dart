import 'package:flutter/material.dart';
import 'db.dart';
import 'pin_page.dart';

class CheckPage extends StatefulWidget {
  const CheckPage({super.key});
  @override
  State<CheckPage> createState() => _CheckPageState();
}

class _CheckPageState extends State<CheckPage> {
  String rm = 'CR1', fl = 'ALL';
  String? loc;
  List<String> fOpts = ['ALL'], skus = [];
  List<Map<String, dynamic>> locs = [], rows = [];
  Map<String, List<String>> bats = {};
  Map<String, String> descs = {};
  bool busy = false;

  @override
  void initState() { super.initState(); loadAll(); }

  Future<void> loadAll() async {
    final d = await Db.get;
    final sb = await d.rawQuery('SELECT DISTINCT sku, dsc, bat FROM s ORDER BY sku, bat');
    final ss = <String>{};
    final bm = <String, List<String>>{};
    final dm = <String, String>{};
    for (final r in sb) {
      final k = '${r['sku']}', bt = '${r['bat']}', ds = '${r['dsc'] ?? ''}'.trim();
      ss.add(k);
      if (ds.isNotEmpty && !dm.containsKey(k)) dm[k] = ds;
      final l = bm.putIfAbsent(k, () => <String>[]);
      if (bt.isNotEmpty && !l.contains(bt)) l.add(bt);
    }
    skus = ss.toList()..sort(); bats = bm; descs = dm;
    await loadLocs();
  }

  Future<void> loadLocs() async {
    final d = await Db.get;
    final fr = await d.rawQuery('SELECT DISTINCT fl FROM s WHERE rm = ?', [rm]);
    final dyn = fr.map((e) => '${e['fl'] ?? ''}'.trim()).where((e) => e.isNotEmpty).toList()..sort(natCmp);
    fOpts = ['ALL', ...dyn];
    if (!fOpts.contains(fl)) fl = fOpts.first;
    final res = await d.rawQuery(fl == 'ALL' ? 'SELECT loc, COUNT(*) t, SUM(chk) c FROM s WHERE rm = ? GROUP BY loc' : 'SELECT loc, COUNT(*) t, SUM(chk) c FROM s WHERE rm = ? AND fl = ? GROUP BY loc', fl == 'ALL' ? [rm] : [rm, fl]);
    locs = res.map((e) => Map<String, dynamic>.from(e)).toList()..sort((a, b) => natCmp('${a['loc']}', '${b['loc']}'));
    if (loc == null || !locs.any((e) => e['loc'] == loc)) loc = locs.isNotEmpty ? '${locs.first['loc']}' : null;
    rows = loc == null ? [] : await d.query('s', where: 'rm = ? AND loc = ?', whereArgs: [rm, loc], orderBy: 'id');
    if (mounted) setState(() {});
  }

  Future<void> exp() async {
    setState(() => busy = true);
    try {
      final m = await Db.exportXlsx();
      await loadLocs();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
    } finally { if (mounted) setState(() => busy = false); }
  }

  @override
  Widget build(BuildContext context) {
    final done = rows.where((r) => r['chk'] == 1).length;
    const b = OutlineInputBorder();
    return Scaffold(
      appBar: AppBar(title: const Text('Stock Check'), backgroundColor: brandTeal, foregroundColor: Colors.white, actions: [IconButton(onPressed: busy ? null : exp, icon: const Icon(Icons.download))]),
      body: busy ? const Center(child: CircularProgressIndicator()) : Column(children: [
        Padding(padding: const EdgeInsets.all(8), child: Row(children: [
          Expanded(child: DropdownButtonFormField<String>(value: rm, decoration: const InputDecoration(labelText: 'Room', border: b, isDense: true), items: rooms.entries.map((e) => DropdownMenuItem(value: e.key, child: Text(e.value))).toList(), onChanged: (v) { if (v != null) { rm = v; fl = 'ALL'; loadLocs(); } })),
          const SizedBox(width: 8),
          Expanded(child: DropdownButtonFormField<String>(value: fl, decoration: const InputDecoration(labelText: 'Line/Floor', border: b, isDense: true), items: fOpts.map((f) => DropdownMenuItem(value: f, child: Text(f))).toList(), onChanged: (v) { if (v != null) { fl = v; loadLocs(); } })),
        ])),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: DropdownButtonFormField<String>(value: loc, isExpanded: true, decoration: InputDecoration(labelText: 'Location (${locs.length})', border: b, isDense: true), items: locs.map((e) => DropdownMenuItem(value: '${e['loc']}', child: Text('${e['loc']} (${e['c'] ?? 0}/${e['t']})'))).toList(), onChanged: (v) { loc = v; loadLocs(); })),
        if (loc != null) Container(width: double.infinity, margin: const EdgeInsets.all(8), padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: brandTeal.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(10)), child: Text('$loc  [$done/${rows.length}]', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: brandTeal))),
        Expanded(child: ListView.builder(padding: const EdgeInsets.symmetric(horizontal: 8), itemCount: rows.length, itemBuilder: (_, i) => _Card(key: ValueKey(rows[i]['id']), r: rows[i], skus: skus, bats: bats, descs: descs, onSave: loadLocs))),
      ]),
    );
  }
}

class _Card extends StatefulWidget {
  final Map<String, dynamic> r;
  final List<String> skus;
  final Map<String, List<String>> bats;
  final Map<String, String> descs;
  final Future<void> Function() onSave;
  const _Card({super.key, required this.r, required this.skus, required this.bats, required this.descs, required this.onSave});
  @override
  State<_Card> createState() => _CardState();
}

class _CardState extends State<_Card> {
  late bool yes = widget.r['ok'] != 'NO', custom = false;
  late String sku = '${yes ? widget.r['sku'] : (widget.r['psku'] ?? widget.r['sku'])}', bat = '${yes ? widget.r['bat'] : (widget.r['pbat'] ?? widget.r['bat'])}';
  final l4 = TextEditingController(), nb = TextEditingController();
  late final qty = TextEditingController(text: '${yes ? widget.r['qty'] : (widget.r['pqty'] ?? widget.r['qty'])}');
  void step(double d) { final n = (double.tryParse(qty.text.trim()) ?? 0) + d; qty.text = '${n < 0 ? 0 : n}'; setState(() {}); }
  Future<void> save() async {
    final d = await Db.get;
    final bv = custom ? nb.text.trim().toUpperCase() : bat.trim().toUpperCase();
    final qv = double.tryParse(qty.text.trim()) ?? (widget.r['qty'] as num).toDouble();
    await d.update('s', {'ok': yes ? 'YES' : 'NO', 'psku': yes ? null : sku, 'pbat': yes ? null : bv, 'pqty': yes ? null : qv, 'chk': 1, 'exp': 0}, where: 'id = ?', whereArgs: [widget.r['id']]);
    await widget.onSave();
  }
  @override
  Widget build(BuildContext context) {
    final q = l4.text.trim().toUpperCase();
    final sl = q.isEmpty ? List<String>.from(widget.skus) : widget.skus.where((s) => s.endsWith(q)).toList();
    if (!sl.contains(sku)) sl.insert(0, sku);
    final bl = List<String>.from(widget.bats[sku] ?? <String>[]);
    if (!custom && bat.isNotEmpty && !bl.contains(bat)) bl.insert(0, bat);
    const b = OutlineInputBorder();
    return Card(margin: const EdgeInsets.only(bottom: 10), child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        const Text('1. Physical Stock:', style: TextStyle(fontWeight: FontWeight.bold)), const Spacer(),
        ChoiceChip(label: const Text('Yes'), selected: yes, onSelected: (_) => setState(() { yes = true; custom = false; sku = '${widget.r['sku']}'; bat = '${widget.r['bat']}'; qty.text = '${widget.r['qty']}'; })),
        const SizedBox(width: 6),
        ChoiceChip(label: const Text('No'), selected: !yes, onSelected: (_) => setState(() => yes = false)),
      ]),
      const SizedBox(height: 8),
      if (yes) TextFormField(key: ValueKey('s${widget.r['id']}'), initialValue: '${widget.r['sku']}', enabled: false, decoration: const InputDecoration(labelText: '2. SKU', border: b, isDense: true))
      else ...[
        TextField(controller: l4, maxLength: 4, decoration: const InputDecoration(labelText: 'SKU ના છેલ્લા 4 અંક', counterText: '', border: b, isDense: true), onChanged: (_) => setState(() {})),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(value: sku, isExpanded: true, decoration: const InputDecoration(labelText: '2. SKU', border: b, isDense: true), items: sl.map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(), onChanged: (v) => setState(() { if (v != null) { sku = v; custom = false; final l = widget.bats[v] ?? <String>[]; bat = l.isNotEmpty ? l.first : ''; } })),
      ],
      const SizedBox(height: 8),
      TextFormField(key: ValueKey('d_${widget.r['id']}_$sku'), initialValue: widget.descs[sku] ?? (yes ? '${widget.r['dsc'] ?? ''}' : ''), readOnly: true, enabled: false, decoration: const InputDecoration(labelText: 'Description', border: b, isDense: true)),
      const SizedBox(height: 8),
      if (yes) TextFormField(key: ValueKey('b${widget.r['id']}'), initialValue: '${widget.r['bat']}', enabled: false, decoration: const InputDecoration(labelText: '3. Batch', border: b, isDense: true))
      else ...[
        DropdownButtonFormField<String>(value: custom ? newBat : (bl.contains(bat) ? bat : null), isExpanded: true, decoration: const InputDecoration(labelText: '3. Batch', border: b, isDense: true), items: [...bl.map((x) => DropdownMenuItem<String>(value: x, child: Text(x))), const DropdownMenuItem<String>(value: newBat, child: Text('+ નવો Batch ટાઇપ કરો'))], onChanged: (v) => setState(() { if (v == newBat) { custom = true; } else if (v != null) { custom = false; bat = v; } })),
        if (custom) ...[const SizedBox(height: 8), TextField(controller: nb, decoration: const InputDecoration(labelText: 'નવો Batch નંબર લખો', border: b, isDense: true))],
      ],
      const SizedBox(height: 8),
      Row(children: [if (!yes) IconButton.outlined(onPressed: () => step(-1), icon: const Icon(Icons.remove)), Expanded(child: TextField(controller: qty, enabled: !yes, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: '4. Qty', border: b, isDense: true))), if (!yes) IconButton.outlined(onPressed: () => step(1), icon: const Icon(Icons.add))]),
      const SizedBox(height: 10),
      FilledButton(style: FilledButton.styleFrom(backgroundColor: brandTeal), onPressed: save, child: Text(widget.r['chk'] == 1 ? 'Saved (Update)' : 'Save')),
    ])));
  }
}
