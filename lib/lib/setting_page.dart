import 'package:flutter/material.dart';
import 'db.dart';

const themeColors = <String, Color>{
  'Teal': Color(0xFF0F6B5B),
  'Navy': Color(0xFF1E3A8A),
  'Emerald': Color(0xFF047857),
  'Orange': Color(0xFFD97706),
};

class SettingPage extends StatefulWidget {
  final bool isDark;
  final String themeKey;
  final ValueChanged<bool> onThemeChanged;
  final ValueChanged<String> onColorChanged;
  const SettingPage({
    super.key,
    required this.isDark,
    required this.themeKey,
    required this.onThemeChanged,
    required this.onColorChanged,
  });
  @override
  State<SettingPage> createState() => _SettingPageState();
}

class _SettingPageState extends State<SettingPage> {
  String lastImp = 'Not imported yet', lang = 'English', opName = 'Jignesh Rathod';
  bool warnToday = true, autoSync = true, busy = false;

  @override
  void initState() { super.initState(); loadCfg(); }

  Future<void> loadCfg() async {
    lastImp = await Db.getCfg('last_imp', 'Not imported yet');
    lang = await Db.getCfg('app_lang', 'English');
    opName = await Db.getCfg('op_name', 'Jignesh Rathod');
    warnToday = (await Db.getCfg('warn_today', '1')) == '1';
    autoSync = (await Db.getCfg('auto_sync', '1')) == '1';
    if (mounted) setState(() {});
  }

  Future<void> setDark(bool dark) async {
    await Db.setCfg('dark_mode', dark ? '1' : '0');
    widget.onThemeChanged(dark);
  }

  Future<void> doImport() async {
    final accent = Theme.of(context).colorScheme.primary;
    if (warnToday) {
      final tag = '${DateTime.now().year}-${DateTime.now().month}-${DateTime.now().day}';
      if (await Db.getCfg('last_imp_day', '') == tag && mounted) {
        final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
          title: const Text('Already Imported Today'),
          content: const Text('Importing a new Excel dump replaces existing stock data. Continue?'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(style: FilledButton.styleFrom(backgroundColor: accent), onPressed: () => Navigator.pop(ctx, true), child: const Text('Import')),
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
    final accent = Theme.of(context).colorScheme.primary;
    final cardDec = BoxDecoration(
      color: Theme.of(context).cardColor,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: Colors.grey.withValues(alpha: 0.25)),
    );
    return ListView(padding: const EdgeInsets.all(14), children: [
      Row(children: [
        ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.asset('assets/logo.png', width: 36, height: 36, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Icon(Icons.warehouse, color: accent, size: 32))),
        const SizedBox(width: 10),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('JR WMS // Settings', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
          Text('$opName • Operator', style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
        ]),
      ]),
      const SizedBox(height: 14),
      Container(
        padding: const EdgeInsets.all(14),
        decoration: cardDec,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('Daily Data Import', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(side: BorderSide(color: Colors.grey.withValues(alpha: 0.4)), minimumSize: const Size.fromHeight(44), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
            onPressed: busy ? null : doImport,
            icon: Icon(Icons.upload_file, size: 18, color: accent),
            label: Text(busy ? 'Importing...' : 'Import Excel / CSV', style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
          const SizedBox(height: 6),
          Text('Last Imported: $lastImp', style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Warn if already imported today', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
            value: warnToday,
            activeThumbColor: accent,
            onChanged: (v) async { setState(() => warnToday = v); await Db.setCfg('warn_today', v ? '1' : '0'); },
          ),
        ]),
      ),
      const SizedBox(height: 12),
      Container(
        padding: const EdgeInsets.all(14),
        decoration: cardDec,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Appearance', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Row(children: [
            const Expanded(child: Text('Change Theme', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600))),
            ChoiceChip(label: const Text('Light'), selected: !widget.isDark, onSelected: (_) => setDark(false)),
            const SizedBox(width: 6),
            ChoiceChip(label: const Text('Dark'), selected: widget.isDark, onSelected: (_) => setDark(true)),
          ]),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: themeColors.entries.map((e) {
              final sel = widget.themeKey == e.key;
              return ChoiceChip(
                avatar: CircleAvatar(backgroundColor: e.value, radius: 7),
                label: Text(e.key, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                selected: sel,
                onSelected: (_) async {
                  await Db.setCfg('theme_color', e.key);
                  widget.onColorChanged(e.key);
                },
              );
            }).toList(),
          ),
        ]),
      ),
      const SizedBox(height: 12),
      Container(
        padding: const EdgeInsets.all(14),
        decoration: cardDec,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Preferences & App Info', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Language', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            subtitle: Text('English (EN) / ગુજરાતી (GU)', style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
            trailing: DropdownButton<String>(
              value: lang,
              items: const [DropdownMenuItem(value: 'English', child: Text('English')), DropdownMenuItem(value: 'ગુજરાતી', child: Text('ગુજરાતી'))],
              onChanged: (v) async { if (v != null) { setState(() => lang = v); await Db.setCfg('app_lang', v); } },
            ),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Offline Auto-Sync', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            value: autoSync,
            activeThumbColor: accent,
            onChanged: (v) async { setState(() => autoSync = v); await Db.setCfg('auto_sync', v ? '1' : '0'); },
          ),
          const Divider(height: 12),
          Text('App Version 2.0 • Offline WMS\nCreated by Jignesh J Rathod', style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
        ]),
      ),
    ]);
  }
}
