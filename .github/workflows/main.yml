import 'package:flutter/material.dart';
import 'db.dart';

const brandTeal = Color(0xFF0F6B5B);

class PinPage extends StatefulWidget {
  final VoidCallback onUnlocked;
  const PinPage({super.key, required this.onUnlocked});
  @override
  State<PinPage> createState() => _PinPageState();
}

class _PinPageState extends State<PinPage> {
  String code = '';
  String err = '';
  bool chg = false;
  final mC = TextEditingController(), sC = TextEditingController(), nC = TextEditingController();

  void tapDigit(String d) {
    if (code.length >= 8) return;
    setState(() { code += d; err = ''; });
  }

  void tapBack() {
    if (code.isEmpty) return;
    setState(() { code = code.substring(0, code.length - 1); err = ''; });
  }

  Future<void> unlock() async {
    if (code.length != 8) return setState(() => err = 'Enter full 8-digit passcode.');
    final saved = await Db.getCfg('pin', defaultPin);
    if (code == saved) {
      await Db.setCfg('unlocked', '1');
      widget.onUnlocked();
    } else {
      setState(() { err = 'Invalid 8-digit passcode.'; code = ''; });
    }
  }

  Future<void> saveNewPin() async {
    if (mC.text.trim() != ownerMobile) return setState(() => err = 'Invalid owner mobile number.');
    if (sC.text.trim() != ownerOtpCode) return setState(() => err = 'Invalid 8-digit secret PIN.');
    final np = nC.text.trim();
    if (np.length != 8 || int.tryParse(np) == null) return setState(() => err = 'New PIN must be 8 digits.');
    await Db.setCfg('pin', np);
    await Db.setCfg('unlocked', '1');
    widget.onUnlocked();
  }

  Widget keyBtn(String label, {VoidCallback? onTap, IconData? icon}) => Expanded(
    child: Padding(
      padding: const EdgeInsets.all(4),
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 50),
          backgroundColor: Colors.white,
          side: BorderSide(color: Colors.grey.shade300),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
        onPressed: onTap ?? () => tapDigit(label),
        child: icon != null ? Icon(icon, color: Colors.black87, size: 20) : Text(label, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: Colors.black87)),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    const bdr = OutlineInputBorder();
    return Scaffold(
      backgroundColor: const Color(0xFFF3F6F6),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
          child: Column(children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Image.asset('assets/logo.png', width: 72, height: 72, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.warehouse, size: 64, color: brandTeal)),
            ),
            const SizedBox(height: 12),
            const Text('JR WMS SYSTEM', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Color(0xFF132A2E))),
            const SizedBox(height: 4),
            Text(chg ? 'Owner Verification (8-Digit PIN)' : 'Enter 8-Digit App Code to Continue', style: TextStyle(fontSize: 13, color: Colors.grey.shade700)),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.grey.shade200)),
              child: chg ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                TextField(controller: mC, maxLength: 10, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Owner Mobile Number', border: bdr, isDense: true)),
                const SizedBox(height: 8),
                TextField(controller: sC, maxLength: 8, obscureText: true, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Secret PIN (8 Digits)', border: bdr, isDense: true)),
                const SizedBox(height: 8),
                TextField(controller: nC, maxLength: 8, obscureText: true, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'New Passcode (8 Digits)', border: bdr, isDense: true)),
                const SizedBox(height: 10),
                FilledButton(style: FilledButton.styleFrom(backgroundColor: brandTeal, minimumSize: const Size.fromHeight(46)), onPressed: saveNewPin, child: const Text('Save New PIN')),
                TextButton(onPressed: () => setState(() { chg = false; err = ''; }), child: const Text('Back to Enter Passcode', style: TextStyle(color: brandTeal))),
              ]) : Column(children: [
                const Text('Enter Access Passcode (8 Digits)', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                const SizedBox(height: 12),
                Row(
                  children: List.generate(8, (i) {
                    final filled = i < code.length;
                    final active = i == code.length;
                    return Expanded(
                      child: Container(
                        height: 40,
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: active ? brandTeal : Colors.grey.shade300, width: active ? 1.8 : 1),
                        ),
                        child: Text(filled ? '●' : (active ? '|' : ''), style: TextStyle(fontSize: filled ? 12 : 16, color: active ? brandTeal : Colors.black87)),
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 12),
                Row(children: [keyBtn('1'), keyBtn('2'), keyBtn('3')]),
                Row(children: [keyBtn('4'), keyBtn('5'), keyBtn('6')]),
                Row(children: [keyBtn('7'), keyBtn('8'), keyBtn('9')]),
                Row(children: [const Spacer(), keyBtn('0'), keyBtn('', icon: Icons.backspace_outlined, onTap: tapBack)]),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(style: FilledButton.styleFrom(backgroundColor: brandTeal, minimumSize: const Size.fromHeight(46)), onPressed: unlock, child: const Text('Unlock App')),
                ),
                TextButton(onPressed: () => setState(() { chg = true; err = ''; }), child: const Text('Change Password', style: TextStyle(color: Colors.black87, fontWeight: FontWeight.w600))),
              ]),
            ),
            if (err.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text(err, style: const TextStyle(color: Colors.red, fontWeight: FontWeight.w600))),
            const SizedBox(height: 18),
            Text('Version 2.0 • Offline WMS\nCreated by Jignesh J Rathod', textAlign: TextAlign.center, style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
          ]),
        ),
      ),
    );
  }
}
