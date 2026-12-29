import 'package:flutter/material.dart';
import 'db.dart';
import 'pin_page.dart';

class HomePage extends StatefulWidget {
  final VoidCallback onOpenInventory;
  final VoidCallback onOpenCheck;
  const HomePage({super.key, required this.onOpenInventory, required this.onOpenCheck});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  String opName = 'Jignesh Rathod';
  int checkedLocs = 0, totalLocs = 0, emptyBins = 0;
  double totalQty = 0, checkedQty = 0;
  List<Map<String, dynamic>> recent = [];

  @override
  void initState() {
    super.initState();
    loadStats();
  }

  Future<void> loadStats() async {
    final d = await Db.get;
    final nm = await Db.getCfg('op_name', 'Jignesh Rathod');
    final tot = await d.rawQuery('SELECT COUNT(DISTINCT loc) lc, COALESCE(SUM(qty), 0) q FROM s');
    final chk = await d.rawQuery('SELECT COUNT(DISTINCT loc) lc, COALESCE(SUM(CASE WHEN ok = "NO" THEN COALESCE(pqty, qty) ELSE qty END), 0) q FROM s WHERE chk = 1');
    final emp = await d.rawQuery('SELECT COUNT(DISTINCT loc) ec FROM s WHERE qty = 0 OR UPPER(sku) LIKE "%EMPTY%"');
    final rec = await d.query('s', where: 'chk = 1', orderBy: 'id DESC', limit: 6);
    if (!mounted) return;
    setState(() {
      opName = nm.trim().isEmpty ? 'Operator' : nm.trim();
      totalLocs = (tot.first['lc'] as num?)?.toInt() ?? 0;
      totalQty = (tot.first['q'] as num?)?.toDouble() ?? 0;
      checkedLocs = (chk.first['lc'] as num?)?.toInt() ?? 0;
      checkedQty = (chk.first['q'] as num?)?.toDouble() ?? 0;
      emptyBins = (emp.first['ec'] as num?)?.toInt() ?? 0;
      recent = rec.map((e) => Map<String, dynamic>.from(e)).toList();
    });
  }

  String _nowLabel() {
    final n = DateTime.now();
    final hh = n.hour > 12 ? n.hour - 12 : (n.hour == 0 ? 12 : n.hour);
    final ap = n.hour >= 12 ? 'PM' : 'AM';
    final mm = n.minute.toString().padLeft(2, '0');
    return '${n.day}/${n.month}/${n.year} • $hh:$mm $ap';
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: loadStats,
      child: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Row(children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.asset('assets/logo.png', width: 38, height: 38, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.warehouse, color: brandTeal, size: 34)),
            ),
            const SizedBox(width: 10),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('JR WMS SYSTEM', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
              Text(_nowLabel(), style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
            ])),
            IconButton(onPressed: loadStats, icon: const Icon(Icons.refresh, color: brandTeal)),
          ]),
          const SizedBox(height: 14),
          Text('Hello, $opName', style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: brandTeal, borderRadius: BorderRadius.circular(16)),
            child: Row(children: [
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Today My Work', style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                Text('$checkedLocs / $totalLocs Bins', style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
                const SizedBox(height: 2),
                Text('Checked Qty: ${checkedQty.toStringAsFixed(0)}', style: const TextStyle(color: Colors.white70, fontSize: 12)),
              ])),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(12)),
                child: const Icon(Icons.fact_check_outlined, color: Colors.white, size: 30),
              ),
            ]),
          ),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: _statCard('Total Stock', totalQty.toStringAsFixed(0), Icons.inventory_2_outlined)),
            const SizedBox(width: 10),
            Expanded(child: _statCard('Empty Bins', '$emptyBins', Icons.inbox_outlined)),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: brandTeal, minimumSize: const Size.fromHeight(50), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
              onPressed: widget.onOpenInventory,
              icon: const Icon(Icons.search),
              label: const Text('Inventory Stock'),
            )),
            const SizedBox(width: 10),
            Expanded(child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(foregroundColor: brandTeal, side: const BorderSide(color: brandTeal, width: 1.4), minimumSize: const Size.fromHeight(50), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
              onPressed: widget.onOpenCheck,
              icon: const Icon(Icons.checklist_rtl),
              label: const Text('Stock Check'),
            )),
          ]),
          const SizedBox(height: 16),
          const Text('Recent Updates', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          if (recent.isEmpty)
            Card(child: Padding(padding: const EdgeInsets.all(16), child: Text('No bins checked yet. Open Stock Check to start.', style: TextStyle(color: Colors.grey.shade600))))
          else
            ...recent.map((r) {
              final isYes = r['ok'] == 'YES';
              final showSku = isYes ? '${r['sku']}' : '${r['psku'] ?? r['sku']}';
              final showQty = isYes ? '${r['qty']}' : '${r['pqty'] ?? r['qty']}';
              return Card(
                margin: const EdgeInsets.only(bottom: 6),
                child: ListTile(
                  dense: true,
                  leading: Icon(isYes ? Icons.check_circle : Icons.edit_note, color: isYes ? brandTeal : Colors.orange.shade700),
                  title: Text('${r['loc']} • $showSku', style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text('${r['rm']} • ${isYes ? 'Yes' : 'No'} • Qty: $showQty'),
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _statCard(String title, String val, IconData icon) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: Colors.grey.shade200)),
    child: Row(children: [
      Icon(icon, color: brandTeal, size: 24),
      const SizedBox(width: 10),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
        const SizedBox(height: 2),
        Text(val, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Color(0xFF132A2E))),
      ])),
    ]),
  );
}
