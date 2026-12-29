import 'package:flutter/material.dart';
import 'db.dart';
import 'pin_page.dart';

class InventoryPage extends StatefulWidget {
  const InventoryPage({super.key});
  @override
  State<InventoryPage> createState() => _InventoryPageState();
}

class _InventoryPageState extends State<InventoryPage> {
  final qC = TextEditingController();
  String selRoom = 'ALL';
  List<Map<String, dynamic>> items = [];
  double totalQty = 0;
  int emptyBins = 0;
  bool busy = false;

  @override
  void initState() {
    super.initState();
    loadData();
  }

  Future<void> loadData() async {
    final d = await Db.get;
    final whereParts = <String>[];
    final args = <Object>[];
    if (selRoom != 'ALL') {
      whereParts.add('rm = ?');
      args.add(selRoom);
    }
    final q = qC.text.trim().toUpperCase();
    if (q.isNotEmpty) {
      whereParts.add('(UPPER(sku) LIKE ? OR UPPER(COALESCE(dsc, "")) LIKE ? OR UPPER(loc) LIKE ?)');
      args.addAll(['%$q%', '%$q%', '%$q%']);
    }
    final w = whereParts.isEmpty ? null : whereParts.join(' AND ');
    final res = await d.query('s', where: w, whereArgs: args.isEmpty ? null : args, orderBy: 'rm, loc, sku', limit: 250);
    double sum = 0;
    final empSet = <String>{};
    for (final r in res) {
      final qt = (r['qty'] as num?)?.toDouble() ?? 0;
      sum += qt;
      if (qt == 0 || '${r['sku']}'.toUpperCase().contains('EMPTY')) empSet.add('${r['loc']}');
    }
    if (!mounted) return;
    setState(() {
      items = res.map((e) => Map<String, dynamic>.from(e)).toList();
      totalQty = sum;
      emptyBins = empSet.length;
    });
  }

  Future<void> exportNow() async {
    setState(() => busy = true);
    try {
      final msg = await Db.exportXlsx();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final chipMap = {'ALL': 'ALL', 'CR1': 'CR1', 'CR2': 'CR2', 'D1': 'DRY'};
    return Scaffold(
      appBar: AppBar(
        title: const Text('Inventory Stock'),
        backgroundColor: brandTeal,
        foregroundColor: Colors.white,
        actions: [
          IconButton(onPressed: busy ? null : exportNow, icon: const Icon(Icons.download)),
        ],
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
          child: TextField(
            controller: qC,
            onChanged: (_) => loadData(),
            decoration: InputDecoration(
              hintText: 'Search SKU, Description or Bin...',
              prefixIcon: const Icon(Icons.search, color: brandTeal),
              suffixIcon: qC.text.isEmpty ? null : IconButton(icon: const Icon(Icons.clear), onPressed: () { qC.clear(); loadData(); }),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              isDense: true,
            ),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Row(
            children: chipMap.entries.map((e) => Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(e.value),
                selected: selRoom == e.key,
                selectedColor: brandTeal.withValues(alpha: 0.18),
                onSelected: (_) { selRoom = e.key; loadData(); },
              ),
            )).toList(),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Row(children: [
            Expanded(child: _miniBox('Total Stock Qty', totalQty.toStringAsFixed(0))),
            const SizedBox(width: 8),
            Expanded(child: _miniBox('Empty Bins', '$emptyBins')),
          ]),
        ),
        Expanded(
          child: items.isEmpty
              ? Center(child: Text('No matching stock found.', style: TextStyle(color: Colors.grey.shade600)))
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  itemCount: items.length,
                  itemBuilder: (_, i) {
                    final r = items[i];
                    final ds = '${r['dsc'] ?? ''}'.trim();
                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(children: [
                          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('${r['sku']}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                            if (ds.isNotEmpty) Text(ds, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: Colors.grey.shade700)),
                            const SizedBox(height: 4),
                            Text('${r['rm']} • Bin: ${r['loc']} • Batch: ${r['bat']}', style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                          ])),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(color: brandTeal.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(10)),
                            child: Text('${r['qty']}', style: const TextStyle(fontWeight: FontWeight.w800, color: brandTeal)),
                          ),
                        ]),
                      ),
                    );
                  },
                ),
        ),
      ]),
    );
  }

  Widget _miniBox(String label, String val) => Container(
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10), border: Border.all(color: Colors.grey.shade200)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
      Text(val, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: brandTeal)),
    ]),
  );
}
