import 'package:flutter/material.dart';
import 'db.dart';
import 'pin_page.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});
  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final nameC = TextEditingController();
  final mobC = TextEditingController();
  final empC = TextEditingController();
  final roleC = TextEditingController();

  @override
  void initState() {
    super.initState();
    loadProfile();
  }

  Future<void> loadProfile() async {
    nameC.text = await Db.getCfg('op_name', 'Jignesh Rathod');
    mobC.text = await Db.getCfg('op_mob', ownerMobile);
    empC.text = await Db.getCfg('op_emp', 'EMP-001');
    roleC.text = await Db.getCfg('op_role', 'Store Keeper / Operator');
    if (mounted) setState(() {});
  }

  Future<void> saveProfile() async {
    await Db.setCfg('op_name', nameC.text.trim());
    await Db.setCfg('op_mob', mobC.text.trim());
    await Db.setCfg('op_emp', empC.text.trim());
    await Db.setCfg('op_role', roleC.text.trim());
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Profile saved.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    const b = OutlineInputBorder();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('Profile', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        Row(children: [
          Container(width: 8, height: 8, decoration: const BoxDecoration(color: Colors.grey, shape: BoxShape.circle)),
          const SizedBox(width: 6),
          Text('Offline Mode', style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
        ]),
        const SizedBox(height: 16),
        TextField(controller: nameC, decoration: const InputDecoration(labelText: 'Operator Name', border: b, isDense: true)),
        const SizedBox(height: 12),
        TextField(controller: mobC, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Mobile Number', border: b, isDense: true)),
        const SizedBox(height: 12),
        TextField(controller: empC, decoration: const InputDecoration(labelText: 'Employee ID', border: b, isDense: true)),
        const SizedBox(height: 12),
        TextField(controller: roleC, decoration: const InputDecoration(labelText: 'Role', border: b, isDense: true)),
        const SizedBox(height: 16),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: brandTeal, minimumSize: const Size.fromHeight(48)),
          onPressed: saveProfile,
          child: const Text('Save Changes'),
        ),
      ],
    );
  }
}
