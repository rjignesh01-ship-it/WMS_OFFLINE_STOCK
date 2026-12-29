import 'package:flutter/material.dart';
import 'check_page.dart';
import 'db.dart';
import 'home_page.dart';
import 'inventory_page.dart';
import 'inward_page.dart';
import 'pin_page.dart';
import 'profile_page.dart';
import 'setting_page.dart';

void main() => runApp(const JrWmsApp());

class JrWmsApp extends StatefulWidget {
  const JrWmsApp({super.key});
  @override
  State<JrWmsApp> createState() => _JrWmsAppState();
}

class _JrWmsAppState extends State<JrWmsApp> {
  bool ready = false, unlocked = false, isDark = false;
  String themeKey = 'Teal';
  int tab = 0;

  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    final u = await Db.getCfg('unlocked', '0');
    final dk = await Db.getCfg('dark_mode', '0');
    final tk = await Db.getCfg('theme_color', 'Teal');
    if (mounted) {
      setState(() {
        unlocked = u == '1';
        isDark = dk == '1';
        themeKey = themeColors.containsKey(tk) ? tk : 'Teal';
        ready = true;
      });
    }
  }

  void _openWorkMenu(BuildContext navCtx) {
    final accent = themeColors[themeKey] ?? brandTeal;
    showModalBottomSheet(
      context: navCtx,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ListTile(
              leading: Icon(Icons.move_to_inbox_outlined, color: accent),
              title: const Text('Stock Inward Receiving', style: TextStyle(fontWeight: FontWeight.w700)),
              onTap: () {
                Navigator.pop(ctx);
                Navigator.push(navCtx, MaterialPageRoute(builder: (_) => const InwardPage()));
              },
            ),
            ListTile(
              leading: Icon(Icons.fact_check_outlined, color: accent),
              title: const Text('Physical Stock Check (Yes / No)', style: TextStyle(fontWeight: FontWeight.w700)),
              onTap: () {
                Navigator.pop(ctx);
                Navigator.push(navCtx, MaterialPageRoute(builder: (_) => const CheckPage()));
              },
            ),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final seed = themeColors[themeKey] ?? brandTeal;
    final light = ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: seed, brightness: Brightness.light, primary: seed),
      scaffoldBackgroundColor: const Color(0xFFF3F6F6),
      cardColor: Colors.white,
    );
    final dark = ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: seed, brightness: Brightness.dark, primary: seed),
    );
    return MaterialApp(
      title: 'JR WMS SYSTEM',
      debugShowCheckedModeBanner: false,
      theme: light,
      darkTheme: dark,
      themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
      home: !ready
          ? const Scaffold(body: Center(child: CircularProgressIndicator()))
          : !unlocked
              ? PinPage(onUnlocked: () => setState(() => unlocked = true))
              : Builder(
                  builder: (navCtx) => Scaffold(
                    body: SafeArea(
                      child: IndexedStack(
                        index: tab,
                        children: [
                          HomePage(
                            onOpenInventory: () => Navigator.push(navCtx, MaterialPageRoute(builder: (_) => const InventoryPage())),
                            onOpenCheck: () => _openWorkMenu(navCtx),
                          ),
                          const ProfilePage(),
                          SettingPage(
                            isDark: isDark,
                            themeKey: themeKey,
                            onThemeChanged: (v) => setState(() => isDark = v),
                            onColorChanged: (k) => setState(() => themeKey = k),
                          ),
                        ],
                      ),
                    ),
                    bottomNavigationBar: NavigationBar(
                      selectedIndex: tab,
                      onDestinationSelected: (i) => setState(() => tab = i),
                      destinations: const [
                        NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
                        NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Profile'),
                        NavigationDestination(icon: Icon(Icons.settings_outlined), selectedIcon: Icon(Icons.settings), label: 'Setting'),
                      ],
                    ),
                  ),
                ),
    );
  }
}
