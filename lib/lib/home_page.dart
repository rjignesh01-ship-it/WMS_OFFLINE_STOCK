import 'package:flutter/material.dart';
import 'db.dart';

class HomePage extends StatefulWidget {
  final VoidCallback onOpenInventory, onOpenInward, onOpenStockCheck;
  const HomePage({super.key, required this.onOpenInventory, required this.onOpenInward, required this.onOpenStockCheck});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  String opName = 'Jignesh Rathod', opRole = 'SAP Operator';
  int checkedLocs = 0, totalLocs = 0, emptyBins = 0, lowItems = 0, inwardCnt = 0;
  double totalQty = 0, checkedQty = 0;
  List<Map<String, dynamic>> recent = [];

  @override
  void initState() { super.initState(); loadStats(); }

  Future<void> loadStats() async {
    final d = await Db.get;
    final nm = await Db.getCfg('op_name', 'Jignesh Rathod');
    final rl = await Db.getCfg('op_role', 'SAP Operator');
    final tot = await d.rawQuery('SELECT COUNT(DISTINCT loc) lc, COALESCE(SUM(qty), 0) q FROM s');
    final chk = await d.rawQuery('SELECT COUNT(DISTINCT loc) lc, COALESCE(SUM(CASE WHEN ok = "NO" THEN COALESCE(pqty, qty) ELSE qty END), 0) q FROM s WHERE chk = 1');
    final emp = await d.rawQuery('SELECT COUNT(DISTINCT loc) ec FROM s WHERE qty = 0 OR UPPER(sku) LIKE "%EMPTY%"');
    final low = await d.rawQuery('SELECT COUNT(*) c FROM s WHERE qty > 0 AND qty <= 150');
    final inw = await d.rawQuery('SELECT COUNT(*) c FROM s WHERE bat LIKE "%PO:%" OR bat = "INWARD"');
    final rec = await d.query('s', where: 'chk = 1', orderBy: 'id DESC', limit: 6);
    if (!mounted) return;
    setState(() {
      opName = nm.trim().isEmpty ? 'Operator' : nm.trim();
      opRole = rl.trim().isEmpty ? 'Operator' : rl.trim();
      totalLocs = (tot.first['lc'] as num?)?.toInt() ?? 0;
      totalQty = (tot.first['q'] as num?)?.toDouble() ?? 0;
      checkedLocs = (chk.first['lc'] as num?)?.toInt() ?? 0;
      checkedQty = (chk.first['q'] as num?)?.toDouble() ?? 0;
      emptyBins = (emp.first['ec'] as num?)?.toInt() ?? 0;
      lowItems = (low.first['c'] as num?)?.toInt() ?? 0;
      inwardCnt = (inw.first['c'] as num?)?.toInt() ?? 0;
      recent = rec.map((e) => Map<String, dynamic>.from(e)).toList();
    });
  }

  Widget _box(Color bg, BoxBorder bdr, Widget child) => Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(14), border: bdr), child: child);

  Widget _tile(Map<String, dynamic> r, Color bg, BoxBorder bdr) {
    final y = r['ok'] == 'YES';
    final s = y ? '${r['sku']}' : '${r['psku'] ?? r['sku']}';
    final q = y ? '${r['qty']}' : '${r['pqty'] ?? r['qty']}';
    return Padding(padding: const EdgeInsets.only(bottom: 8), child: _box(bg, bdr, Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('SKU: $s • ${y ? 'Yes' : 'No'} ($q pcs)', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
      Text('Bin ${r['loc']} • ${r['rm']}', style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
    ])));
  }

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    final bg = Theme.of(context).cardColor;
    final bdr = Border.all(color: Colors.grey.withValues(alpha: 0.25));
    final n = DateTime.now();
    final hh = n.hour > 12 ? n.hour - 12 : (n.hour == 0 ? 12 : n.hour);
    final dt = '${n.day}/${n.month}/${n.year} • $hh:${n.minute.toString().padLeft(2, '0')} ${n.hour >= 12 ? 'PM' : 'AM'}';
    return RefreshIndicator(
      onRefresh: loadStats,
      child: ListView(padding: const EdgeInsets.all(14), children: [
        Row(children: [
          ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.asset('assets/logo.png', width: 38, height: 38, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Icon(Icons.warehouse, color: accent, size: 34))),
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('JR WMS SYSTEM', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
            Text(dt, style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
          ])),
          IconButton(onPressed: loadStats, icon: Icon(Icons.refresh, color: accent)),
        ]),
        const SizedBox(height: 12),
        Text('Hello, $opName', style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Align(alignment: Alignment.centerLeft, child: Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3), decoration: BoxDecoration(color: Colors.grey.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(8)), child: Text(opRole, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)))),
        const SizedBox(height: 12),
        _box(bg, bdr, Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Today My Work', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Container(width: double.infinity, padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7), decoration: BoxDecoration(color: accent.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8)), child: Text('$checkedLocs Scans • $inwardCnt Inward • ${checkedQty.toStringAsFixed(0)} pcs', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: accent))),
        ])),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: _box(bg, bdr, Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Total Stock', style: TextStyle(fontSize: 11, color: Colors.grey.shade600)), Text('${totalQty.toStringAsFixed(0)} pcs', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)), Text('Read Only', style: TextStyle(fontSize: 10, color: Colors.grey.shade500))]))),
          const SizedBox(width: 10),
          Expanded(child: _box(bg, bdr, Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Empty Bins', style: TextStyle(fontSize: 11, color: Colors.grey.shade600)), Text('$emptyBins Bins', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)), Text('View Only', style: TextStyle(fontSize: 10, color: Colors.grey.shade500))]))),
        ]),
        const SizedBox(height: 12),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: InkWell(borderRadius: BorderRadius.circular(14), onTap: widget.onOpenInventory, child: _box(bg, bdr, Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.inventory_2_outlined, color: accent, size: 24),
            const SizedBox(height: 8),
            const Text('Inventory Stock', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
            Text('View Stock, Bins &\nLow Stock', style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
            const SizedBox(height: 8),
            Text('$lowItems Low Stock Items', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Colors.red.shade600)),
          ])))),
          const SizedBox(width: 10),
          Expanded(child: InkWell(borderRadius: BorderRadius.circular(14), onTap: widget.onOpenInward, child: _box(bg, bdr, Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.move_to_inbox_outlined, color: accent, size: 24),
            const SizedBox(height: 8),
            const Text('Stock Inward', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3), decoration: BoxDecoration(color: accent.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)), child: Text('+$inwardCnt Inward Done', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: accent))),
            const SizedBox(height: 8),
            SizedBox(width: double.infinity, child: FilledButton(style: FilledButton.styleFrom(backgroundColor: accent, minimumSize: const Size.fromHeight(34), padding: EdgeInsets.zero), onPressed: widget.onOpenInward, child: const Text('Start Receiving', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700)))),
          ])))),
        ]),
        const SizedBox(height: 10),
        SizedBox(width: double.infinity, child: FilledButton.icon(style: FilledButton.styleFrom(backgroundColor: accent, minimumSize: const Size.fromHeight(46)), onPressed: widget.onOpenStockCheck, icon: const Icon(Icons.fact_check_outlined), label: Text('Physical Stock Check ($checkedLocs / $totalLocs Bins)', style: const TextStyle(fontWeight: FontWeight.w700)))),
        const SizedBox(height: 16),
        const Text('Recent Updates', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        if (recent.isEmpty) _box(bg, bdr, Text('No bins checked yet. Tap Physical Stock Check to start.', style: TextStyle(fontSize: 12, color: Colors.grey.shade600))) else ...recent.map((r) => _tile(r, bg, bdr)),
      ]),
    );
  }
}
