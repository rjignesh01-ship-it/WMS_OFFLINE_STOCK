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
  String selRoom = 'CR1';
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
    final whereParts = <String>['rm = ?'];
    final args = <Object>[selRoom];
    final q = qC.text.trim().toUpperCase();
    if (q.isNotEmpty) {
      whereParts.add('(UPPER(sku) LIKE ? OR UPPER(COALESCE(dsc, "")) LIKE ? OR UPPER(loc) LIKE ?)');
      args.addAll(['%$q%', '%$q%', '%$q%']);
    }
    final res = await d.query('s', where: whereParts.join(' AND '), whereArgs: args, orderBy: 'loc, sku', limit: 250);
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
    final chipMap = {'CR1': 'CR1', 'CR2': 'CR2', 'D1': 'DRY'};
    return Scaffold(
      backgroundColor: const Color(0xFFF3F6F6),
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF132A2E),
        elevation: 0,
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('JR WMS // Inventory Stock', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
          Text('Zone A Godown', style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
        ]),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: InkWell(
              onTap: busy ? null : exportNow,
              borderRadius: BorderRadius.circular(10),
              child: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(color: brandTeal, borderRadius: BorderRadius.circular(10)),
                child: const Icon(Icons.download, color: Colors.white, size: 20),
              ),
            ),
          ),
        ],
      ),
      body: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
          child: TextField(
            controller: qC,
            onChanged: (_) => loadData(),
            decoration: InputDecoration(
              filled: true,
              fillColor: Colors.white,
              hintText: 'Search SKU, Item, or Barcode',
              prefixIcon: const Icon(Icons.search, color: Colors.grey),
              suffixIcon: qC.text.isEmpty ? const Icon(Icons.qr_code_scanner, color: Colors.grey) : IconButton(icon: const Icon(Icons.clear), onPressed: () { qC.clear(); loadData(); }),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.grey.shade300)),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Colors.grey.shade300)),
              isDense: true,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Row(
            children: chipMap.entries.map((e) {
              final sel = selRoom == e.key;
              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: e.key == 'D1' ? 0 : 8),
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: sel ? brandTeal : Colors.white,
                      foregroundColor: sel ? Colors.white : const Color(0xFF132A2E),
                      side: BorderSide(color: sel ? brandTeal : Colors.grey.shade300),
                      minimumSize: const Size.fromHeight(38),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: () { selRoom = e.key; loadData(); },
                    child: Text(e.value, style: const TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
          child: Row(children: [
            Expanded(child: _miniBox('Total Stock Qty', '${totalQty.toStringAsFixed(0)} pcs')),
            const SizedBox(width: 8),
            Expanded(child: _miniBox('Empty Bin', '$emptyBins Bins')),
          ]),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(12, 6, 12, 6),
          child: Text('SKU Cards', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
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
                    final qt = (r['qty'] as num?)?.toDouble() ?? 0;
                    final low = qt <= 150;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.grey.shade200)),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('SKU: ${r['sku']}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
                        if (ds.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 2), child: Text(ds, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, color: Colors.grey.shade600))),
                        const SizedBox(height: 8),
                        Row(children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: BorderRadius.circular(6)),
                            child: Text('Bin ${r['loc']}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
                          ),
                          const Spacer(),
                          Text(low ? '${qt.toStringAsFixed(0)} Units Low Stock' : '${qt.toStringAsFixed(0)} Units Available', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: low ? Colors.red.shade600 : brandTeal)),
                        ]),
                      ]),
                    );
                  },
                ),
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

  Widget _miniBox(String label, String val) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.grey.shade200)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
      const SizedBox(height: 3),
      Text(val, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: Color(0xFF132A2E))),
    ]),
  );
}
