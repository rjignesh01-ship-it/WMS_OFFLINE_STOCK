import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../db.dart';
import 'dart:io';

class _DeliveryLogEntry {
  final String time;
  final String poVendor;
  final String vehicle;
  final String delivery;
  final String room;
  final String sku;
  final String description;
  final String batch;
  final String location;
  final int qty;
  final bool damaged;

  const _DeliveryLogEntry({
    required this.time,
    required this.poVendor,
    required this.vehicle,
    required this.delivery,
    required this.room,
    required this.sku,
    required this.description,
    required this.batch,
    required this.location,
    required this.qty,
    required this.damaged,
  });
}
class _LocationAllocation {
  final String location;
  int qty;

  _LocationAllocation({
    required this.location,
    required this.qty,
  });
}

class InwardPage extends StatefulWidget {
  const InwardPage({super.key});

  @override
  State<InwardPage> createState() => _InwardPageState();
}

class _InwardPageState extends State<InwardPage> {
  final TextEditingController _poVendorCtrl = TextEditingController();
  final TextEditingController _vehicleCtrl = TextEditingController();
  final TextEditingController _deliveryCtrl = TextEditingController();
  final TextEditingController _skuSearchCtrl = TextEditingController();
  final TextEditingController _descriptionCtrl = TextEditingController();
  final TextEditingController _qtyCtrl = TextEditingController(text: '50');

  final List<String> _rooms = const ['CR1', 'CR2', 'DRY'];
  String _selectedRoom = 'CR1';

  List<Map<String, dynamic>> _allSkuRows = [];
  List<String> _filteredSkus = [];
  List<String> _batches = [];
  List<String> _locations = [];

  String? _selectedSku;
  String? _selectedBatch;
  String? _selectedLocation;
  final Set<String> _pickedLocations = {};
  bool _isDamaged = false;
  bool _isLoading = true;
  bool _isSaving = false;

  final List<_LocationAllocation> _allocations = [];
  final List<_DeliveryLogEntry> _deliveryLogs = [];

  int get _deliveryTotalQty =>
      _deliveryLogs.fold<int>(0, (sum, item) => sum + item.qty);

  int get _deliveryUniqueSkuCount =>
      _deliveryLogs.map((e) => e.sku).toSet().length;

  String _csvCell(String raw) {
    final clean = raw.replaceAll('"', '""');
    return '"$clean"';
  }

   Future<void> _ensureGrnTable() async {
    final db = await Db.get;
    await db.execute('''
      CREATE TABLE IF NOT EXISTS inward_grn_logs (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        time TEXT,
        po_vendor TEXT,
        vehicle TEXT,
        delivery TEXT,
        room TEXT,
        sku TEXT,
        description TEXT,
        batch TEXT,
        location TEXT,
        qty INTEGER,
        damaged INTEGER,
        grn_finished INTEGER DEFAULT 0
      )
    ''');
  }

  Future<void> _loadSavedGrnLogs() async {
    try {
      await _ensureGrnTable();
      final db = await Db.get;
      final rows = await db.query('inward_grn_logs', orderBy: 'id ASC');
      if (!mounted) return;
      setState(() {
        _deliveryLogs
          ..clear()
          ..addAll(
            rows.map(
              (r) => _DeliveryLogEntry(
                time: (r['time'] ?? '').toString(),
                poVendor: (r['po_vendor'] ?? '').toString(),
                vehicle: (r['vehicle'] ?? '').toString(),
                delivery: (r['delivery'] ?? '').toString(),
                room: (r['room'] ?? '').toString(),
                sku: (r['sku'] ?? '').toString(),
                description: (r['description'] ?? '').toString(),
                batch: (r['batch'] ?? '').toString(),
                location: (r['location'] ?? '').toString(),
                qty: int.tryParse((r['qty'] ?? 0).toString()) ?? 0,
                damaged: (r['damaged'] ?? 0) == 1,
              ),
            ),
          );
      });
    } catch (_) {}
  }

  Future<void> _saveEntriesToGrnTable(List<_DeliveryLogEntry> entries) async {
    if (entries.isEmpty) return;
    await _ensureGrnTable();
    final db = await Db.get;
    await db.transaction((txn) async {
      for (final e in entries) {
        await txn.insert('inward_grn_logs', {
          'time': e.time,
          'po_vendor': e.poVendor,
          'vehicle': e.vehicle,
          'delivery': e.delivery,
          'room': e.room,
          'sku': e.sku,
          'description': e.description,
          'batch': e.batch,
          'location': e.location,
          'qty': e.qty,
          'damaged': e.damaged ? 1 : 0,
          'grn_finished': 0,
        });
      }
    });
  }

   Future<void> _finishCurrentGrn() async {
    if (_isSaving) return;

    if (_allocations.isNotEmpty) {
      await _confirmInward();
    }

    await _loadSavedGrnLogs();
    if (_deliveryLogs.isEmpty) {
      _showMessage('Finish GRN કરવા માટે ઓછામાં ઓછી 1 એન્ટ્રી ઉમેરો.');
      return;
    }

    final currentVehicle = _vehicleCtrl.text.trim();
    final currentDelivery = _deliveryCtrl.text.trim();

    await _ensureGrnTable();
    final db = await Db.get;
    await db.update(
      'inward_grn_logs',
      {'grn_finished': 1},
      where: 'vehicle = ? AND delivery = ?',
      whereArgs: [currentVehicle, currentDelivery],
    );

    if (!mounted) return;
    setState(() {
      _poVendorCtrl.clear();
      _vehicleCtrl.clear();
      _deliveryCtrl.clear();
      _allocations.clear();
      _pickedLocations.clear();
      _isDamaged = false;
    });

    _showMessage(
      'GRN પૂર્ણ થયું (Vehicle: ${currentVehicle.isEmpty ? '-' : currentVehicle}, Delivery: ${currentDelivery.isEmpty ? '-' : currentDelivery}). જૂનો ડેટા સુરક્ષિત છે; હવે નવું Vehicle શરૂ કરો.',
    );
  }
  Future<void> _downloadDeliveryCsv() async {
    await _loadSavedGrnLogs();
    if (_deliveryLogs.isEmpty) {
      _showMessage('ડાઉનલોડ કરવા માટે કોઈ Inward GRN ડેટા નથી.');
      return;
    }

    try {
      final buf = StringBuffer();
      buf.writeln(
        'Time,PO_Vendor,Vehicle,Delivery,Room,SKU,Description,Batch,Location,Qty,Damaged',
      );
      for (final item in _deliveryLogs) {
        buf.writeln([
          _csvCell(item.time),
          _csvCell(item.poVendor),
          _csvCell(item.vehicle),
          _csvCell(item.delivery),
          _csvCell(item.room),
          _csvCell(item.sku),
          _csvCell(item.description),
          _csvCell(item.batch),
          _csvCell(item.location),
          item.qty.toString(),
          item.damaged ? 'YES' : 'NO',
        ].join(','));
      }
      buf.writeln(',,,,,,,,,$_deliveryTotalQty,TOTAL');

      final stamp = DateTime.now().millisecondsSinceEpoch;
      final fileName = 'INWARD_ALL_GRN_$stamp.csv';
      final downloadDir = Directory('/storage/emulated/0/Download');
      final targetDir =
          await downloadDir.exists() ? downloadDir : Directory.systemTemp;
      final file = File('${targetDir.path}/$fileName');
      await file.writeAsString(buf.toString());

      await _ensureGrnTable();
      final db = await Db.get;
      await db.delete('inward_grn_logs');

      if (!mounted) return;
      setState(() {
        _deliveryLogs.clear();
      });

      _showMessage('Download થઈ ગઈ અને GRN યાદી સાફ થઈ: ${file.path}');
    } catch (e) {
      _showMessage('Download કરવામાં ભૂલ આવી (ડેટા સુરક્ષિત છે): $e');
    }
  }
    @override
  void initState() {
    super.initState();
    _loadInitialData();
        _loadSavedGrnLogs();
  }

  @override
  void dispose() {
    _poVendorCtrl.dispose();
    _vehicleCtrl.dispose();
    _deliveryCtrl.dispose();
    _skuSearchCtrl.dispose();
    _descriptionCtrl.dispose();
    _qtyCtrl.dispose();
    super.dispose();
  }

  String _normalizeRoom(String raw) {
    final value = raw.trim().toUpperCase();
    if (value == 'DB4' ||
        value == 'DB5' ||
        value == 'DR4' ||
        value == 'DR5' ||
        value == 'D1' ||
        value == 'DRY') {
      return 'DRY';
    }
    if (value == 'CR2') return 'CR2';
    return 'CR1';
  }

  bool _isOverflowLocation(String loc) {
    return loc.trim().toUpperCase().contains('OVER_FLOW');
  }

  Future<void> _loadInitialData() async {
    setState(() => _isLoading = true);
    try {
            final db = await Db.get;
      final rawRows = await db.query('s');
      _allSkuRows = rawRows.map((r) {
        final rm = (r['rm'] ?? '').toString();
        return <String, dynamic>{
          'room': normRoom(rm) == 'D1' ? 'DRY' : normRoom(rm),
          'sku': (r['sku'] ?? '').toString(),
          'description': (r['dsc'] ?? '').toString(),
          'batch': (r['bat'] ?? '').toString(),
          'location': (r['loc'] ?? '').toString(),
          'qty': r['qty'] ?? 0,
        };
      }).toList();
      _applyRoomFilter();
    } catch (_) {
      _allSkuRows = [];
      _filteredSkus = [];
      _batches = [];
      _locations = [];
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _applyRoomFilter() {
    final query = _skuSearchCtrl.text.trim().toLowerCase();
    final roomRows = _allSkuRows.where((r) {
      final room = _normalizeRoom((r['room'] ?? '').toString());
      return room == _selectedRoom;
    }).toList();

    final skuSet = <String>{};
    for (final r in roomRows) {
      final sku = (r['sku'] ?? '').toString().trim();
      if (sku.isEmpty) continue;
      if (query.isEmpty ||
          sku.toLowerCase().contains(query) ||
          sku.toLowerCase().endsWith(query)) {
        skuSet.add(sku);
      }
    }

    final skus = skuSet.toList()..sort();
    _filteredSkus = skus;

    if (_selectedSku == null || !_filteredSkus.contains(_selectedSku)) {
      _selectedSku = _filteredSkus.isNotEmpty ? _filteredSkus.first : null;
    }

    _syncSkuDetails();
    _syncLocations(roomRows);
  }

   void _syncSkuDetails() {
    if (_selectedSku == null) {
      _descriptionCtrl.text = '';
      _batches = [];
      _selectedBatch = null;
      return;
    }

    final matching = _allSkuRows.where((r) {
      return _normalizeRoom((r['room'] ?? '').toString()) == _selectedRoom &&
          (r['sku'] ?? '').toString().trim() == _selectedSku;
    }).toList();

    String desc = '';
    final batchSet = <String>{};
    for (final r in matching) {
      if (desc.isEmpty) {
        desc = (r['description'] ?? '').toString().trim();
      }
      final batch = (r['batch'] ?? '').toString().trim();
      if (batch.isNotEmpty) {
        batchSet.add(batch);
      }
    }

    // નવો બનાવેલો Batch (જે હજી DB માં ન હોય) તેને પણ સાચવી રાખો
    if (_selectedBatch != null && _selectedBatch!.trim().isNotEmpty) {
      batchSet.add(_selectedBatch!.trim());
    }
    for (final log in _deliveryLogs) {
      if (log.room == _selectedRoom &&
          log.sku == _selectedSku &&
          log.batch.trim().isNotEmpty) {
        batchSet.add(log.batch.trim());
      }
    }

    _descriptionCtrl.text = desc;
    _batches = batchSet.toList()..sort();
    if (_selectedBatch == null || !_batches.contains(_selectedBatch)) {
      _selectedBatch = _batches.isNotEmpty ? _batches.first : null;
    }
  }
  }

  void _syncLocations(List<Map<String, dynamic>> roomRows) {
    final locSet = <String>{};
    for (final r in roomRows) {
      final loc = (r['location'] ?? '').toString().trim();
      if (loc.isNotEmpty && !_isOverflowLocation(loc)) {
        locSet.add(loc);
      }
    }

    final sorted = locSet.toList()..sort();
    _locations = sorted;
    _pickedLocations.removeWhere((loc) => !_locations.contains(loc));

    if (_selectedLocation == null || !_locations.contains(_selectedLocation)) {
      _selectedLocation = _locations.isNotEmpty ? _locations.first : null;
    }
  }
  int get _currentQty => int.tryParse(_qtyCtrl.text.trim()) ?? 0;

  int get _addedTotalQty =>
      _allocations.fold<int>(0, (sum, item) => sum + item.qty);

  int get _previewMultiQty => _pickedLocations.length * _currentQty;

  int get _grandTotalQty {
    if (_allocations.isNotEmpty) return _addedTotalQty;
    if (_pickedLocations.isNotEmpty) return _previewMultiQty;
    return _currentQty;
  }

  void _stepQty(int delta) {
    final next = (_currentQty + delta).clamp(0, 999999);
    setState(() {
      _qtyCtrl.text = next.toString();
    });
  }

  void _addSingleLocationEntry() {
    final loc = _selectedLocation;
    final qty = _currentQty;

    if (loc == null || loc.isEmpty || _isOverflowLocation(loc)) {
      _showMessage('કૃપા કરીને માન્ય Location પસંદ કરો.');
      return;
    }
    if (qty <= 0) {
      _showMessage('કૃપા કરીને 0 થી વધુ Quantity નાખો.');
      return;
    }

    setState(() {
      final existingIdx =
          _allocations.indexWhere((element) => element.location == loc);
      if (existingIdx >= 0) {
        _allocations[existingIdx].qty += qty;
      } else {
        _allocations.add(_LocationAllocation(location: loc, qty: qty));
      }

      final currentLocIndex = _locations.indexOf(loc);
      if (currentLocIndex >= 0 && _locations.length > 1) {
        for (int offset = 1; offset <= _locations.length; offset++) {
          final candidate =
              _locations[(currentLocIndex + offset) % _locations.length];
          final alreadyUsed =
              _allocations.any((entry) => entry.location == candidate);
          if (!alreadyUsed) {
            _selectedLocation = candidate;
            break;
          }
        }
      }
    });

    _showMessage('$loc માં $qty pcs ઉમેરાઈ ગયા.');
  }

  Future<void> _openMultiLocationPicker() async {
    if (_locations.isEmpty) {
      _showMessage('આ Room માં કોઈ માન્ય Location મળ્યું નથી.');
      return;
    }

    final tempSelected = Set<String>.from(_pickedLocations);
    String search = '';

    final confirmed = await showModalBottomSheet<Set<String>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final filtered = _locations.where((loc) {
              if (search.isEmpty) return true;
              return loc.toLowerCase().contains(search.toLowerCase());
            }).toList();

            return DraggableScrollableSheet(
              expand: false,
              initialChildSize: 0.8,
              minChildSize: 0.5,
              maxChildSize: 0.95,
              builder: (_, scrollCtrl) {
                return Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Locations પસંદ કરો (${tempSelected.length})',
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          TextButton(
                            onPressed: () {
                              setModalState(() => tempSelected.clear());
                            },
                            child: const Text('Clear'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        decoration: InputDecoration(
                          hintText: 'Location શોધો (દા.ત. A-001)',
                          prefixIcon: const Icon(Icons.search),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          isDense: true,
                        ),
                        onChanged: (val) {
                          setModalState(() => search = val.trim());
                        },
                      ),
                      const SizedBox(height: 8),
                      Expanded(
                        child: ListView.builder(
                          controller: scrollCtrl,
                          itemCount: filtered.length,
                          itemBuilder: (_, idx) {
                            final loc = filtered[idx];
                            final checked = tempSelected.contains(loc);
                            return CheckboxListTile(
                              dense: true,
                              value: checked,
                              title: Text(
                                loc,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              subtitle: _currentQty > 0
                                  ? Text('+$_currentQty pcs')
                                  : null,
                              onChanged: (val) {
                                setModalState(() {
                                  if (val == true) {
                                    tempSelected.add(loc);
                                  } else {
                                    tempSelected.remove(loc);
                                  }
                                });
                              },
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 8),
                      FilledButton(
                        onPressed: () => Navigator.pop(ctx, tempSelected),
                        child: Text(
                          'Done (${tempSelected.length} Locations)',
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );

    if (confirmed != null) {
      setState(() {
        _pickedLocations
          ..clear()
          ..addAll(confirmed);
        if (_pickedLocations.isNotEmpty) {
          _selectedLocation = _pickedLocations.first;
        }
      });
    }
  }

  void _addSelectedLocationsWithSameQty() {
    final qty = _currentQty;
    if (qty <= 0) {
      _showMessage('કૃપા કરીને 0 થી વધુ Pallet Quantity નાખો.');
      return;
    }

    if (_pickedLocations.isEmpty) {
      _addSingleLocationEntry();
      return;
    }

    final targets = _pickedLocations.toList();
    setState(() {
      for (final loc in targets) {
        if (_isOverflowLocation(loc)) continue;
        final existingIdx =
            _allocations.indexWhere((element) => element.location == loc);
        if (existingIdx >= 0) {
          _allocations[existingIdx].qty += qty;
        } else {
          _allocations.add(_LocationAllocation(location: loc, qty: qty));
        }
      }
      _pickedLocations.clear();
    });

    _showMessage(
      '${targets.length} Locations માં દરેકમાં $qty pcs ઉમેરાઈ ગયા.',
    );
  }

  void _removeAllocation(int index) {
    setState(() {
      _allocations.removeAt(index);
    });
  }
  Future<void> _confirmInward() async {
    if (_isSaving) return;

    if (_selectedSku == null || _selectedSku!.isEmpty) {
      _showMessage('કૃપા કરીને 2. SKU પસંદ કરો.');
      return;
    }
    if (_selectedBatch == null || _selectedBatch!.isEmpty) {
      _showMessage('કૃપા કરીને 4. Batch પસંદ કરો.');
      return;
    }

    final List<_LocationAllocation> toSave = List.from(_allocations);
    if (toSave.isEmpty) {
      if (_currentQty <= 0) {
        _showMessage('કૃપા કરીને Quantity નાખો.');
        return;
      }

      final targets = _pickedLocations.isNotEmpty
          ? _pickedLocations.toList()
          : (_selectedLocation != null &&
                  _selectedLocation!.isNotEmpty &&
                  !_isOverflowLocation(_selectedLocation!)
              ? [_selectedLocation!]
              : <String>[]);

      if (targets.isEmpty) {
        _showMessage('કૃપા કરીને 5. Location પસંદ કરો.');
        return;
      }

      for (final loc in targets) {
        toSave.add(_LocationAllocation(location: loc, qty: _currentQty));
      }
    }

    setState(() => _isSaving = true);
    try {
           final db = await Db.get;
      final dbRoom = _selectedRoom == 'DRY' ? 'D1' : _selectedRoom;
      final sku = _selectedSku!;
      final desc = _descriptionCtrl.text.trim();
      final batch = _selectedBatch!;

      await db.transaction((txn) async {
        for (final entry in toSave) {
          final existing = await txn.query(
            's',
            where: 'rm = ? AND sku = ? AND bat = ? AND loc = ?',
            whereArgs: [dbRoom, sku, batch, entry.location],
            limit: 1,
          );

          if (existing.isNotEmpty) {
            final row = existing.first;
            final currentQty =
                (double.tryParse((row['qty'] ?? 0).toString()) ?? 0).round();
            await txn.update(
              's',
              {
                'qty': currentQty + entry.qty,
                'dsc': desc,
              },
              where: 'id = ?',
              whereArgs: [row['id']],
            );
          } else {
            await txn.insert('s', {
              'rm': dbRoom,
              'fl': '',
              'loc': entry.location,
              'sku': sku,
              'dsc': desc,
              'bat': batch,
              'qty': entry.qty,
            });
          }
        }
      });
      final totalSaved =
          toSave.fold<int>(0, (sum, item) => sum + item.qty);
      final locCount = toSave.length;
      final nowStr = DateTime.now().toIso8601String();
      final poVendorText = _poVendorCtrl.text.trim();
      final vehicleText = _vehicleCtrl.text.trim();
      final deliveryText = _deliveryCtrl.text.trim();
      final damagedFlag = _isDamaged;

      setState(() {
        for (final entry in toSave) {
          _deliveryLogs.add(
            _DeliveryLogEntry(
              time: nowStr,
              poVendor: poVendorText,
              vehicle: vehicleText,
              delivery: deliveryText,
              room: _selectedRoom,
              sku: sku,
              description: desc,
              batch: batch,
              location: entry.location,
              qty: entry.qty,
              damaged: damagedFlag,
            ),
          );
        }
        _allocations.clear();
        _pickedLocations.clear();
        _isDamaged = false;
      });
            final addedEntries = toSave
          .map(
            (entry) => _DeliveryLogEntry(
              time: nowStr,
              poVendor: poVendorText,
              vehicle: vehicleText,
              delivery: deliveryText,
              room: _selectedRoom,
              sku: sku,
              description: desc,
              batch: batch,
              location: entry.location,
              qty: entry.qty,
              damaged: damagedFlag,
            ),
          )
          .toList();
      await _saveEntriesToGrnTable(addedEntries);
         await _loadInitialData();
      _showMessage(
        '$locCount Locations માં કુલ $totalSaved pcs સફળતાપૂર્વક સેવ થયા.',
      );
    } catch (e) {
      _showMessage('સેવ કરવામાં ભૂલ આવી: $e');
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  void _showMessage(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg)),
    );
  }

  InputDecoration _boxDecoration(String label, {Widget? prefixIcon}) {
    return InputDecoration(
      labelText: label,
      prefixIcon: prefixIcon,
      filled: true,
      fillColor: Theme.of(context).colorScheme.surface,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    );
  }
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final totalPcs = _grandTotalQty;
    final selectedCount = _pickedLocations.length;

    return Scaffold(
               appBar: AppBar(
        title: const Text('JR WMS // Stock Inward'),
        actions: [
          IconButton(
            tooltip: 'Download All GRN CSV',
            onPressed: _downloadDeliveryCsv,
            icon: const Icon(Icons.download_rounded),
          ),
          TextButton.icon(
                      onPressed: _finishCurrentGrn,
            icon: const Icon(Icons.done_all_rounded, size: 18),
            label: const Text('Finish GRN'),
          ),
        ],
      ),
      body: SafeArea(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : Column(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextField(
                            controller: _poVendorCtrl,
                            decoration: _boxDecoration(
                              'PO-884021 // Vendor Name',
                              prefixIcon: const Icon(Icons.receipt_long),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _vehicleCtrl,
                                  decoration: _boxDecoration('Vehicle Number'),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: TextField(
                                  controller: _deliveryCtrl,
                                  decoration: _boxDecoration('Delivery Number'),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<String>(
                            value: _selectedRoom,
                            decoration:
                                _boxDecoration('1. Room (CR1 / CR2 / DRY)'),
                            items: _rooms
                                .map(
                                  (room) => DropdownMenuItem(
                                    value: room,
                                    child: Text(room),
                                  ),
                                )
                                .toList(),
                            onChanged: (value) {
                              if (value == null) return;
                              setState(() {
                                _selectedRoom = value;
                                _pickedLocations.clear();
                            
                                _applyRoomFilter();
                              });
                            },
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _skuSearchCtrl,
                            decoration: _boxDecoration(
                              'Search SKU / Last 4 Digits',
                              prefixIcon: const Icon(Icons.qr_code_scanner),
                            ),
                            onChanged: (_) {
                              setState(() {
                                _applyRoomFilter();
                              });
                            },
                          ),
                          const SizedBox(height: 12),
                          Card(
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                              side: BorderSide(color: cs.outlineVariant),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  DropdownButtonFormField<String>(
                                    value: _selectedSku,
                                    isExpanded: true,
                                    decoration: _boxDecoration('2. SKU'),
                                    items: _filteredSkus
                                        .map(
                                          (sku) => DropdownMenuItem(
                                            value: sku,
                                            child: Text(sku),
                                          ),
                                        )
                                        .toList(),
                                    onChanged: (value) {
                                      setState(() {
                                        _selectedSku = value;
                                       
                                        _syncSkuDetails();
                                      });
                                    },
                                  ),
                                  const SizedBox(height: 12),
                                  TextField(
                                    controller: _descriptionCtrl,
                                    readOnly: true,
                                    decoration:
                                        _boxDecoration('3. Description'),
                                  ),
                                  const SizedBox(height: 12),
                                                                   DropdownButtonFormField<String>(
                                    value: _batches.contains(_selectedBatch)
                                        ? _selectedBatch
                                        : null,
                                    isExpanded: true,
                                    decoration: _boxDecoration('4. Batch'),
                                    items: [
                                      const DropdownMenuItem<String>(
                                        value: '__NEW_BATCH__',
                                        child: Text(
                                          '+ New Batch Create',
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                      ..._batches.map(
                                        (batch) => DropdownMenuItem<String>(
                                          value: batch,
                                          child: Text(batch),
                                        ),
                                      ),
                                    ],
                                    onChanged: (value) async {
                                      if (value == '__NEW_BATCH__') {
                                        final ctrl = TextEditingController();
                                        final added = await showDialog<String>(
                                          context: context,
                                          builder: (ctx) => AlertDialog(
                                            title: const Text('New Batch બનાવો'),
                                            content: TextField(
                                              controller: ctrl,
                                              autofocus: true,
                                              textCapitalization:
                                                  TextCapitalization.characters,
                                              decoration: const InputDecoration(
                                                hintText: 'નવો Batch નંબર લખો',
                                                border: OutlineInputBorder(),
                                              ),
                                            ),
                                            actions: [
                                              TextButton(
                                                onPressed: () =>
                                                    Navigator.pop(ctx),
                                                child: const Text('Cancel'),
                                              ),
                                              FilledButton(
                                                onPressed: () {
                                                  final val = ctrl.text
                                                      .trim()
                                                      .toUpperCase();
                                                  if (val.isNotEmpty) {
                                                    Navigator.pop(ctx, val);
                                                  }
                                                },
                                                child: const Text('Add'),
                                              ),
                                            ],
                                          ),
                                        );
                                        ctrl.dispose();
                                        if (added != null &&
                                            added.isNotEmpty &&
                                            mounted) {
                                          setState(() {
                                            if (!_batches.contains(added)) {
                                              _batches.insert(0, added);
                                            }
                                            _selectedBatch = added;
                                          });
                                        }
                                        return;
                                      }
                                      setState(() {
                                        _selectedBatch = value;
                                      });
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<String>(
                            value: _selectedLocation,
                            isExpanded: true,
                            decoration: _boxDecoration(
                              '5. Location (${_locations.length})',
                            ),
                            items: _locations
                                .map(
                                  (loc) => DropdownMenuItem(
                                    value: loc,
                                    child: Text(loc),
                                  ),
                                )
                                .toList(),
                            onChanged: (value) {
                              setState(() {
                                _selectedLocation = value;
                              });
                            },
                          ),
                          const SizedBox(height: 10),
                          OutlinedButton.icon(
                            onPressed: _openMultiLocationPicker,
                            icon: const Icon(Icons.checklist_rounded),
                            label: Text(
                              selectedCount == 0
                                  ? 'Multi-Select Locations (${_locations.length})'
                                  : 'Selected: $selectedCount Locations (બદલો)',
                            ),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 13),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                          ),
                          if (_pickedLocations.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: _pickedLocations.map((loc) {
                                return InputChip(
                                  label: Text(loc),
                                  onDeleted: () {
                                    setState(() {
                                      _pickedLocations.remove(loc);
                                    });
                                  },
                                );
                              }).toList(),
                            ),
                          ],
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              IconButton.outlined(
                                onPressed: () => _stepQty(-1),
                                icon: const Icon(Icons.remove),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: TextField(
                                  controller: _qtyCtrl,
                                  textAlign: TextAlign.center,
                                  keyboardType: TextInputType.number,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                  ],
                                  style: const TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                  ),
                                  decoration: _boxDecoration(
                                    'Received / Pallet Quantity',
                                  ),
                                  onChanged: (_) => setState(() {}),
                                ),
                              ),
                              const SizedBox(width: 10),
                              IconButton.outlined(
                                onPressed: () => _stepQty(1),
                                icon: const Icon(Icons.add),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          OutlinedButton.icon(
                            onPressed: _addSingleLocationEntry,
                            icon: const Icon(Icons.add_location_alt_outlined),
                            label: Text(
                              '+ Add Location Qty (${_selectedLocation ?? '-'} : $_currentQty pcs)',
                            ),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 13),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          FilledButton.tonalIcon(
                            onPressed: _addSelectedLocationsWithSameQty,
                            icon: const Icon(Icons.library_add_check_outlined),
                            label: Text(
                              selectedCount > 0
                                  ? 'Add $selectedCount Locations × $_currentQty pcs ($_previewMultiQty pcs)'
                                  : 'Add Multi Locations × $_currentQty pcs',
                            ),
                            style: FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 13),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                          ),
                          if (_allocations.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            Card(
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                                side: BorderSide(color: cs.primary),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(10),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Text(
                                      'Added Locations (${_allocations.length}) • Total: $_addedTotalQty pcs',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: cs.primary,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    ...List.generate(_allocations.length, (i) {
                                      final item = _allocations[i];
                                      return ListTile(
                                        dense: true,
                                        contentPadding: EdgeInsets.zero,
                                        leading: CircleAvatar(
                                          radius: 13,
                                          child: Text(
                                            '${i + 1}',
                                            style:
                                                const TextStyle(fontSize: 12),
                                          ),
                                        ),
                                        title: Text(
                                          item.location,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        trailing: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              '${item.qty} pcs',
                                              style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                            IconButton(
                                              icon: const Icon(
                                                Icons.delete_outline,
                                                size: 20,
                                              ),
                                              onPressed: () =>
                                                  _removeAllocation(i),
                                            ),
                                          ],
                                        ),
                                      );
                                    }),
                                  ],
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: cs.surface,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: cs.outlineVariant),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  'Damaged / Defective Items',
                                  style: TextStyle(fontWeight: FontWeight.w600),
                                ),
                                Switch(
                                  value: _isDamaged,
                                  onChanged: (val) {
                                    setState(() => _isDamaged = val);
                                  },
                                ),
                              ],
                            ),
                          ),
                                                    if (_deliveryLogs.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            Card(
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                                side: BorderSide(color: cs.primary),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          'Delivery Total: $_deliveryTotalQty pcs',
                                          style: TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.bold,
                                            color: cs.primary,
                                          ),
                                        ),
                                        Text(
                                          'SKUs: $_deliveryUniqueSkuCount | Entries: ${_deliveryLogs.length}',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    ...List.generate(_deliveryLogs.length, (i) {
                                      final log = _deliveryLogs[i];
                                      return ListTile(
                                        dense: true,
                                        contentPadding: EdgeInsets.zero,
                                        title: Text(
                                          '${log.sku} • ${log.batch} • ${log.location}',
                                          style: const TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        subtitle: log.description.isNotEmpty
                                            ? Text(
                                                log.description,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              )
                                            : null,
                                        trailing: Text(
                                          '${log.qty} pcs',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      );
                                    }),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                    child: SizedBox(
                      width: double.infinity,
                      height: 52,
                                           child: FilledButton(
                        onPressed: _isSaving ? null : _confirmInward,
                        style: FilledButton.styleFrom(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(26),
                          ),
                        ),
                        child: Text(
                      _isSaving
                              ? 'Saving...'
                              : 'Confirm Inward ($totalPcs pcs) →',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
