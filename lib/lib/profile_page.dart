import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'db.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});
  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final nameC = TextEditingController(), mobC = TextEditingController(), empC = TextEditingController(), roleC = TextEditingController();
  String showName = 'Jignesh Rathod', showRole = 'SAP Operator', photoPath = '';

  @override
  void initState() { super.initState(); loadProfile(); }

  Future<void> loadProfile() async {
    final nm = await Db.getCfg('op_name', 'Jignesh Rathod');
    final mb = await Db.getCfg('op_mob', ownerMobile);
    final em = await Db.getCfg('op_emp', 'EMP-001');
    final rl = await Db.getCfg('op_role', 'SAP Operator');
    final pp = await Db.getCfg('op_photo', '');
    if (!mounted) return;
    setState(() {
      nameC.text = nm; mobC.text = mb; empC.text = em; roleC.text = rl;
      showName = nm.trim().isEmpty ? 'Operator' : nm.trim();
      showRole = rl.trim().isEmpty ? 'Operator' : rl.trim();
      photoPath = pp;
    });
  }

  Future<void> pickPhoto() async {
    final res = await FilePicker.platform.pickFiles(type: FileType.image);
    final path = res?.files.firstOrNull?.path;
    if (path == null || path.isEmpty) return;
    await Db.setCfg('op_photo', path);
    if (mounted) setState(() => photoPath = path);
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
    final accent = Theme.of(context).colorScheme.primary;
    final cardBg = Theme.of(context).cardColor;
    final hasFile = photoPath.isNotEmpty && File(photoPath).existsSync();
    final init = showName.isNotEmpty ? showName[0].toUpperCase() : 'J';
    return ListView(padding: const EdgeInsets.all(14), children: [
      Row(children: [
        ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.asset('assets/logo.png', width: 36, height: 36, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Icon(Icons.warehouse, color: accent, size: 32))),
        const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Profile', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          Text('User Account', style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
        ])),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(color: Colors.grey.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(20)),
          child: Row(children: [
            Container(width: 7, height: 7, decoration: const BoxDecoration(color: Colors.grey, shape: BoxShape.circle)),
            const SizedBox(width: 5),
            const Text('Offline', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
          ]),
        ),
      ]),
      const SizedBox(height: 16),
      Center(child: GestureDetector(
        onTap: pickPhoto,
        child: CircleAvatar(
          radius: 38,
          backgroundColor: accent,
          backgroundImage: hasFile ? FileImage(File(photoPath)) : null,
          child: hasFile ? null : Text(init, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: Colors.white)),
        ),
      )),
      Center(child: TextButton.icon(onPressed: pickPhoto, icon: Icon(Icons.photo_camera_outlined, size: 16, color: accent), label: Text('Change Profile Photo', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: accent)))),
      Center(child: Text(showName, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
      Center(child: Text('$showRole • Zone A Godown', style: TextStyle(fontSize: 11, color: Colors.grey.shade600))),
      const SizedBox(height: 14),
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: cardBg, borderRadius: BorderRadius.circular(14), border: Border.all(color: Colors.grey.withValues(alpha: 0.25))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('User Details', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          _fieldRow('Change Your Name', nameC),
          _fieldRow('Mobile Number', mobC, type: TextInputType.phone),
          _fieldRow('Employee ID', empC, readOnly: true),
          _fieldRow('Role', roleC),
          const SizedBox(height: 12),
          FilledButton(style: FilledButton.styleFrom(backgroundColor: accent, minimumSize: const Size.fromHeight(44), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))), onPressed: saveProfile, child: const Text('Save Changes', style: TextStyle(fontWeight: FontWeight.w700))),
        ]),
      ),
    ]);
  }
}
