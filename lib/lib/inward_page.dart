import 'package:flutter/material.dart';
import 'db.dart';
import 'pin_page.dart';

class InwardPage extends StatefulWidget {
  const InwardPage({super.key});
  @override
  State<InwardPage> createState() => _InwardPageState();
}

class _InwardPageState extends State<InwardPage> {
  final poC = TextEditingController(), vehC = TextEditingController(), delC = TextEditingController(), l4C = TextEditingController(), nbC = TextEditingController(), qtyC = TextEditingController(text: '0');
  String rm = 'CR1';
  String? selSku, selBat, selLoc;
  bool customBat = false, damaged = false, busy = false;
  List<String> skus = [], locs = [];
  Map<String, String> descs = {};
  Map<String, List<String>> bats = {};

  @override
  void initState() { super.initState(); loadMaster(); }

  Future<void> loadMaster() async {
    final d = await Db.get;
    final res = await d.rawQuery('SELECT sku, dsc, bat FROM s ORDER BY sku, bat');
    final sSet = <String>{};
    final dMap = <String, String>{};
    final bMap = <String, List<String>>{};
    for (final r in res) {
      final k = '${r['sku'] ?? ''}'.trim();
      if (k.isEmpty) continue;
      sSet.add(k);
      final ds = '${r['dsc'] ?? ''}'.trim();
      if (ds.isNotEmpty && ds != '#N/A' && !dMap.containsKey(k)) dMap[k] = ds;
      final bt = '${r['bat'] ?? ''}'.trim().toUpperCase();
      final bl = bMap.putIfAbsent(k, () => <String>[]);
      if (bt.isNotEmpty && !bl.contains(bt)) bl.add(bt);
    }
    skus = sSet.toList()..sort(); descs = dMap; bats = bMap;
    if (selSku == null && skus.isNotEmpty) selSku = skus.first;
    _syncBat();
    await loadLocs();
  }

  void _syncBat() {
    final bl = selSku == null ? <String>[] : (bats[selSku!] ?? <String>[]);
    selBat = bl.isNotEmpty ? bl.first : null;
    customBat = bl.isEmpty;
  }

  Future<void> loadLocs() async {
    final d = await Db.get;
    final res = await d.rawQuery('SELECT DISTINCT loc FROM s WHERE rm = ?', [rm]);
    final list = res.map((e) => '${e['loc'] ?? ''}'.trim().toUpperCase()).where((l) => l.isNotEmpty && !l.contains('OVER_FLOW') && !l.contains('OVERFLOW')).toList()..sort(natCmp);
    if (!mounted) return;
    setState(() { locs = list; if (selLoc == null || !locs.contains(selLoc)) selLoc = locs.isNotEmpty ? locs.first : null; });
  }

  void stepQty(double delta) {
    final nxt = (double.tryParse(qtyC.text.trim()) ?? 0) + delta;
    qtyC.text = (nxt < 0 ? 0 : nxt).toStringAsFixed(0);
    setState(() {});
  }

  Future<void> confirmInward() async {
    if (selSku == null || selLoc == null || selLoc!.isEmpty) return;
    final qv = double.tryParse(qtyC.text.trim()) ?? 0;
    final bv = customBat ? nbC.text.trim().toUpperCase() : (selBat ?? '').trim().toUpperCase();
    if (qv <= 0 || bv.isEmpty) return;
    setState(() => busy = true);
    try {
      final d = await Db.get;
      final ps = selLoc!.split('-');
      await d.insert('s', {'rm': rm, 'fl': ps.length >= 2 ? ps[1].trim().toUpperCase() : 'A0', 'loc': selLoc!, 'sku': selSku!, 'dsc': descs[selSku!] ?? '', 'bat': bv, 'qty': qv, 'ok': damaged ? 'NO' : 'YES', 'psku': damaged ? selSku! : null, 'pbat': damaged ? bv : null, 'pqty': damaged ? qv : null, 'chk': 1, 'exp': 0});
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Saved: $selSku | $bv -> $rm / $selLoc (${qv.toStringAsFixed(0)} pcs)')));
        Navigator.pop(context);
      }
    } finally { if (mounted) setState(() => busy = false); }
  }

  @override
  Widget build(BuildContext context) {
    final q = l4C.text.trim().toUpperCase();
    final filtered = q.isEmpty ? skus : skus.where((s) => s.toUpperCase().contains(q)).toList();
    if (selSku != null && !filtered.contains(selSku)) filtered.insert(0, selSku!);
    final bl = selSku == null ? <String>[] : (bats[selSku!] ?? <String>[]);
    final bdr = OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.grey.shade300));
    final card = BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.grey.shade200));
    const roomItems = [DropdownMenuItem(value: 'CR1', child: Text('CR1')), DropdownMenuItem(value: 'CR2', child: Text('CR2')), DropdownMenuItem(value: 'D1', child: Text('DRY'))];
    return Scaffold(
      backgroundColor: const Color(0xFFF3F6F6),
      appBar: AppBar(backgroundColor: Colors.white, foregroundColor: const Color(0xFF132A2E), elevation: 0, title: const Text('JR WMS // Stock Inward', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800))),
      body: ListView(padding: const EdgeInsets.all(14), children: [
        TextField(controller: poC, decoration: InputDecoration(filled: true, fillColor: Colors.white, prefixIcon: const Icon(Icons.receipt_long_outlined), hintText: 'PO-884021 // Vendor Name', border: bdr, enabledBorder: bdr, isDense: true)),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: TextField(controller: vehC, decoration: InputDecoration(filled: true, fillColor: Colors.white, labelText: 'Vehicle Number', border: bdr, enabledBorder: bdr, isDense: true))),
          const SizedBox(width: 8),
          Expanded(child: TextField(controller: delC, decoration: InputDecoration(filled: true, fillColor: Colors.white, labelText: 'Delivery Number', border: bdr, enabledBorder: bdr, isDense: true))),
        ]),
        const SizedBox(height: 10),
        DropdownButtonFormField<String>(value: rm, decoration: InputDecoration(filled: true, fillColor: Colors.white, labelText: '1. Room (CR1 / CR2 / DRY)', border: bdr, enabledBorder: bdr, isDense: true), items: roomItems, onChanged: (v) { if (v != null) { rm = v; loadLocs(); } }),
        const SizedBox(height: 10),
        TextField(controller: l4C, onChanged: (_) => setState(() {}), decoration: InputDecoration(filled: true, fillColor: Colors.white, prefixIcon: const Icon(Icons.qr_code_2), hintText: 'Search SKU / Last 4 Digits', border: bdr, enabledBorder: bdr, isDense: true)),
        const SizedBox(height: 10),
        Container(padding: const EdgeInsets.all(12), decoration: card, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          DropdownButtonFormField<String>(value: selSku, isExpanded: true, decoration: const InputDecoration(labelText: '2. SKU', border: OutlineInputBorder(), isDense: true), items: filtered.map((s) => DropdownMenuItem(value: s, child: Text(s, style: const TextStyle(fontWeight: FontWeight.w700)))).toList(), onChanged: (v) => setState(() { selSku = v; _syncBat(); })),
          const SizedBox(height: 8),
          TextFormField(key: ValueKey('inw_dsc_${selSku ?? ''}'), initialValue: selSku == null ? '' : (descs[selSku!] ?? ''), readOnly: true, enabled: false, decoration: const InputDecoration(labelText: '3. Description', border: OutlineInputBorder(), isDense: true)),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(value: customBat ? newBat : (bl.contains(selBat) ? selBat : null), isExpanded: true, decoration: const InputDecoration(labelText: '4. Batch', border: OutlineInputBorder(), isDense: true), items: [...bl.map((x) => DropdownMenuItem<String>(value: x, child: Text(x))), const DropdownMenuItem<String>(value: newBat, child: Text('+ નવો Batch ટાઇપ કરો'))], onChanged: (v) => setState(() { if (v == newBat) { customBat = true; } else { customBat = false; selBat = v; } })),
          if (customBat) ...[const SizedBox(height: 8), TextField(controller: nbC, decoration: const InputDecoration(labelText: 'નવો Batch નંબર લખો', border: OutlineInputBorder(), isDense: true))],
        ])),
        const SizedBox(height: 10),
        DropdownButtonFormField<String>(value: selLoc, isExpanded: true, decoration: InputDecoration(filled: true, fillColor: Colors.white, labelText: '5. Location (${locs.length})', border: bdr, enabledBorder: bdr, isDense: true), items: locs.map((l) => DropdownMenuItem(value: l, child: Text(l))).toList(), onChanged: (v) => setState(() => selLoc = v)),
        const SizedBox(height: 10),
        Container(padding: const EdgeInsets.all(12), decoration: card, child: Row(children: [
          IconButton.outlined(onPressed: () => stepQty(-1), icon: const Icon(Icons.remove)),
          Expanded(child: TextField(controller: qtyC, textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800), keyboardType: const TextInputType.numberWithOptions(decimal: true), onChanged: (_) => setState(() {}), decoration: const InputDecoration(labelText: 'Received Quantity', border: OutlineInputBorder(), isDense: true))),
          IconButton.outlined(onPressed: () => stepQty(1), icon: const Icon(Icons.add)),
        ])),
        const SizedBox(height: 10),
        Container(decoration: card, child: SwitchListTile(title: const Text('Damaged / Defective Items', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)), value: damaged, activeThumbColor: brandTeal, onChanged: (v) => setState(() => damaged = v))),
        const SizedBox(height: 14),
        FilledButton(style: FilledButton.styleFrom(backgroundColor: brandTeal, minimumSize: const Size.fromHeight(48)), onPressed: busy ? null : confirmInward, child: Text('Confirm Inward (${qtyC.text.trim()} pcs) →', style: const TextStyle(fontWeight: FontWeight.w700))),
      ]),
    );
  }
}
