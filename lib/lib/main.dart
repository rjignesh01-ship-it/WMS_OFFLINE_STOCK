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
  int tab = 0;

  @override
  void initState() {
    super.initState();
    _boot();
  }

  Future<void> _boot() async {
    final u = await Db.getCfg('unlocked', '0');
    final dk = await Db.getCfg('dark_mode', '0');
    if (mounted) {
      setState(() {
        unlocked = u == '1';
        isDark = dk == '1';
        ready = true;
      });
    }
  }

  void _openWorkMenu(BuildContext navCtx) {
    showModalBottomSheet(
      context: navCtx,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ListTile(
              leading: const Icon(Icons.fact_check_outlined, color: brandTeal),
              title: const Text('Physical Stock Check (Yes / No)', style: TextStyle(fontWeight: FontWeight.w700)),
              onTap: () {
                Navigator.pop(ctx);
                Navigator.push(navCtx, MaterialPageRoute(builder: (_) => const CheckPage()));
              },
            ),
            ListTile(
              leading: const Icon(Icons.move_to_inbox_outlined, color: brandTeal),
              title: const Text('Stock Inward Receiving', style: TextStyle(fontWeight: FontWeight.w700)),
              onTap: () {
                Navigator.pop(ctx);
                Navigator.push(navCtx, MaterialPageRoute(builder: (_) => const InwardPage()));
              },
            ),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final light = ThemeData(useMaterial3: true, colorSchemeSeed: brandTeal, scaffoldBackgroundColor: const Color(0xFFF3F6F6));
    final dark = ThemeData(useMaterial3: true, brightness: Brightness.dark, colorSchemeSeed: brandTeal);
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
                          SettingPage(isDark: isDark, onThemeChanged: (v) => setState(() => isDark = v)),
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
