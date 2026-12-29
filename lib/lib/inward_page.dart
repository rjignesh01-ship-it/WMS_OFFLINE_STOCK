import 'package:flutter/material.dart';
import 'db.dart';
import 'pin_page.dart';

class InwardPage extends StatefulWidget {
  const InwardPage({super.key});
  @override
  State<InwardPage> createState() => _InwardPageState();
}

class _InwardPageState extends State<InwardPage> {
  final poC = TextEditingController(), vehC = TextEditingController(), delC = TextEditingController(), l4C = TextEditingController(), qtyC = TextEditingController(text: '0');
  List<String> skus = [];
  Map<String, String> descs = {}, firstBin = {};
  String? selSku;
  bool damaged = false, busy = false;

  @override
  void initState() { super.initState(); loadMaster(); }

  Future<void> loadMaster() async {
    final d = await Db.get;
    final res = await d.rawQuery('SELECT sku, dsc, loc FROM s ORDER BY sku, id');
    final sSet = <String>{};
    final dMap = <String, String>{}, bMap = <String, String>{};
    for (final r in res) {
      final k = '${r['sku'] ?? ''}'.trim();
      if (k.isEmpty) continue;
      sSet.add(k);
      final ds = '${r['dsc'] ?? ''}'.trim();
      if (ds.isNotEmpty && !dMap.containsKey(k)) dMap[k] = ds;
      bMap.putIfAbsent(k, () => '${r['loc'] ?? ''}');
    }
    if (!mounted) return;
    setState(() {
      skus = sSet.toList()..sort();
      descs = dMap;
      firstBin = bMap;
      if (selSku == null && skus.isNotEmpty) selSku = skus.first;
    });
  }

  void stepQty(double delta) {
    final nxt = (double.tryParse(qtyC.text.trim()) ?? 0) + delta;
    qtyC.text = (nxt < 0 ? 0 : nxt).toStringAsFixed(0);
    setState(() {});
  }

  Future<void> confirmInward() async {
    if (selSku == null) return;
    final qv = double.tryParse(qtyC.text.trim()) ?? 0;
    if (qv <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter valid Received Quantity.')));
      return;
    }
    setState(() => busy = true);
    try {
      final d = await Db.get;
      final bin = firstBin[selSku!] ?? 'CR1-A0-01';
      final ps = bin.split('-');
      final rm = ps.isNotEmpty ? normRoom(ps[0]) : 'CR1';
      final fl = ps.length >= 2 ? ps[1].trim().toUpperCase() : 'A0';
      final note = [
        if (poC.text.trim().isNotEmpty) 'PO:${poC.text.trim()}',
        if (vehC.text.trim().isNotEmpty) 'VEH:${vehC.text.trim()}',
        if (delC.text.trim().isNotEmpty) 'DEL:${delC.text.trim()}',
        if (damaged) 'DAMAGED',
      ].join(' ');
      await d.insert('s', {
        'rm': rm, 'fl': fl, 'loc': bin, 'sku': selSku!, 'dsc': descs[selSku!] ?? '',
        'bat': note.isEmpty ? 'INWARD' : note, 'qty': qv, 'ok': damaged ? 'NO' : 'YES',
        'psku': damaged ? selSku! : null, 'pbat': damaged ? note : null, 'pqty': damaged ? qv : null,
        'chk': 1, 'exp': 0,
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Inward saved: $selSku (${qv.toStringAsFixed(0)} pcs) -> Bin $bin')));
        Navigator.pop(context);
      }
    } finally { if (mounted) setState(() => busy = false); }
  }

  @override
  Widget build(BuildContext context) {
    final q = l4C.text.trim().toUpperCase();
    final filtered = q.isEmpty ? skus : skus.where((s) => s.toUpperCase().contains(q)).toList();
    if (selSku != null && !filtered.contains(selSku)) filtered.insert(0, selSku!);
    final curDesc = selSku == null ? '' : (descs[selSku!] ?? '');
    final curBin = selSku == null ? '-' : (firstBin[selSku!] ?? '-');
    final curQty = double.tryParse(qtyC.text.trim()) ?? 0;
    final bdr = OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.grey.shade300));
    return Scaffold(
      backgroundColor: const Color(0xFFF3F6F6),
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF132A2E),
        elevation: 0,
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('JR WMS // Stock Inward', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
          Text('Inward Receiving', style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
        ]),
      ),
      body: ListView(padding: const EdgeInsets.all(14), children: [
        TextField(controller: poC, decoration: InputDecoration(filled: true, fillColor: Colors.white, prefixIcon: const Icon(Icons.receipt_long_outlined), hintText: 'PO-884021 // Vendor Name', border: bdr, enabledBorder: bdr, isDense: true)),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: TextField(controller: vehC, decoration: InputDecoration(filled: true, fillColor: Colors.white, labelText: 'Vehicle Number', border: bdr, enabledBorder: bdr, isDense: true))),
          const SizedBox(width: 8),
          Expanded(child: TextField(controller: delC, decoration: InputDecoration(filled: true, fillColor: Colors.white, labelText: 'Delivery Number', border: bdr, enabledBorder: bdr, isDense: true))),
        ]),
        const SizedBox(height: 10),
        TextField(controller: l4C, onChanged: (_) => setState(() {}), decoration: InputDecoration(filled: true, fillColor: Colors.white, prefixIcon: const Icon(Icons.qr_code_2), suffixIcon: const Icon(Icons.qr_code_scanner), hintText: 'Search SKU / Last 4 Digits', border: bdr, enabledBorder: bdr, isDense: true)),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.grey.shade200)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            DropdownButtonFormField<String>(value: selSku, isExpanded: true, decoration: const InputDecoration(labelText: 'SKU', border: OutlineInputBorder(), isDense: true), items: filtered.map((s) => DropdownMenuItem(value: s, child: Text(s, style: const TextStyle(fontWeight: FontWeight.w700)))).toList(), onChanged: (v) => setState(() => selSku = v)),
            const SizedBox(height: 8),
            TextFormField(key: ValueKey('inw_dsc_${selSku ?? ''}'), initialValue: curDesc, readOnly: true, enabled: false, decoration: const InputDecoration(labelText: 'Description', border: OutlineInputBorder(), isDense: true)),
          ]),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.grey.shade200)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Received Quantity', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Row(children: [
              IconButton.outlined(onPressed: () => stepQty(-1), icon: const Icon(Icons.remove)),
              Expanded(child: TextField(controller: qtyC, textAlign: TextAlign.center, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800), keyboardType: const TextInputType.numberWithOptions(decimal: true), onChanged: (_) => setState(() {}), decoration: const InputDecoration(border: OutlineInputBorder(), isDense: true))),
              IconButton.outlined(onPressed: () => stepQty(1), icon: const Icon(Icons.add)),
            ]),
          ]),
        ),
        const SizedBox(height: 10),
        Container(
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.grey.shade200)),
          child: SwitchListTile(title: const Text('Damaged / Defective Items', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)), value: damaged, activeThumbColor: brandTeal, onChanged: (v) => setState(() => damaged = v)),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.grey.shade200)),
          child: Row(children: [const Icon(Icons.inventory_2_outlined, size: 18, color: brandTeal), const SizedBox(width: 8), Text('Assigned Storage: Bin $curBin', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700))]),
        ),
        const SizedBox(height: 14),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: brandTeal, minimumSize: const Size.fromHeight(48), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
          onPressed: busy ? null : confirmInward,
          child: Text('Confirm Inward (${curQty.toStringAsFixed(0)} pcs) →', style: const TextStyle(fontWeight: FontWeight.w700)),
        ),
      ]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: 0,
        onDestinationSelected: (_) => Navigator.pop(context),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.person_outline), label: 'Profile'),
          NavigationDestination(icon: Icon(Icons.settings_outlined), label: 'Setting'),
        ],
      ),
    );
  }
}
