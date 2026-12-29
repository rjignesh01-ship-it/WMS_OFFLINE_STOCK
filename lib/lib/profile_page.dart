import 'package:flutter/material.dart';
import 'db.dart';
import 'pin_page.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});
  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final nameC = TextEditingController(), mobC = TextEditingController(), empC = TextEditingController(), roleC = TextEditingController();
  String showName = 'Jignesh Rathod', showRole = 'SAP Operator';

  @override
  void initState() { super.initState(); loadProfile(); }

  Future<void> loadProfile() async {
    final nm = await Db.getCfg('op_name', 'Jignesh Rathod');
    final mb = await Db.getCfg('op_mob', ownerMobile);
    final em = await Db.getCfg('op_emp', 'EMP-001');
    final rl = await Db.getCfg('op_role', 'SAP Operator');
    if (!mounted) return;
    setState(() {
      nameC.text = nm; mobC.text = mb; empC.text = em; roleC.text = rl;
      showName = nm.trim().isEmpty ? 'Operator' : nm.trim();
      showRole = rl.trim().isEmpty ? 'Operator' : rl.trim();
    });
  }

  Future<void> saveProfile() async {
    await Db.setCfg('op_name', nameC.text.trim());
    await Db.setCfg('op_mob', mobC.text.trim());
    await Db.setCfg('op_emp', empC.text.trim());
    await Db.setCfg('op_role', roleC.text.trim());
    await loadProfile();
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Profile saved.')));
  }

  Widget _fieldRow(String label, TextEditingController ctrl, {bool readOnly = false, TextInputType? type}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Text(label, style: TextStyle(fontSize: 11, color: Colors.grey.shade600, fontWeight: FontWeight.w600)),
        const Spacer(),
        Text(readOnly ? 'Read Only' : '', style: TextStyle(fontSize: 10, color: Colors.grey.shade500)),
      ]),
      TextField(
        controller: ctrl,
        readOnly: readOnly,
        keyboardType: type,
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        decoration: InputDecoration(
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 6),
          suffixIcon: readOnly ? null : const Icon(Icons.edit_outlined, size: 16, color: Colors.grey),
          border: UnderlineInputBorder(borderSide: BorderSide(color: Colors.grey.shade300)),
          enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: Colors.grey.shade200)),
        ),
      ),
    ]),
  );

  @override
  Widget build(BuildContext context) {
    final init = showName.isNotEmpty ? showName[0].toUpperCase() : 'J';
    return ListView(padding: const EdgeInsets.all(14), children: [
      Row(children: [
        Container(width: 36, height: 36, alignment: Alignment.center, decoration: BoxDecoration(color: const Color(0xFF0E2338), borderRadius: BorderRadius.circular(10)), child: const Text('JR', style: TextStyle(color: Color(0xFFF59E0B), fontWeight: FontWeight.w900, fontSize: 14))),
        const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Profile', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          Text('User Account', style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
        ])),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(color: Colors.grey.shade200, borderRadius: BorderRadius.circular(20)),
          child: Row(children: [
            Container(width: 7, height: 7, decoration: const BoxDecoration(color: Colors.grey, shape: BoxShape.circle)),
            const SizedBox(width: 5),
            Text('Offline', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.grey.shade700)),
          ]),
        ),
      ]),
      const SizedBox(height: 16),
      Center(child: CircleAvatar(radius: 36, backgroundColor: brandTeal, child: Text(init, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: Colors.white)))),
      const SizedBox(height: 8),
      Center(child: Text(showName, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
      Center(child: Text('$showRole • Zone A Godown', style: TextStyle(fontSize: 11, color: Colors.grey.shade600))),
      const SizedBox(height: 14),
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: Colors.grey.shade200)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('User Details', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          _fieldRow('Change Your Name', nameC),
          _fieldRow('Mobile Number', mobC, type: TextInputType.phone),
          _fieldRow('Employee ID', empC, readOnly: true),
          _fieldRow('Role', roleC),
          const SizedBox(height: 12),
          FilledButton(style: FilledButton.styleFrom(backgroundColor: brandTeal, minimumSize: const Size.fromHeight(44), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))), onPressed: saveProfile, child: const Text('Save Changes', style: TextStyle(fontWeight: FontWeight.w700))),
        ]),
      ),
    ]);
  }
}
