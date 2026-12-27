import 'package:flutter/material.dart';
import 'db.dart';

void main() => runApp(const MaterialApp(title: 'JR WMS SYSTEM', debugShowCheckedModeBanner: false, home: PinGate()));

class PinGate extends StatefulWidget {
  const PinGate({super.key});
  @override
  State<PinGate> createState() => _PinGateState();
}

class _PinGateState extends State<PinGate> {
  bool ready = false, unlocked = false, chg = false;
  final pC = TextEditingController(), mC = TextEditingController(), oC = TextEditingController(), nC = TextEditingController();
  String err = '';

  @override
  void initState() {
    super.initState();
    Db.getCfg('unlocked', '0').then((v) { if (mounted) setState(() { unlocked = v == '1'; ready = true; }); });
  }

  Future<void> unlock() async {
    if (pC.text.trim() == await Db.getCfg('pin', defaultPin)) {
      await Db.setCfg('unlocked', '1');
      if (mounted) setState(() { unlocked = true; err = ''; });
    } else { setState(() => err = 'ખોટો PIN છે.'); }
  }

  Future<void> reset() async {
    if (mC.text.trim() != ownerMobile) return setState(() => err = 'ફક્ત માલિકનો મોબાઇલ નંબર જ ચાલશે.');
    if (oC.text.trim() != ownerOtpCode) return setState(() => err = 'ખોટો Secret PIN છે.');
    final np = nC.text.trim();
    if (np.length != 8 || int.tryParse(np) == null) return setState(() => err = 'નવો PIN બરાબર 8 અંકનો રાખો.');
    await Db.setCfg('pin', np);
    await Db.setCfg('unlocked', '1');
    if (mounted) setState(() { unlocked = true; err = ''; });
  }

  @override
  Widget build(BuildContext context) {
    if (!ready) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (unlocked) return const StockPage();
    const b = OutlineInputBorder();
    return Scaffold(appBar: AppBar(title: const Text('JR WMS SYSTEM')), body: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(child: ChoiceChip(label: const Text('Enter Pin'), selected: !chg, onSelected: (_) => setState(() { chg = false; err = ''; }))),
        const SizedBox(width: 8),
        Expanded(child: ChoiceChip(label: const Text('Change Pin'), selected: chg, onSelected: (_) => setState(() { chg = true; err = ''; }))),
      ]),
      const SizedBox(height: 12),
      if (!chg) ...[
        TextField(controller: pC, maxLength: 8, obscureText: true, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: '8 અંકનો PIN નાખો', border: b)),
        FilledButton(onPressed: unlock, child: const Text('Unlock App')),
      ] else ...[
        TextField(controller: mC, maxLength: 10, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'મોબાઇલ નંબર', border: b)),
        TextField(controller: oC, maxLength: 8, obscureText: true, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Secret PIN (8 અંક)', border: b)),
        TextField(controller: nC, maxLength: 8, obscureText: true, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'નવો 8 અંકનો PIN', border: b)),
        FilledButton(onPressed: reset, child: const Text('Save New Pin')),
      ],
      if (err.isNotEmpty) Text(err, style: const TextStyle(color: Colors.red)),
    ])));
  }
}


class StockPage extends StatefulWidget {
  const StockPage({super.key});
  @override
  State<StockPage> createState() => _StockPageState();
}

class _StockPageState extends State<StockPage> {
  String rm = 'CR1', fl = 'ALL';
  String? loc;
  List<String> floorOpts = ['ALL'], skus = [];
  List<Map<String, dynamic>> locs = [], rows = [];
  Map<String, List<String>> bats = {};
  Map<String, String> descs = {};
  bool busy = false;

  @override
  void initState() { super.initState(); loadAll(); }

  Future<void> loadAll() async {
    final d = await Db.get;
    final sb = await d.rawQuery('SELECT DISTINCT sku, dsc, bat FROM s ORDER BY sku, bat');
    final sSet = <String>{};
    final bMap = <String, List<String>>{};
    final dMap = <String, String>{};
    for (final r in sb) {
      final k = '${r['sku']}', b = '${r['bat']}', ds = '${r['dsc'] ?? ''}'.trim();
      sSet.add(k);
      if (ds.isNotEmpty && !dMap.containsKey(k)) dMap[k] = ds;
      final l = bMap.putIfAbsent(k, () => <String>[]);
      if (b.isNotEmpty && !l.contains(b)) l.add(b);
    }
    skus = sSet.toList()..sort();
    bats = bMap;
    descs = dMap;
    await loadLocs();
  }

  Future<void> loadLocs() async {
    final d = await Db.get;
    final flRes = await d.rawQuery('SELECT DISTINCT fl FROM s WHERE rm = ?', [rm]);
    final dyn = flRes.map((e) => '${e['fl'] ?? ''}'.trim()).where((e) => e.isNotEmpty).toList()..sort(natCmp);
    floorOpts = ['ALL', ...dyn];
    if (!floorOpts.contains(fl)) fl = floorOpts.first;
    final w = fl == 'ALL' ? 'rm = ?' : 'rm = ? AND fl = ?';
    final res = await d.rawQuery('SELECT loc, COUNT(*) t, SUM(chk) c FROM s WHERE $w GROUP BY loc', fl == 'ALL' ? [rm] : [rm, fl]);
    locs = res.map((e) => Map<String, dynamic>.from(e)).toList()..sort((a, b) => natCmp('${a['loc']}', '${b['loc']}'));
    if (loc == null || !locs.any((e) => e['loc'] == loc)) loc = locs.isNotEmpty ? '${locs.first['loc']}' : null;
    rows = loc == null ? [] : await d.query('s', where: 'rm = ? AND loc = ?', whereArgs: [rm, loc], orderBy: 'id');
    if (mounted) setState(() {});
  }

  Future<void> runTask(Future<String> Function() fn, bool reloadMaster) async {
    setState(() => busy = true);
    try {
      final m = await fn();
      if (reloadMaster) { await loadAll(); } else { await loadLocs(); }
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('એરર: $e')));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final done = rows.where((r) => r['chk'] == 1).length;
    return Scaffold(
      appBar: AppBar(title: const Text('JR WMS SYSTEM'), actions: [
        IconButton(onPressed: busy ? null : () => runTask(Db.importXlsx, true), icon: const Icon(Icons.upload_file)),
        IconButton(onPressed: busy ? null : () => runTask(Db.exportXlsx, false), icon: const Icon(Icons.download)),
      ]),
      body: busy ? const Center(child: CircularProgressIndicator()) : Column(children: [
        Padding(padding: const EdgeInsets.all(8), child: Row(children: [
          Expanded(child: DropdownButtonFormField<String>(value: rm, decoration: const InputDecoration(labelText: 'Room', border: OutlineInputBorder(), isDense: true), items: rooms.entries.map((e) => DropdownMenuItem(value: e.key, child: Text(e.value))).toList(), onChanged: (v) { if (v != null) { rm = v; fl = 'ALL'; loadLocs(); } })),
          const SizedBox(width: 8),
          Expanded(child: DropdownButtonFormField<String>(value: fl, decoration: const InputDecoration(labelText: 'Line/Floor', border: OutlineInputBorder(), isDense: true), items: floorOpts.map((f) => DropdownMenuItem(value: f, child: Text(f))).toList(), onChanged: (v) { if (v != null) { fl = v; loadLocs(); } })),
        ])),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: DropdownButtonFormField<String>(value: loc, isExpanded: true, decoration: InputDecoration(labelText: 'Location (${locs.length})', border: const OutlineInputBorder(), isDense: true), items: locs.map((e) => DropdownMenuItem(value: '${e['loc']}', child: Text('${e['loc']} (${e['c'] ?? 0}/${e['t']})'))).toList(), onChanged: (v) { loc = v; loadLocs(); })),
        if (loc != null) Container(width: double.infinity, margin: const EdgeInsets.all(8), padding: const EdgeInsets.all(8), color: Colors.indigo.shade50, child: Text('$loc  [$done/${rows.length}]', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
        Expanded(child: ListView.builder(padding: const EdgeInsets.symmetric(horizontal: 8), itemCount: rows.length, itemBuilder: (_, i) => ItemCard(key: ValueKey(rows[i]['id']), r: rows[i], skus: skus, bats: bats, descs: descs, onSave: loadLocs))),
      ]),
    );
  }
}

class ItemCard extends StatefulWidget {
  final Map<String, dynamic> r;
  final List<String> skus;
  final Map<String, List<String>> bats;
  final Map<String, String> descs;
  final Future<void> Function() onSave;
  const ItemCard({super.key, required this.r, required this.skus, required this.bats, required this.descs, required this.onSave});
  @override
  State<ItemCard> createState() => _ItemCardState();
}

class _ItemCardState extends State<ItemCard> {
  late bool yes = widget.r['ok'] != 'NO', custom = false;
  late String sku = '${yes ? widget.r['sku'] : (widget.r['psku'] ?? widget.r['sku'])}';
  late String bat = '${yes ? widget.r['bat'] : (widget.r['pbat'] ?? widget.r['bat'])}';
  final l4 = TextEditingController(), nb = TextEditingController();
  late final qty = TextEditingController(text: '${yes ? widget.r['qty'] : (widget.r['pqty'] ?? widget.r['qty'])}');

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
    final curDesc = widget.descs[sku] ?? (yes ? '${widget.r['dsc'] ?? ''}' : '');
    const bdr = OutlineInputBorder();
    return Card(child: Padding(padding: const EdgeInsets.all(10), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        const Text('1. Physical Stock:', style: TextStyle(fontWeight: FontWeight.bold)),
        const Spacer(),
        ChoiceChip(label: const Text('Yes'), selected: yes, onSelected: (v) => setState(() { yes = true; custom = false; sku = '${widget.r['sku']}'; bat = '${widget.r['bat']}'; qty.text = '${widget.r['qty']}'; })),
        const SizedBox(width: 6),
        ChoiceChip(label: const Text('No'), selected: !yes, onSelected: (v) => setState(() => yes = false)),
      ]),
      const SizedBox(height: 8),
      if (yes) TextFormField(key: ValueKey('s${widget.r['id']}'), initialValue: '${widget.r['sku']}', enabled: false, decoration: const InputDecoration(labelText: '2. SKU', border: bdr, isDense: true))
      else ...[
        TextField(controller: l4, maxLength: 4, decoration: const InputDecoration(labelText: 'SKU ના છેલ્લા 4 અંક', counterText: '', border: bdr, isDense: true), onChanged: (v) => setState(() {})),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(value: sku, isExpanded: true, decoration: const InputDecoration(labelText: '2. SKU', border: bdr, isDense: true), items: sl.map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(), onChanged: (v) => setState(() { if (v != null) { sku = v; custom = false; final l = widget.bats[v] ?? <String>[]; bat = l.isNotEmpty ? l.first : ''; } })),
      ],
      const SizedBox(height: 8),
      TextFormField(key: ValueKey('d_${widget.r['id']}_$sku'), initialValue: curDesc, readOnly: true, enabled: false, decoration: const InputDecoration(labelText: 'Description', border: bdr, isDense: true)),
      const SizedBox(height: 8),
      if (yes) TextFormField(key: ValueKey('b${widget.r['id']}'), initialValue: '${widget.r['bat']}', enabled: false, decoration: const InputDecoration(labelText: '3. Batch', border: bdr, isDense: true))
      else ...[
        DropdownButtonFormField<String>(value: custom ? newBat : (bl.contains(bat) ? bat : null), isExpanded: true, decoration: const InputDecoration(labelText: '3. Batch', border: bdr, isDense: true), items: [...bl.map((b) => DropdownMenuItem(value: b, child: Text(b))), const DropdownMenuItem(value: newBat, child: Text('+ નવો Batch ટાઇપ કરો'))], onChanged: (v) => setState(() { if (v == newBat) { custom = true; } else if (v != null) { custom = false; bat = v; } })),
        if (custom) ...[const SizedBox(height: 8), TextField(controller: nb, decoration: const InputDecoration(labelText: 'નવો Batch નંબર લખો', border: bdr, isDense: true))],
      ],
      const SizedBox(height: 8),
      TextField(controller: qty, enabled: !yes, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: '4. Qty', border: bdr, isDense: true)),
      const SizedBox(height: 8),
      FilledButton(onPressed: save, child: Text(widget.r['chk'] == 1 ? 'Saved (Update)' : 'Save')),
    ])));
  }
}
