import 'package:flutter/material.dart';
import 'db.dart';
import 'pin_page.dart';

class SettingPage extends StatefulWidget {
  final bool isDark;
  final ValueChanged<bool> onThemeChanged;
  const SettingPage({super.key, required this.isDark, required this.onThemeChanged});
  @override
  State<SettingPage> createState() => _SettingPageState();
}

class _SettingPageState extends State<SettingPage> {
  String lastImp = 'Not imported yet', lang = 'English';
  bool warnToday = true, busy = false;

  @override
  void initState() { super.initState(); loadCfg(); }

  Future<void> loadCfg() async {
    lastImp = await Db.getCfg('last_imp', 'Not imported yet');
    lang = await Db.getCfg('app_lang', 'English');
    warnToday = (await Db.getCfg('warn_today', '1')) == '1';
    if (mounted) setState(() {});
  }

  Future<void> doImport() async {
    if (warnToday) {
      final tag = '${DateTime.now().year}-${DateTime.now().month}-${DateTime.now().day}';
      if (await Db.getCfg('last_imp_day', '') == tag && mounted) {
        final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
          title: const Text('Already Imported Today'),
          content: const Text('Importing a new Excel dump replaces existing stock data. Continue?'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(style: FilledButton.styleFrom(backgroundColor: brandTeal), onPressed: () => Navigator.pop(ctx, true), child: const Text('Import')),
          ],
        ));
        if (ok != true) return;
      }
    }
    setState(() => busy = true);
    try {
      final msg = await Db.importXlsx();
      if (msg.contains('Import થઈ')) {
        final n = DateTime.now();
        await Db.setCfg('last_imp', '${n.day}/${n.month}/${n.year} • $msg');
        await Db.setCfg('last_imp_day', '${n.year}-${n.month}-${n.day}');
        await loadCfg();
      }
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally { if (mounted) setState(() => busy = false); }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(padding: const EdgeInsets.all(16), children: [
      const Text('Setting', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
      const SizedBox(height: 14),
      Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        FilledButton.icon(style: FilledButton.styleFrom(backgroundColor: brandTeal, minimumSize: const Size.fromHeight(46)), onPressed: busy ? null : doImport, icon: const Icon(Icons.upload_file), label: Text(busy ? 'Importing...' : 'Import Excel (.xlsx)')),
        const SizedBox(height: 8),
        Text('Last Import: $lastImp', style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
      ]))),
      SwitchListTile(title: const Text('Warn if already imported today'), value: warnToday, activeThumbColor: brandTeal, onChanged: (v) async { setState(() => warnToday = v); await Db.setCfg('warn_today', v ? '1' : '0'); }),
      SwitchListTile(title: const Text('Dark Theme'), value: widget.isDark, activeThumbColor: brandTeal, onChanged: (v) async { await Db.setCfg('dark_mode', v ? '1' : '0'); widget.onThemeChanged(v); }),
      ListTile(title: const Text('Language'), trailing: DropdownButton<String>(value: lang, items: const [DropdownMenuItem(value: 'English', child: Text('English')), DropdownMenuItem(value: 'ગુજરાતી', child: Text('ગુજરાતી'))], onChanged: (v) async { if (v != null) { setState(() => lang = v); await Db.setCfg('app_lang', v); } })),
      const SizedBox(height: 24),
      Text('Version 2.0 • Offline WMS\nCreated by Jignesh J Rathod', textAlign: TextAlign.center, style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
    ]);
  }
}
