import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'check_page.dart';
import 'db.dart';
import 'home_page.dart';
import 'inventory_page.dart';
import 'inward_page.dart';
import 'pin_page.dart';
import 'profile_page.dart';
import 'setting_page.dart';
import 'sync_service.dart';

void main() => runApp(const JrWmsApp());

class JrWmsApp extends StatefulWidget {
  const JrWmsApp({super.key});
  @override
  State<JrWmsApp> createState() => _JrWmsAppState();
}

class _JrWmsAppState extends State<JrWmsApp> {
  bool ready = false, unlocked = false, isDark = false, consented = false, syncing = false;
  String themeKey = 'Teal', bgHex = '#f3f6f6', acctStatus = 'pending', latestVer = appVersion, apkUrl = '';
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
    final bg = await Db.getCfg('bg_hex', '#f3f6f6');
    final cs = await Db.getCfg('dpdp_ok', '0');
    final st = await Db.getCfg('acct_status', 'pending');
    final lv = await Db.getCfg('latest_ver', appVersion);
    final au = await Db.getCfg('apk_url', '');
    if (mounted) {
      setState(() {
        unlocked = u == '1';
        isDark = dk == '1';
        themeKey = themeColors.containsKey(tk) ? tk : 'Teal';
        bgHex = bg;
        consented = cs == '1';
        acctStatus = st;
        latestVer = lv;
        apkUrl = au;
        ready = true;
      });
    }
    if (cs == '1') _runSync();
  }

  Future<void> _runSync() async {
    if (syncing) return;
    if (mounted) setState(() => syncing = true);
    final r = await SyncService.syncNow();
    if (!mounted) return;
    setState(() {
      acctStatus = r.status;
      if (themeColors.containsKey(r.themeKey)) themeKey = r.themeKey;
      bgHex = r.bgHex;
      latestVer = r.latestVersion;
      apkUrl = r.apkUrl;
      syncing = false;
    });
  }

  Color _parseBg() {
    final clean = bgHex.replaceAll('#', '').trim();
    final v = clean.length == 6 ? int.tryParse('FF$clean', radix: 16) : null;
    return v != null ? Color(v) : const Color(0xFFF3F6F6);
  }

  Widget _gateCard({required IconData icon, required String title, required String msg, required String btnText, required VoidCallback onTap}) {
    final seed = themeColors[themeKey] ?? brandTeal;
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Icon(icon, size: 46, color: seed),
                const SizedBox(height: 12),
                Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                Text(msg, textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: Colors.grey.shade700)),
                const SizedBox(height: 16),
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: seed, minimumSize: const Size.fromHeight(46)),
                  onPressed: syncing ? null : onTap,
                  child: Text(syncing ? 'Checking...' : btnText, style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
              ]),
            ),
          ),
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
      scaffoldBackgroundColor: _parseBg(),
      cardColor: Colors.white,
    );
    final dark = ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: seed, brightness: Brightness.dark, primary: seed),
    );
    final hasUpdate = apkUrl.trim().isNotEmpty && latestVer.trim().isNotEmpty && latestVer.trim() != appVersion;
    Widget homeWidget;
    if (!ready) {
      homeWidget = const Scaffold(body: Center(child: CircularProgressIndicator()));
    } else if (!unlocked) {
      homeWidget = PinPage(onUnlocked: () => setState(() => unlocked = true));
    } else if (!consented) {
      homeWidget = _gateCard(
        icon: Icons.verified_user_outlined,
        title: 'Privacy & Approval Notice',
        msg: 'તમારો સ્ટોક ડેટા ફોનમાં જ ઓફલાઇન રહેશે. ફક્ત એપ મંજૂરી, સપોર્ટ અને એકાઉન્ટ કંટ્રોલ માટે નામ, મોબાઇલ નંબર, ફોટો અને Device ID એડમિન સર્વર પર જશે.',
        btnText: 'I Agree & Continue',
        onTap: () async {
          await Db.setCfg('dpdp_ok', '1');
          setState(() => consented = true);
          await _runSync();
        },
      );
    } else if (acctStatus == 'disabled') {
      homeWidget = _gateCard(
        icon: Icons.block_outlined,
        title: 'Account Disabled',
        msg: 'આ એકાઉન્ટ એડમિન દ્વારા બંધ (Disabled / Paid) કરવામાં આવ્યું છે. ચાલુ કરાવવા એડમિનનો સંપર્ક કરો.',
        btnText: 'Check Status Again',
        onTap: _runSync,
      );
    } else if (acctStatus != 'approved') {
      homeWidget = _gateCard(
        icon: Icons.hourglass_top_rounded,
        title: 'Pending Owner Approval',
        msg: 'તમારી વિનંતી એડમિન ડેશબોર્ડ પર મોકલાઈ છે. એડમિન Approve કરે પછી ઇન્ટરનેટ ચાલુ રાખી નીચેનું બટન દબાવો.',
        btnText: 'Check Approval Status',
        onTap: _runSync,
      );
    } else {
      homeWidget = Builder(
        builder: (navCtx) => Scaffold(
          body: SafeArea(
            child: Column(children: [
              if (hasUpdate)
                MaterialBanner(
                  backgroundColor: seed.withValues(alpha: 0.14),
                  content: Text('New Update v$latestVer available', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                  actions: [
                    TextButton(
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: apkUrl.trim()));
                        ScaffoldMessenger.of(navCtx).showSnackBar(const SnackBar(content: Text('Update link copied! Paste in Chrome to download.')));
                      },
                      child: const Text('Copy Update Link'),
                    ),
                  ],
                ),
              Expanded(
                child: IndexedStack(
                  index: tab,
                  children: [
                    HomePage(
                      onOpenInventory: () => Navigator.push(navCtx, MaterialPageRoute(builder: (_) => const InventoryPage())),
                      onOpenInward: () => Navigator.push(navCtx, MaterialPageRoute(builder: (_) => const InwardPage())),
                      onOpenStockCheck: () => Navigator.push(navCtx, MaterialPageRoute(builder: (_) => const CheckPage())),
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
            ]),
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: tab,
            onDestinationSelected: (i) {
              setState(() => tab = i);
              _runSync();
            },
            destinations: const [
              NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
              NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Profile'),
              NavigationDestination(icon: Icon(Icons.settings_outlined), selectedIcon: Icon(Icons.settings), label: 'Setting'),
            ],
          ),
        ),
      );
    }
    return MaterialApp(
      title: 'JR WMS SYSTEM',
      debugShowCheckedModeBanner: false,
      theme: light,
      darkTheme: dark,
      themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
      home: homeWidget,
    );
  }
}
