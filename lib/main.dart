import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:shared_preferences/shared_preferences.dart';

String? _initError;

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp();
    await MobileAds.instance.initialize();
  } catch (e) {
    _initError = e.toString();
  }
  runApp(const VipNptEcosystemApp());
}

class AdIds {
  static String get bannerUnitId => Platform.isAndroid
      ? 'ca-app-pub-3940256099942544/6300978111'
      : 'ca-app-pub-3940256099942544/2934735716';
}

class VipNptEcosystemApp extends StatelessWidget {
  const VipNptEcosystemApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'VIP NPT - Bán Hàng',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFFFF9800)),
        scaffoldBackgroundColor: const Color(0xFFF5F5F7),
        useMaterial3: true,
      ),
      home: _initError == null
          ? const SplashEntryScreen()
          : Scaffold(
              body: Center(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text('Lỗi khởi tạo: $_initError'),
                ),
              ),
            ),
    );
  }
}

class SplashEntryScreen extends StatefulWidget {
  const SplashEntryScreen({super.key});

  @override
  State<SplashEntryScreen> createState() => _SplashEntryScreenState();
}

class _SplashEntryScreenState extends State<SplashEntryScreen> {
  double _sliderValue = 1.0;

  String get _modeLabel {
    switch (_sliderValue.round()) {
      case 0:
        return 'ĂN';
      case 1:
        return 'UỐNG';
      default:
        return 'ĂN UỐNG';
    }
  }

  @override
  Widget build(BuildContext context) {
    const darkBrown = Color(0xFF3E1800);
    const greenText = Color(0xFF008A1E);

    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFFFF200), Color(0xFFFFE500), Color(0xFFFFCC00)],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
            child: Column(
              children: [
                const SizedBox(height: 16),
                const Text(
                  'VIP NPT',
                  style: TextStyle(
                    fontSize: 48,
                    fontWeight: FontWeight.w900,
                    fontStyle: FontStyle.italic,
                    color: darkBrown,
                  ),
                ),
                const SizedBox(height: 6),
                const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.phone, color: darkBrown),
                    SizedBox(width: 8),
                    Text(
                      '081 9914199',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: darkBrown,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 28),
                const Text(
                  'HỆ SINH THÁI',
                  style: TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w900,
                    color: darkBrown,
                  ),
                ),
                const Text(
                  'BÁN HÀNG',
                  style: TextStyle(
                    fontSize: 40,
                    fontWeight: FontWeight.w900,
                    color: greenText,
                  ),
                ),
                const Spacer(),
                Row(
                  children: [
                    _modeCard(0, 'ĂN', Icons.restaurant, darkBrown),
                    const SizedBox(width: 10),
                    _modeCard(1, 'UỐNG', Icons.local_cafe, darkBrown),
                    const SizedBox(width: 10),
                    _modeCard(2, 'ĂN UỐNG', Icons.fastfood, darkBrown),
                  ],
                ),
                const SizedBox(height: 18),
                Slider(
                  value: _sliderValue,
                  min: 0,
                  max: 2,
                  divisions: 2,
                  activeColor: darkBrown,
                  onChanged: (v) => setState(() => _sliderValue = v),
                ),
                const Text(
                  'kéo trượt để lựa chọn',
                  style: TextStyle(
                    fontStyle: FontStyle.italic,
                    fontWeight: FontWeight.w700,
                    color: darkBrown,
                  ),
                ),
                const SizedBox(height: 22),
                SizedBox(
                  width: double.infinity,
                  height: 60,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: darkBrown,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(30),
                      ),
                    ),
                    icon: const Icon(Icons.arrow_forward),
                    label: const Text(
                      'ĐĂNG NHẬP',
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
                    ),
                    onPressed: () {
                      Navigator.pushReplacement(
                        context,
                        MaterialPageRoute(
                          builder: (_) => GateScreen(modeLabel: _modeLabel),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _modeCard(int idx, String label, IconData icon, Color darkBrown) {
    final active = _sliderValue.round() == idx;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _sliderValue = idx.toDouble()),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            color: active ? Colors.white : const Color(0xFFFFF3CC),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: darkBrown, width: active ? 3 : 1),
          ),
          child: Column(
            children: [
              Icon(icon, color: darkBrown, size: 32),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(fontWeight: FontWeight.w900, color: darkBrown),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class GateScreen extends StatefulWidget {
  final String modeLabel;
  const GateScreen({super.key, required this.modeLabel});

  @override
  State<GateScreen> createState() => _GateScreenState();
}

class _GateScreenState extends State<GateScreen> {
  final _shopCtrl = TextEditingController(text: 'VIP-NPT-01');
  final _actorCtrl = TextEditingController(text: 'Máy 1');

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    _shopCtrl.text = p.getString('shop_code') ?? 'VIP-NPT-01';
    _actorCtrl.text = p.getString('actor_name') ?? 'Máy 1';
    if (mounted) setState(() {});
  }

  Future<void> _enter() async {
    final shop =
        _shopCtrl.text.trim().isEmpty ? 'VIP-NPT-01' : _shopCtrl.text.trim();
    final actor =
        _actorCtrl.text.trim().isEmpty ? 'Nhân viên' : _actorCtrl.text.trim();
    final p = await SharedPreferences.getInstance();
    await p.setString('shop_code', shop);
    await p.setString('actor_name', actor);
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => PosBoardScreen(
          shopCode: shop,
          actorName: actor,
          modeLabel: widget.modeLabel,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const darkBrown = Color(0xFF3E1800);
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFFFF9800),
        foregroundColor: Colors.white,
        title: Text('Chế độ: ${widget.modeLabel}'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TextField(
              controller: _shopCtrl,
              decoration: const InputDecoration(
                labelText: 'Mã quán chung (6 máy nhập giống nhau)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _actorCtrl,
              decoration: const InputDecoration(
                labelText: 'Tên máy / nhân viên (vd: Quầy, Máy 2)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: darkBrown,
                  foregroundColor: Colors.white,
                ),
                onPressed: _enter,
                child: const Text(
                  'VÀO HỆ THỐNG VIP NPT',
                  style: TextStyle(fontWeight: FontWeight.w900),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class PosBoardScreen extends StatefulWidget {
  final String shopCode;
  final String actorName;
  final String modeLabel;
  const PosBoardScreen({
    super.key,
    required this.shopCode,
    required this.actorName,
    required this.modeLabel,
  });

  @override
  State<PosBoardScreen> createState() => _PosBoardScreenState();
}

class _PosBoardScreenState extends State<PosBoardScreen> {
  int _navTab = 0; // 0: Trang chủ, 1: Báo cáo, 2: Kiểm soát, 3: Thiết lập
  int _homeSection = 0; // 0: Hub, 1: Tại bàn, 2: Tại quầy
  String _zoneId = 'via_he';
  DateTime _selectedDay = DateTime.now();
  BannerAd? _bannerAd;
  bool _bannerLoaded = false;

  final _defaultMenu = [
    {'id': 'm1', 'name': 'CF Vip pha máy', 'group': 'Cà phê', 'price': 15000},
    {'id': 'm2', 'name': 'Cà phê Sữa', 'group': 'Cà phê', 'price': 18000},
    {'id': 'm3', 'name': 'Cafe PHIN', 'group': 'Cà phê', 'price': 12000},
    {'id': 'm4', 'name': 'Cf MUỐI', 'group': 'Cà phê', 'price': 22000},
    {'id': 'm5', 'name': 'Sinh Tố Mãng Cầu', 'group': 'Sinh tố', 'price': 28000},
    {'id': 'm6', 'name': 'Trà Lipton', 'group': 'Trà', 'price': 14000},
    {'id': 'm7', 'name': 'Sữa chua lắc Dâu', 'group': 'Sữa chua', 'price': 33000},
    {'id': 'm8', 'name': 'Gói SAIGON', 'group': 'Lon/Gói', 'price': 19000},
  ];

  final List _counterCart = [];
  int _discount = 0;
  int _surcharge = 0;
  String _paymentMethod = 'Tiền mặt';

  @override
  void initState() {
    super.initState();
    _loadBanner();
  }

  void _loadBanner() {
    final ad = BannerAd(
      adUnitId: AdIds.bannerUnitId,
      size: AdSize.banner,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (ad) => setState(() {
          _bannerAd = ad as BannerAd;
          _bannerLoaded = true;
        }),
        onAdFailedToLoad: (ad, _) => ad.dispose(),
      ),
    );
    ad.load();
  }

  @override
  void dispose() {
    _bannerAd?.dispose();
    super.dispose();
  }

  DocumentReference get _shopRef =>
      FirebaseFirestore.instance.collection('shops').doc(widget.shopCode);
  CollectionReference get _tablesCol => _shopRef.collection('tables');
  CollectionReference get _logsCol => _shopRef.collection('audit_logs');
  CollectionReference get _ordersCol => _shopRef.collection('orders');

  Map<String, dynamic>? _asMap(Object? raw) {
    if (raw is Map<String, dynamic>) return raw;
    if (raw is Map) return Map<String, dynamic>.from(raw);
    return null;
  }

  List _parseItems(Object? raw) {
    if (raw is! List) return const [];
    final out = [];
    for (final e in raw) {
      final m = _asMap(e);
      if (m != null) out.add(m);
    }
    return out;
  }

  String _zoneLabel(String id) =>
      id == 'trong_nha' ? 'Trong nhà' : (id == 'vong' ? 'Võng' : 'Vỉa hè');
  String _unitLabel(String id) => id == 'vong' ? 'Võng' : 'Bàn';
  String _targetName(String zoneId, int idx) =>
      '${_zoneLabel(zoneId)} • ${_unitLabel(zoneId)} $idx';

  String _vnd(int n) {
    final neg = n < 0;
    final s = n.abs().toString();
    final b = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
      b.write(s[i]);
    }
    return '${neg ? '-' : ''}${b.toString()}đ';
  }

  String _dateLabel(DateTime d) {
    final now = DateTime.now();
    final same = d.year == now.year && d.month == now.month && d.day == now.day;
    final dd = d.day.toString().padLeft(2, '0');
    final mm = d.month.toString().padLeft(2, '0');
    return same ? 'Hôm nay, $dd/$mm/${d.year}' : '$dd/$mm/${d.year}';
  }

  String _shiftName(int hour) {
    if (hour < 12) return 'Ca sáng';
    if (hour < 17) return 'Ca chiều';
    return 'Ca tối';
  }

  void _writeLog(
    Transaction tx, {
    required String action,
    required String target,
    required String detail,
    int amount = 0,
  }) {
    tx.set(_logsCol.doc(), {
      'action': action,
      'actor': widget.actorName,
      'target': target,
      'detail': detail,
      'amount': amount,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> _logSimple({
    required String action,
    required String target,
    required String detail,
    int amount = 0,
  }) async {
    await _logsCol.add({
      'action': action,
      'actor': widget.actorName,
      'target': target,
      'detail': detail,
      'amount': amount,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> _addItemToTable({
    required String zoneId,
    required int index,
    required Map item,
  }) async {
    final ref = _tablesCol.doc('${zoneId}_$index');
    final target = _targetName(zoneId, index);
    await FirebaseFirestore.instance.runTransaction((tx) async {
      final snap = await tx.get(ref);
      final items = List.from(_parseItems(_asMap(snap.data())?['items']));
      items.add({
        'lineId': '${DateTime.now().microsecondsSinceEpoch}_${item['id']}',
        'id': item['id'],
        'name': item['name'],
        'group': item['group'] ?? 'Khác',
        'price': item['price'],
        'qty': 1,
        'note': '',
        'addedBy': widget.actorName,
        'updatedBy': widget.actorName,
      });
      tx.set(
        ref,
        {
          'zoneId': zoneId,
          'index': index,
          'items': items,
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
      _writeLog(
        tx,
        action: 'ADD_ITEM',
        target: target,
        detail: 'Thêm 1x ${item['name']}',
        amount: (item['price'] as int?) ?? 0,
      );
    });
  }

  Future<void> _mutateLine({
    required String zoneId,
    required int index,
    required String lineId,
    int? newQty,
    String? newNote,
  }) async {
    final ref = _tablesCol.doc('${zoneId}_$index');
    final target = _targetName(zoneId, index);
    await FirebaseFirestore.instance.runTransaction((tx) async {
      final snap = await tx.get(ref);
      final items = List.from(_parseItems(_asMap(snap.data())?['items']));
      final i = items.indexWhere((e) => e['lineId'] == lineId);
      if (i < 0) return;
      final cur = Map<String, dynamic>.from(items[i] as Map);
      final oldQty = (cur['qty'] as int?) ?? 1;
      final oldNote = (cur['note'] as String?) ?? '';
      final name = (cur['name'] as String?) ?? '';

      if (newQty != null && newQty <= 0) {
        items.removeAt(i);
        _writeLog(
          tx,
          action: 'CANCEL_ITEM',
          target: target,
          detail: 'Hủy/trả ${oldQty}x $name',
          amount: ((cur['price'] as int?) ?? 0) * oldQty,
        );
      } else {
        if (newQty != null && newQty != oldQty) {
          cur['qty'] = newQty;
          cur['updatedBy'] = widget.actorName;
          _writeLog(
            tx,
            action: 'EDIT_QTY',
            target: target,
            detail: 'Sửa SL $name: $oldQty -> $newQty',
          );
        }
        if (newNote != null && newNote.trim() != oldNote) {
          cur['note'] = newNote.trim();
          cur['updatedBy'] = widget.actorName;
          _writeLog(
            tx,
            action: 'EDIT_NOTE',
            target: target,
            detail: 'Ghi chú $name: ${newNote.trim()}',
          );
        }
        items[i] = cur;
      }
      tx.set(
        ref,
        {'items': items, 'updatedAt': FieldValue.serverTimestamp()},
        SetOptions(merge: true),
      );
    });
  }

  Future<void> _checkoutTable(String zoneId, int index) async {
    final ref = _tablesCol.doc('${zoneId}_$index');
    final target = _targetName(zoneId, index);
    await FirebaseFirestore.instance.runTransaction((tx) async {
      final snap = await tx.get(ref);
      final items = _parseItems(_asMap(snap.data())?['items']);
      if (items.isEmpty) return;
      final gross = items.fold<int>(
        0,
        (s, e) => s + (((e['price'] as int?) ?? 0) * ((e['qty'] as int?) ?? 1)),
      );
      final now = DateTime.now();
      tx.set(_ordersCol.doc(), {
        'channel': 'Tại bàn',
        'tableName': target,
        'items': items,
        'gross': gross,
        'discount': 0,
        'surcharge': 0,
        'total': gross,
        'paymentMethod': _paymentMethod,
        'shift': _shiftName(now.hour),
        'paidBy': widget.actorName,
        'status': 'paid',
        'createdAt': FieldValue.serverTimestamp(),
      });
      tx.set(
        ref,
        {'items': [], 'updatedAt': FieldValue.serverTimestamp()},
        SetOptions(merge: true),
      );
      _writeLog(
        tx,
        action: 'CHECKOUT',
        target: target,
        detail: 'Thanh toán ${_vnd(gross)} ($_paymentMethod)',
        amount: gross,
      );
    });
  }

  Future<void> _checkoutCounter() async {
    if (_counterCart.isEmpty) return;
    final gross = _counterCart.fold<int>(
      0,
      (s, e) => s + (((e['price'] as int?) ?? 0) * ((e['qty'] as int?) ?? 1)),
    );
    final net = (gross - _discount + _surcharge).clamp(0, 1 << 30);
    final now = DateTime.now();
    await FirebaseFirestore.instance.runTransaction((tx) async {
      tx.set(_ordersCol.doc(), {
        'channel': 'Tại quầy',
        'tableName': 'Quầy / Mang đi',
        'items': List.from(_counterCart),
        'gross': gross,
        'discount': _discount,
        'surcharge': _surcharge,
        'total': net,
        'paymentMethod': _paymentMethod,
        'shift': _shiftName(now.hour),
        'paidBy': widget.actorName,
        'status': 'paid',
        'createdAt': FieldValue.serverTimestamp(),
      });
      _writeLog(
        tx,
        action: 'COUNTER_PAY',
        target: 'Tại quầy',
        detail: 'Thu ${_vnd(net)} ($_paymentMethod)',
        amount: net,
      );
    });
    setState(() {
      _counterCart.clear();
      _discount = 0;
      _surcharge = 0;
    });
  }

  Future<void> _saveMenuToCloud(List menu) async {
    await _shopRef.set({'menu': menu}, SetOptions(merge: true));
    await _logSimple(
      action: 'EDIT_MENU',
      target: 'Thực đơn',
      detail: 'Cập nhật ${menu.length} món trên Firestore',
    );
  }

  void _openMenuManagerSheet(List currentMenu) {
    final items = List.from(currentMenu.map((e) => Map<String, dynamic>.from(e as Map)));
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(ctx).viewInsets.bottom + 20),
          child: SizedBox(
            height: 480,
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Quản lý thực đơn & giá', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                    TextButton.icon(
                      icon: const Icon(Icons.add),
                      label: const Text('Thêm món'),
                      onPressed: () async {
                        final created = await _openEditDishDialog(null);
                        if (created != null) {
                          setSheet(() => items.add(created));
                        }
                      },
                    ),
                  ],
                ),
                const Divider(),
                Expanded(
                  child: ListView.builder(
                    itemCount: items.length,
                    itemBuilder: (_, i) {
                      final m = items[i] as Map;
                      return ListTile(
                        dense: true,
                        title: Text('${m['name']}', style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text('${m['group'] ?? 'Khác'} • ${_vnd((m['price'] as int?) ?? 0)}'),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.edit, size: 20),
                              onPressed: () async {
                                final updated = await _openEditDishDialog(Map<String, dynamic>.from(m));
                                if (updated != null) {
                                  setSheet(() => items[i] = updated);
                                }
                              },
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline, color: Colors.red, size: 20),
                              onPressed: () => setSheet(() => items.removeAt(i)),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF008A1E),
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () async {
                      await _saveMenuToCloud(items);
                      if (ctx.mounted) Navigator.pop(ctx);
                      if (!mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Đã đồng bộ thực đơn cho cả 6 máy.')),
                      );
                    },
                    child: const Text('LƯU & ĐỒNG BỘ 6 MÁY', style: TextStyle(fontWeight: FontWeight.w900)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future?> _openEditDishDialog(Map<String, dynamic>? existing) {
    final nameCtrl = TextEditingController(text: existing?['name']?.toString() ?? '');
    final groupCtrl = TextEditingController(text: existing?['group']?.toString() ?? 'Cà phê');
    final priceCtrl = TextEditingController(text: existing?['price']?.toString() ?? '15000');
    return showDialog>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(existing == null ? 'Thêm món mới' : 'Sửa món'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Tên món')),
            TextField(controller: groupCtrl, decoration: const InputDecoration(labelText: 'Nhóm (Cà phê, Trà...)')),
            TextField(
              controller: priceCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Giá bán (VNĐ)'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Hủy')),
          ElevatedButton(
            onPressed: () {
              final name = nameCtrl.text.trim();
              if (name.isEmpty) return;
              final price = int.tryParse(priceCtrl.text.trim()) ?? 0;
              Navigator.pop(ctx, {
                'id': existing?['id'] ?? 'm_${DateTime.now().millisecondsSinceEpoch}',
                'name': name,
                'group': groupCtrl.text.trim().isEmpty ? 'Khác' : groupCtrl.text.trim(),
                'price': price,
              });
            },
            child: const Text('Xong'),
          ),
        ],
      ),
    );
  }

  void _openTableSheet(String zoneId, int index, List menu) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StreamBuilder<DocumentSnapshot>(
        stream: _tablesCol.doc('${zoneId}_$index').snapshots(),
        builder: (ctx, snap) {
          final items = _parseItems(_asMap(snap.data?.data())?['items']);
          final total = items.fold<int>(
            0,
            (s, e) => s + (((e['price'] as int?) ?? 0) * ((e['qty'] as int?) ?? 1)),
          );
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _targetName(zoneId, index),
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                    ),
                    TextButton.icon(
                      icon: const Icon(Icons.print, size: 18),
                      label: const Text('In phiếu'),
                      onPressed: items.isEmpty
                          ? null
                          : () async {
                              await _logSimple(
                                action: 'REPRINT',
                                target: _targetName(zoneId, index),
                                detail: 'In lại phiếu bếp/tạm tính (${_vnd(total)})',
                                amount: total,
                              );
                              if (!ctx.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Đã ghi log in phiếu (chưa ghép máy in vật lý).')),
                              );
                            },
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: menu
                      .map(
                        (m) => ActionChip(
                          label: Text('+ ${m['name']}'),
                          onPressed: () => _addItemToTable(
                            zoneId: zoneId,
                            index: index,
                            item: m as Map,
                          ),
                        ),
                      )
                      .toList(),
                ),
                const Divider(),
                if (items.isEmpty)
                  const Padding(padding: EdgeInsets.all(12), child: Text('Bàn trống.'))
                else
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 240),
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: items.length,
                      itemBuilder: (_, i) {
                        final e = items[i] as Map;
                        final qty = (e['qty'] as int?) ?? 1;
                        final price = (e['price'] as int?) ?? 0;
                        return ListTile(
                          dense: true,
                          title: Text('${e['name']} • ${_vnd(price * qty)}'),
                          subtitle: Text('Bởi ${e['updatedBy'] ?? widget.actorName}'),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.remove),
                                onPressed: () => _mutateLine(
                                  zoneId: zoneId,
                                  index: index,
                                  lineId: e['lineId'] as String,
                                  newQty: qty - 1,
                                ),
                              ),
                              Text('$qty', style: const TextStyle(fontWeight: FontWeight.bold)),
                              IconButton(
                                icon: const Icon(Icons.add),
                                onPressed: () => _mutateLine(
                                  zoneId: zoneId,
                                  index: index,
                                  lineId: e['lineId'] as String,
                                  newQty: qty + 1,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Tổng: ${_vnd(total)}',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF008A1E),
                      ),
                    ),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF008A1E),
                        foregroundColor: Colors.white,
                      ),
                      onPressed: items.isEmpty
                          ? null
                          : () async {
                              await _checkoutTable(zoneId, index);
                              if (ctx.mounted) Navigator.pop(ctx);
                            },
                      child: const Text('THANH TOÁN'),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final titles = ['VIP NPT • ${widget.modeLabel}', 'Báo cáo & Chi tiết ngày', 'Kiểm soát & Lịch sử', 'Thiết lập'];
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFFFF9800),
        foregroundColor: Colors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(titles[_navTab], style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
            Text('${widget.shopCode} • ${widget.actorName}', style: const TextStyle(fontSize: 12)),
          ],
        ),
        actions: [
          if (_navTab == 0 && _homeSection != 0)
            IconButton(
              icon: const Icon(Icons.home),
              onPressed: () => setState(() => _homeSection = 0),
            ),
        ],
      ),
      body: StreamBuilder<DocumentSnapshot>(
        stream: _shopRef.snapshots(),
        builder: (context, shopSnap) {
          final shopData = _asMap(shopSnap.data?.data());
          final zones = _asMap(shopData?['zones']) ?? {};
          final counts = {
            'via_he': (zones['via_he'] as int?) ?? 6,
            'trong_nha': (zones['trong_nha'] as int?) ?? 6,
            'vong': (zones['vong'] as int?) ?? 6,
          };
          final rawMenu = shopData?['menu'];
          final menu = (rawMenu is List && rawMenu.isNotEmpty) ? rawMenu : _defaultMenu;

          Widget body;
          if (_navTab == 0) {
            body = _homeSection == 0
                ? _buildHomeHub()
                : (_homeSection == 1 ? _buildTablesBoard(counts, menu) : _buildCounterPos(menu));
          } else if (_navTab == 1) {
            body = _buildReports();
          } else if (_navTab == 2) {
            body = _buildAuditLogs();
          } else {
            body = _buildSettings(counts, menu);
          }

          return Column(
            children: [
              Expanded(child: body),
              if (_bannerLoaded && _bannerAd != null)
                SizedBox(
                  width: _bannerAd!.size.width.toDouble(),
                  height: _bannerAd!.size.height.toDouble(),
                  child: AdWidget(ad: _bannerAd!),
                ),
            ],
          );
        },
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _navTab,
        type: BottomNavigationBarType.fixed,
        selectedItemColor: const Color(0xFFFF9800),
        onTap: (i) => setState(() {
          _navTab = i;
          if (i == 0) _homeSection = 0;
        }),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home), label: 'Trang chủ'),
          BottomNavigationBarItem(icon: Icon(Icons.bar_chart), label: 'Báo cáo'),
          BottomNavigationBarItem(icon: Icon(Icons.receipt_long), label: 'Kiểm soát'),
          BottomNavigationBarItem(icon: Icon(Icons.settings), label: 'Thiết lập'),
        ],
      ),
    );
  }

  Widget _buildHomeHub() {
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          Expanded(
            child: GridView.count(
              crossAxisCount: 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 1.05,
              children: [
                _hubTile(Icons.room_service, 'Tại bàn', const Color(0xFFE53935), () {
                  setState(() => _homeSection = 1);
                }),
                _hubTile(Icons.storefront, 'Tại quầy', const Color(0xFF008A1E), () {
                  setState(() => _homeSection = 2);
                }),
                _hubTile(Icons.bar_chart, 'Báo cáo', const Color(0xFFFF9800), () {
                  setState(() => _navTab = 1);
                }),
                _hubTile(Icons.sync, 'Đồng bộ', const Color(0xFFD81B60), () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Firestore đang đồng bộ real-time 6 máy.')),
                  );
                }),
                _hubTile(Icons.dashboard_customize, 'Kiểm soát', const Color(0xFF757575), () {
                  setState(() => _navTab = 2);
                }),
              ],
            ),
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('VIP NPT • 081 9914199', style: TextStyle(fontWeight: FontWeight.w700)),
                Text('Sẵn sàng ca làm', style: TextStyle(color: Color(0xFF008A1E), fontWeight: FontWeight.w800)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _hubTile(IconData icon, String label, Color color, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircleAvatar(radius: 34, backgroundColor: color, child: Icon(icon, color: Colors.white, size: 34)),
            const SizedBox(height: 12),
            Text(label, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          ],
        ),
      ),
    );
  }

  Widget _buildTablesBoard(Map<String, int> counts, List menu) {
    return StreamBuilder<QuerySnapshot>(
      stream: _tablesCol.snapshots(),
      builder: (context, tableSnap) {
        final map = {
          for (final d in tableSnap.data?.docs ?? const []) d.id: _asMap(d.data()),
        };
        final n = counts[_zoneId] ?? 6;
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(10),
              child: SegmentedButton<String>(
                segments: [
                  ButtonSegment(value: 'via_he', label: Text('Vỉa hè (${counts['via_he']})')),
                  ButtonSegment(value: 'trong_nha', label: Text('Trong nhà (${counts['trong_nha']})')),
                  ButtonSegment(value: 'vong', label: Text('Võng (${counts['vong']})')),
                ],
                selected: {_zoneId},
                onSelectionChanged: (s) => setState(() => _zoneId = s.first),
              ),
            ),
            Expanded(
              child: GridView.builder(
                padding: const EdgeInsets.all(10),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  childAspectRatio: 1.05,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                ),
                itemCount: n,
                itemBuilder: (_, i) {
                  final idx = i + 1;
                  final items = _parseItems(map['${_zoneId}_$idx']?['items']);
                  final hasOrder = items.isNotEmpty;
                  final total = items.fold<int>(
                    0,
                    (s, e) => s + (((e['price'] as int?) ?? 0) * ((e['qty'] as int?) ?? 1)),
                  );
                  return InkWell(
                    onTap: () => _openTableSheet(_zoneId, idx, menu),
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: hasOrder ? const Color(0xFFFFF8D6) : Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: hasOrder ? const Color(0xFF008A1E) : Colors.grey.shade300,
                          width: hasOrder ? 2 : 1,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('${_unitLabel(_zoneId)} $idx', style: const TextStyle(fontWeight: FontWeight.w900)),
                              if (hasOrder)
                                Text(_vnd(total), style: const TextStyle(color: Color(0xFF008A1E), fontWeight: FontWeight.w900)),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Expanded(
                            child: hasOrder
                                ? Text(items.map((e) => '${e['qty']}x ${e['name']}').join('\n'), maxLines: 4, overflow: TextOverflow.ellipsis)
                                : const Center(child: Text('Trống', style: TextStyle(color: Colors.grey))),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildCounterPos(List menu) {
    final gross = _counterCart.fold<int>(
      0,
      (s, e) => s + (((e['price'] as int?) ?? 0) * ((e['qty'] as int?) ?? 1)),
    );
    final net = (gross - _discount + _surcharge).clamp(0, 1 << 30);
    return Column(
      children: [
        Expanded(
          child: GridView.builder(
            padding: const EdgeInsets.all(10),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              childAspectRatio: 1.5,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
            ),
            itemCount: menu.length,
            itemBuilder: (_, i) {
              final m = menu[i] as Map;
              return ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: Colors.black87,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () {
                  setState(() {
                    _counterCart.add({
                      'id': m['id'],
                      'name': m['name'],
                      'group': m['group'] ?? 'Khác',
                      'price': m['price'],
                      'qty': 1,
                    });
                  });
                },
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text('${m['name']}', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    Text(_vnd((m['price'] as int?) ?? 0), style: const TextStyle(color: Color(0xFF008A1E))),
                  ],
                ),
              );
            },
          ),
        ),
        Container(
          color: Colors.white,
          padding: const EdgeInsets.all(14),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Giỏ: ${_counterCart.length} món • $_paymentMethod'),
                  DropdownButton<String>(
                    value: _paymentMethod,
                    items: const [
                      DropdownMenuItem(value: 'Tiền mặt', child: Text('Tiền mặt')),
                      DropdownMenuItem(value: 'Chuyển khoản', child: Text('Chuyển khoản')),
                    ],
                    onChanged: (v) => setState(() => _paymentMethod = v ?? 'Tiền mặt'),
                  ),
                ],
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Thu thuần: ${_vnd(net)}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Color(0xFF008A1E))),
                  Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.print),
                        onPressed: _counterCart.isEmpty
                            ? null
                            : () async {
                                await _logSimple(
                                  action: 'REPRINT',
                                  target: 'Tại quầy',
                                  detail: 'In lại phiếu quầy (${_vnd(net)})',
                                  amount: net,
                                );
                                if (!mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Đã ghi log in phiếu.')),
                                );
                              },
                      ),
                      TextButton(
                        onPressed: () => setState(() => _counterCart.clear()),
                        child: const Text('Xóa'),
                      ),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF008A1E), foregroundColor: Colors.white),
                        onPressed: _counterCart.isEmpty ? null : _checkoutCounter,
                        child: const Text('THU TIỀN'),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildReports() {
    return StreamBuilder<QuerySnapshot>(
      stream: _ordersCol.orderBy('createdAt', descending: true).limit(300).snapshots(),
      builder: (context, snap) {
        final docs = snap.data?.docs ?? const [];
        final dayOrders = >[];
        for (final d in docs) {
          final m = _asMap(d.data());
          if (m == null) continue;
          final ts = m['createdAt'];
          DateTime? dt;
          if (ts is Timestamp) dt = ts.toDate();
          if (dt == null ||
              (dt.year == _selectedDay.year && dt.month == _selectedDay.month && dt.day == _selectedDay.day)) {
            dayOrders.add(m);
          }
        }

        int gross = 0, discount = 0, surcharge = 0, net = 0;
        final byShift = <String, int>{'Ca sáng': 0, 'Ca chiều': 0, 'Ca tối': 0};
        final byActor = <String, int>{};
        final byItemRev = <String, int>{};
        final byItemQty = <String, int>{};

        for (final o in dayOrders) {
          final g = (o['gross'] as int?) ?? ((o['total'] as int?) ?? 0);
          final disc = (o['discount'] as int?) ?? 0;
          final sur = (o['surcharge'] as int?) ?? 0;
          final t = (o['total'] as int?) ?? g;
          gross += g;
          discount += disc;
          surcharge += sur;
          net += t;

          final sh = (o['shift'] as String?) ?? 'Ca tối';
          byShift[sh] = (byShift[sh] ?? 0) + t;

          final actor = (o['paidBy'] as String?) ?? 'Máy 1';
          byActor[actor] = (byActor[actor] ?? 0) + t;

          for (final it in _parseItems(o['items'])) {
            final name = (it['name'] as String?) ?? 'Món';
            final qty = (it['qty'] as int?) ?? 1;
            final price = (it['price'] as int?) ?? 0;
            byItemRev[name] = (byItemRev[name] ?? 0) + (price * qty);
            byItemQty[name] = (byItemQty[name] ?? 0) + qty;
          }
        }

        final topItems = byItemRev.entries.toList()
          ..sort((a, b) => b.value.compareTo(a.value));

        return ListView(
          padding: const EdgeInsets.all(12),
          children: [
            Card(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    icon: const Icon(Icons.chevron_left),
                    onPressed: () => setState(() => _selectedDay = _selectedDay.subtract(const Duration(days: 1))),
                  ),
                  Text(_dateLabel(_selectedDay), style: const TextStyle(fontWeight: FontWeight.w800)),
                  IconButton(
                    icon: const Icon(Icons.chevron_right),
                    onPressed: () => setState(() => _selectedDay = _selectedDay.add(const Duration(days: 1))),
                  ),
                ],
              ),
            ),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Chỉ số kinh doanh', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(child: _kpiBox('Thu thuần', _vnd(net), const Color(0xFFFFF3E0))),
                        const SizedBox(width: 8),
                        Expanded(child: _kpiBox('Số đơn hàng', '${dayOrders.length}', const Color(0xFFF3F4F6))),
                      ],
                    ),
                    const Divider(height: 20),
                    _kv('Doanh số', _vnd(gross)),
                    _kv('Giảm giá', _vnd(discount), color: Colors.red),
                    _kv('Phụ thu', _vnd(surcharge)),
                    const SizedBox(height: 6),
                    const Text('Thu thuần = Doanh số - Giảm giá + Phụ thu', style: TextStyle(fontSize: 11, color: Colors.grey)),
                  ],
                ),
              ),
            ),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Ca làm việc', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                    for (final e in byShift.entries) _kv(e.key, _vnd(e.value)),
                  ],
                ),
              ),
            ),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Nhân viên / Thiết bị', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                    if (byActor.isEmpty) const Text('Chưa có đơn.'),
                    for (final e in byActor.entries) _kv(e.key, _vnd(e.value)),
                  ],
                ),
              ),
            ),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Xếp hạng mặt hàng bán chạy', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                    const SizedBox(height: 8),
                    if (topItems.isEmpty) const Text('Chưa có dữ liệu bán hàng.'),
                    for (final e in topItems.take(10))
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(e.key, style: const TextStyle(fontWeight: FontWeight.w700)),
                        trailing: Text('${_vnd(e.value)}  •  SL ${byItemQty[e.key] ?? 0}'),
                      ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _kpiBox(String label, String val, Color bg) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 12, color: Colors.black54)),
          const SizedBox(height: 4),
          Text(val, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
        ],
      ),
    );
  }

  Widget _kv(String k, String v, {Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(k),
          Text(v, style: TextStyle(fontWeight: FontWeight.w800, color: color)),
        ],
      ),
    );
  }

  Widget _buildAuditLogs() {
    return StreamBuilder<QuerySnapshot>(
      stream: _logsCol.orderBy('createdAt', descending: true).limit(150).snapshots(),
      builder: (context, snap) {
        final docs = snap.data?.docs ?? const [];
        int cancelCount = 0;
        int reprintCount = 0;
        for (final d in docs) {
          final a = _asMap(d.data())?['action'];
          if (a == 'CANCEL_ITEM') cancelCount++;
          if (a == 'REPRINT') reprintCount++;
        }
        return Column(
          children: [
            Card(
              margin: const EdgeInsets.all(10),
              child: ListTile(
                title: const Text('Kiểm soát đơn (6 máy)', style: TextStyle(fontWeight: FontWeight.w900)),
                subtitle: Text('Hủy/trả món: $cancelCount  •  In lại phiếu: $reprintCount'),
              ),
            ),
            Expanded(
              child: docs.isEmpty
                  ? const Center(child: Text('Chưa có thao tác.'))
                  : ListView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      itemCount: docs.length,
                      itemBuilder: (_, i) {
                        final d = _asMap(docs[i].data()) ?? {};
                        return Card(
                          child: ListTile(
                            dense: true,
                            title: Text('${d['actor']} • ${d['target']}', style: const TextStyle(fontWeight: FontWeight.bold)),
                            subtitle: Text('${d['detail']}'),
                          ),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildSettings(Map<String, int> counts, List menu) {
    int viaHe = counts['via_he'] ?? 6;
    int trongNha = counts['trong_nha'] ?? 6;
    int vong = counts['vong'] ?? 6;
    return StatefulBuilder(
      builder: (context, setLocal) => ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Card(
            child: ListTile(
              leading: const CircleAvatar(backgroundColor: Color(0xFFFF9800), child: Text('V', style: TextStyle(color: Colors.white))),
              title: Text(widget.actorName, style: const TextStyle(fontWeight: FontWeight.w900)),
              subtitle: Text('Mã quán: ${widget.shopCode} • ${widget.modeLabel}'),
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: ListTile(
              leading: const Icon(Icons.restaurant_menu, color: Color(0xFFFF9800)),
              title: const Text('Quản lý thực đơn & giá', style: TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text('${menu.length} món • đồng bộ Firestore 6 máy'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _openMenuManagerSheet(menu),
            ),
          ),
          const SizedBox(height: 8),
          _zoneStepper('Vỉa hè', viaHe, (v) => setLocal(() => viaHe = v)),
          _zoneStepper('Trong nhà', trongNha, (v) => setLocal(() => trongNha = v)),
          _zoneStepper('Võng', vong, (v) => setLocal(() => vong = v)),
          const SizedBox(height: 10),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF3E1800), foregroundColor: Colors.white),
            onPressed: () async {
              await _shopRef.set({
                'zones': {'via_he': viaHe, 'trong_nha': trongNha, 'vong': vong},
                'menu': menu,
              }, SetOptions(merge: true));
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Đã lưu sơ đồ khu vực.')));
            },
            child: const Text('LƯU CẤU HÌNH KHU VỰC'),
          ),
        ],
      ),
    );
  }

  Widget _zoneStepper(String label, int value, ValueChanged<int> onChanged) {
    return Card(
      child: ListTile(
        title: Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(icon: const Icon(Icons.remove), onPressed: value > 1 ? () => onChanged(value - 1) : null),
            Text('$value', style: const TextStyle(fontWeight: FontWeight.w900)),
            IconButton(icon: const Icon(Icons.add), onPressed: value < 50 ? () => onChanged(value + 1) : null),
          ],
        ),
      ),
    );
  }
}