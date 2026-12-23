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
      title: 'Bán Hàng',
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
  int _navTab = 0;
  int _homeSection = 0;
  String _zoneId = 'via_he';
  DateTime _selectedDay = DateTime.now();
  BannerAd? _bannerAd;
  bool _bannerLoaded = false;

  final _defaultMenu = [
    {'id': 'm1', 'name': 'Bạc Xỉu', 'group': 'COFFEE', 'price': 20000},
    {'id': 'm2', 'name': 'Cacao', 'group': 'COFFEE', 'price': 17000},
    {'id': 'm3', 'name': 'Cacao Sữa', 'group': 'COFFEE', 'price': 20000},
    {'id': 'm4', 'name': 'Cafe PHIN', 'group': 'COFFEE', 'price': 14000},
    {'id': 'm5', 'name': 'CF Vip pha máy', 'group': 'COFFEE', 'price': 15000},
    {'id': 'm6', 'name': 'Cf MUỐI', 'group': 'COFFEE', 'price': 22000},
    {'id': 'm7', 'name': 'Trà Lipton', 'group': 'TRÀ', 'price': 14000},
    {'id': 'm8', 'name': 'Trà Đường', 'group': 'TRÀ', 'price': 12000},
    {'id': 'm9', 'name': 'Sinh Tố Mãng Cầu', 'group': 'SINH TỐ', 'price': 28000},
    {'id': 'm10', 'name': 'Sữa chua lắc Dâu', 'group': 'NƯỚC HOA QUẢ', 'price': 33000},
    {'id': 'm11', 'name': 'Gói SAIGON', 'group': 'NƯỚC CHAI/ LON', 'price': 19000},
    {'id': 'm12', 'name': 'Soda Chanh', 'group': 'SODA', 'price': 18000},
    {'id': 'm13', 'name': 'Đá xay Matcha', 'group': 'ĐÁ XAY', 'price': 30000},
  ];

  final List _counterCart = [];
  String _paymentMethod = 'Tiền mặt';
  int _orderCounter = 20;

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
      '${_zoneLabel(zoneId)} - ${_unitLabel(zoneId)} $idx';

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

  String _nextBillCode() {
    _orderCounter += 1;
    return 'BH${_orderCounter.toString().padLeft(5, '0')}';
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

  void _logSimple({
    required String action,
    required String target,
    required String detail,
    int amount = 0,
  }) {
    _logsCol.add({
      'action': action,
      'actor': widget.actorName,
      'target': target,
      'detail': detail,
      'amount': amount,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  void _addItemToTable({
    required String zoneId,
    required int index,
    required Map item,
  }) async {
    final ref = _tablesCol.doc('${zoneId}_$index');
    final target = _targetName(zoneId, index);
    await FirebaseFirestore.instance.runTransaction((tx) async {
      final snap = await tx.get(ref);
      final data = _asMap(snap.data()) ?? {};
      final code = (data['billCode'] as String?) ?? _nextBillCode();
      final items = List.from(_parseItems(data['items']));
      final idxExisting = items.indexWhere((e) => e['id'] == item['id']);
      if (idxExisting >= 0) {
        final cur = Map<String, dynamic>.from(items[idxExisting] as Map);
        cur['qty'] = ((cur['qty'] as int?) ?? 1) + 1;
        cur['updatedBy'] = widget.actorName;
        items[idxExisting] = cur;
      } else {
        items.add({
          'lineId': '${DateTime.now().microsecondsSinceEpoch}_${item['id']}',
          'id': item['id'],
          'name': item['name'],
          'group': item['group'] ?? 'COFFEE',
          'price': item['price'],
          'qty': 1,
          'note': '',
          'addedBy': widget.actorName,
          'updatedBy': widget.actorName,
        });
      }
      tx.set(
        ref,
        {
          'zoneId': zoneId,
          'index': index,
          'billCode': code,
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

  void _removeOneFromTable({
    required String zoneId,
    required int index,
    required String dishId,
  }) async {
    final ref = _tablesCol.doc('${zoneId}_$index');
    final target = _targetName(zoneId, index);
    await FirebaseFirestore.instance.runTransaction((tx) async {
      final snap = await tx.get(ref);
      final items = List.from(_parseItems(_asMap(snap.data())?['items']));
      final i = items.indexWhere((e) => e['id'] == dishId);
      if (i < 0) return;
      final cur = Map<String, dynamic>.from(items[i] as Map);
      final qty = (cur['qty'] as int?) ?? 1;
      final name = (cur['name'] as String?) ?? '';
      if (qty <= 1) {
        items.removeAt(i);
        _writeLog(
          tx,
          action: 'CANCEL_ITEM',
          target: target,
          detail: 'Hủy/trả 1x $name',
          amount: (cur['price'] as int?) ?? 0,
        );
      } else {
        cur['qty'] = qty - 1;
        cur['updatedBy'] = widget.actorName;
        items[i] = cur;
        _writeLog(
          tx,
          action: 'RETURN_ITEM',
          target: target,
          detail: 'Trả 1x $name (còn ${qty - 1})',
          amount: (cur['price'] as int?) ?? 0,
        );
      }
      tx.set(
        ref,
        {'items': items, 'updatedAt': FieldValue.serverTimestamp()},
        SetOptions(merge: true),
      );
    });
  }

  void _cancelTableOrder(String zoneId, int index) async {
    final ref = _tablesCol.doc('${zoneId}_$index');
    final target = _targetName(zoneId, index);
    await FirebaseFirestore.instance.runTransaction((tx) async {
      final snap = await tx.get(ref);
      final items = _parseItems(_asMap(snap.data())?['items']);
      final total = items.fold<int>(
        0,
        (s, e) => s + (((e['price'] as int?) ?? 0) * ((e['qty'] as int?) ?? 1)),
      );
      tx.set(
        ref,
        {'items': [], 'updatedAt': FieldValue.serverTimestamp()},
        SetOptions(merge: true),
      );
      _writeLog(
        tx,
        action: 'CANCEL_ORDER',
        target: target,
        detail: 'Hủy đơn hàng (${_vnd(total)})',
        amount: total,
      );
    });
  }

  void _moveTable(String fromZone, int fromIdx, String toZone, int toIdx) async {
    final fromRef = _tablesCol.doc('${fromZone}_$fromIdx');
    final toRef = _tablesCol.doc('${toZone}_$toIdx');
    await FirebaseFirestore.instance.runTransaction((tx) async {
      final fSnap = await tx.get(fromRef);
      final fData = _asMap(fSnap.data()) ?? {};
      final items = _parseItems(fData['items']);
      if (items.isEmpty) return;
      final code = (fData['billCode'] as String?) ?? _nextBillCode();
      tx.set(
        toRef,
        {
          'zoneId': toZone,
          'index': toIdx,
          'billCode': code,
          'items': items,
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
      tx.set(
        fromRef,
        {'items': [], 'updatedAt': FieldValue.serverTimestamp()},
        SetOptions(merge: true),
      );
      _writeLog(
        tx,
        action: 'MOVE_TABLE',
        target: _targetName(fromZone, fromIdx),
        detail: 'Chuyển bàn sang ${_targetName(toZone, toIdx)}',
      );
    });
  }

  void _mergeTable(String fromZone, int fromIdx, String toZone, int toIdx) async {
    final fromRef = _tablesCol.doc('${fromZone}_$fromIdx');
    final toRef = _tablesCol.doc('${toZone}_$toIdx');
    await FirebaseFirestore.instance.runTransaction((tx) async {
      final fSnap = await tx.get(fromRef);
      final tSnap = await tx.get(toRef);
      final fItems = _parseItems(_asMap(fSnap.data())?['items']);
      if (fItems.isEmpty) return;
      final tData = _asMap(tSnap.data()) ?? {};
      final merged = List.from(_parseItems(tData['items']))..addAll(fItems);
      tx.set(
        toRef,
        {'items': merged, 'updatedAt': FieldValue.serverTimestamp()},
        SetOptions(merge: true),
      );
      tx.set(
        fromRef,
        {'items': [], 'updatedAt': FieldValue.serverTimestamp()},
        SetOptions(merge: true),
      );
      _writeLog(
        tx,
        action: 'MERGE_TABLE',
        target: _targetName(fromZone, fromIdx),
        detail: 'Gộp bàn vào ${_targetName(toZone, toIdx)}',
      );
    });
  }

  void _splitOrderHalf(String zoneId, int idx) async {
    final ref = _tablesCol.doc('${zoneId}_$idx');
    await FirebaseFirestore.instance.runTransaction((tx) async {
      final snap = await tx.get(ref);
      final data = _asMap(snap.data()) ?? {};
      final items = List.from(_parseItems(data['items']));
      if (items.length < 2) return;
      final half = items.length ~/ 2;
      final moved = items.sublist(half);
      final kept = items.sublist(0, half);
      tx.set(ref, {'items': kept, 'updatedAt': FieldValue.serverTimestamp()}, SetOptions(merge: true));
      tx.set(
        _ordersCol.doc(),
        {
          'billCode': _nextBillCode(),
          'channel': 'Tách đơn',
          'tableName': _targetName(zoneId, idx),
          'items': moved,
          'gross': moved.fold<int>(0, (s, e) => s + (((e['price'] as int?) ?? 0) * ((e['qty'] as int?) ?? 1))),
          'discount': 0,
          'surcharge': 0,
          'total': moved.fold<int>(0, (s, e) => s + (((e['price'] as int?) ?? 0) * ((e['qty'] as int?) ?? 1))),
          'paymentMethod': 'Ghi nợ',
          'shift': _shiftName(DateTime.now().hour),
          'paidBy': widget.actorName,
          'status': 'split_pending',
          'createdAt': FieldValue.serverTimestamp(),
        },
      );
      _writeLog(
        tx,
        action: 'SPLIT_ORDER',
        target: _targetName(zoneId, idx),
        detail: 'Tách ${moved.length} dòng món sang đơn phụ',
      );
    });
  }

  void _savePaidOrder({
    required String channel,
    required String tableName,
    required String billCode,
    required List items,
    required int gross,
    required int discountAmt,
    required int surchargeAmt,
    required int total,
    required String method,
    required int cashGiven,
    String? clearTableDocId,
    required void Function(Map savedOrder) onSaved,
  }) async {
    final now = DateTime.now();
    final orderMap = {
      'billCode': billCode,
      'channel': channel,
      'tableName': tableName,
      'items': items,
      'gross': gross,
      'discount': discountAmt,
      'surcharge': surchargeAmt,
      'total': total,
      'paymentMethod': method,
      'cashGiven': cashGiven,
      'shift': _shiftName(now.hour),
      'paidBy': widget.actorName,
      'status': method == 'Ghi nợ' ? 'debt' : 'paid',
      'createdAt': FieldValue.serverTimestamp(),
      'createdAtClient': now.toIso8601String(),
    };
    await FirebaseFirestore.instance.runTransaction((tx) async {
      tx.set(_ordersCol.doc(), orderMap);
      if (clearTableDocId != null) {
        tx.set(
          _tablesCol.doc(clearTableDocId),
          {'items': [], 'updatedAt': FieldValue.serverTimestamp()},
          SetOptions(merge: true),
        );
      }
      _writeLog(
        tx,
        action: 'CHECKOUT',
        target: tableName,
        detail: '$billCode - ${_vnd(total)} ($method)',
        amount: total,
      );
    });
    onSaved(orderMap);
  }

  void _openOrderBuilder({
    required String zoneId,
    required int index,
    required List menu,
    required Map shopData,
  }) {
    String selectedGroup = 'TẤT CẢ';
    String search = '';
    String policy = 'Tại cửa hàng';
    final docId = '${zoneId}_$index';

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setLocal) => StreamBuilder<DocumentSnapshot>(
            stream: _tablesCol.doc(docId).snapshots(),
            builder: (ctx, snap) {
              final tData = _asMap(snap.data?.data()) ?? {};
              final billCode = (tData['billCode'] as String?) ?? 'BH00021';
              final items = _parseItems(tData['items']);

              final qtyByDish = {};
              int totalQty = 0;
              int subtotal = 0;
              for (final e in items) {
                final m = e as Map;
                final q = (m['qty'] as int?) ?? 1;
                final p = (m['price'] as int?) ?? 0;
                qtyByDish[m['id']] = ((qtyByDish[m['id']] as int?) ?? 0) + q;
                totalQty += q;
                subtotal += p * q;
              }

              final groups = ['TẤT CẢ'];
              for (final m in menu) {
                final g = ((m as Map)['group'] ?? 'COFFEE').toString();
                if (!groups.contains(g)) groups.add(g);
              }

              final filtered = menu.where((raw) {
                final m = raw as Map;
                final g = (m['group'] ?? 'COFFEE').toString();
                final name = (m['name'] ?? '').toString().toLowerCase();
                final okGroup = selectedGroup == 'TẤT CẢ' || g == selectedGroup;
                final okSearch =
                    search.trim().isEmpty || name.contains(search.trim().toLowerCase());
                return okGroup && okSearch;
              }).toList();
              return Scaffold(
                appBar: AppBar(
                  backgroundColor: const Color(0xFFFF9800),
                  foregroundColor: Colors.white,
                  title: Text('$billCode   ${_targetName(zoneId, index)}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                  actions: [
                    IconButton(
                      icon: const Icon(Icons.print),
                      onPressed: () {
                        _logSimple(action: 'REPRINT', target: _targetName(zoneId, index), detail: 'In kiểm món $billCode');
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Đã ghi log in kiểm món.')));
                      },
                    ),
                    IconButton(
                      icon: const Icon(Icons.more_vert),
                      onPressed: () => _openTableActionsSheet(
                        ctx: ctx,
                        zoneId: zoneId,
                        index: index,
                        billCode: billCode,
                        items: items,
                        subtotal: subtotal,
                        shopData: shopData,
                      ),
                    ),
                  ],
                ),
                body: Column(
                  children: [
                    Container(
                      color: Colors.white,
                      padding: const EdgeInsets.all(8),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextField(
                              decoration: const InputDecoration(
                                isDense: true,
                                prefixIcon: Icon(Icons.search),
                                hintText: 'Tìm kiếm món...',
                                border: OutlineInputBorder(),
                              ),
                              onChanged: (v) => setLocal(() => search = v),
                            ),
                          ),
                          const SizedBox(width: 8),
                          DropdownButton<String>(
                            value: policy,
                            items: const [
                              DropdownMenuItem(value: 'Tại cửa hàng', child: Text('Tại cửa hàng')),
                              DropdownMenuItem(value: 'Mang đi', child: Text('Mang đi')),
                            ],
                            onChanged: (v) => setLocal(() => policy = v ?? 'Tại cửa hàng'),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Row(
                        children: [
                          SizedBox(
                            width: 102,
                            child: Container(
                              color: const Color(0xFFF0F1F4),
                              child: ListView.builder(
                                itemCount: groups.length,
                                itemBuilder: (_, i) {
                                  final g = groups[i];
                                  final active = g == selectedGroup;
                                  return Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                                    child: InkWell(
                                      onTap: () => setLocal(() => selectedGroup = g),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
                                        decoration: BoxDecoration(
                                          color: active ? const Color(0xFFFF9800) : Colors.white,
                                          borderRadius: BorderRadius.circular(8),
                                          border: Border.all(color: active ? const Color(0xFFFF9800) : Colors.grey.shade300),
                                        ),
                                        child: Text(
                                          g,
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w900,
                                            color: active ? Colors.white : Colors.black87,
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                          Expanded(
                            child: GridView.builder(
                              padding: const EdgeInsets.all(8),
                              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 2,
                                childAspectRatio: 0.82,
                                crossAxisSpacing: 8,
                                mainAxisSpacing: 8,
                              ),
                              itemCount: filtered.length,
                              itemBuilder: (_, i) {
                                final m = filtered[i] as Map;
                                final dishId = m['id'];
                                final qty = (qtyByDish[dishId] as int?) ?? 0;
                                final price = (m['price'] as int?) ?? 0;
                                return InkWell(
                                  onTap: () => _addItemToTable(zoneId: zoneId, index: index, item: m),
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(color: qty > 0 ? const Color(0xFFFF9800) : Colors.grey.shade200, width: qty > 0 ? 2 : 1),
                                    ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.stretch,
                                      children: [
                                        Expanded(
                                          child: Stack(
                                            children: [
                                              Container(
                                                decoration: const BoxDecoration(
                                                  color: Color(0xFFFFF3E0),
                                                  borderRadius: BorderRadius.vertical(top: Radius.circular(10)),
                                                ),
                                                child: const Center(
                                                  child: Icon(Icons.local_cafe, size: 42, color: Color(0xFF3E1800)),
                                                ),
                                              ),
                                              if (qty > 0)
                                                Positioned(
                                                  top: 6,
                                                  left: 6,
                                                  child: Container(
                                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                                    decoration: BoxDecoration(
                                                      color: const Color(0xFF5E35B1),
                                                      borderRadius: BorderRadius.circular(6),
                                                    ),
                                                    child: Text('${qty}x', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 12)),
                                                  ),
                                                ),
                                              if (qty > 0)
                                                Positioned(
                                                  top: 6,
                                                  right: 6,
                                                  child: GestureDetector(
                                                    onTap: () => _removeOneFromTable(zoneId: zoneId, index: index, dishId: '$dishId'),
                                                    child: Container(
                                                      padding: const EdgeInsets.all(4),
                                                      decoration: BoxDecoration(
                                                        color: const Color(0xFF5E35B1),
                                                        borderRadius: BorderRadius.circular(6),
                                                      ),
                                                      child: const Icon(Icons.remove, color: Colors.white, size: 16),
                                                    ),
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                        Padding(
                                          padding: const EdgeInsets.all(8),
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text('${m['name']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800)),
                                              const SizedBox(height: 2),
                                              Text(_vnd(price), style: const TextStyle(color: Color(0xFFFF9800), fontWeight: FontWeight.w900)),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      color: Colors.white,
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              TextButton.icon(
                                icon: const Icon(Icons.print),
                                label: const Text('In tạm tính'),
                                onPressed: items.isEmpty
                                    ? null
                                    : () {
                                        _logSimple(action: 'REPRINT', target: _targetName(zoneId, index), detail: 'In tạm tính $billCode (${_vnd(subtotal)})', amount: subtotal);
                                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Đã ghi log in tạm tính.')));
                                      },
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text('Tổng cộng ($totalQty)', style: const TextStyle(fontSize: 12, color: Colors.black54)),
                                  Text(_vnd(subtotal), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: Color(0xFF0056D2))),
                                ],
                              ),
                            ],
                          ),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: () => _openTableActionsSheet(
                                    ctx: ctx,
                                    zoneId: zoneId,
                                    index: index,
                                    billCode: billCode,
                                    items: items,
                                    subtotal: subtotal,
                                    shopData: shopData,
                                  ),
                                  child: const Text('Xem đơn'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: ElevatedButton(
                                  style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFF9800), foregroundColor: Colors.white),
                                  onPressed: items.isEmpty
                                      ? null
                                      : () => _openCheckoutScreen(
                                            channel: policy,
                                            tableName: _targetName(zoneId, index),
                                            billCode: billCode,
                                            items: items,
                                            subtotal: subtotal,
                                            shopData: shopData,
                                            clearTableDocId: docId,
                                          ),
                                  child: const Text('Thanh toán'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  void _openTableActionsSheet({
    required BuildContext ctx,
    required String zoneId,
    required int index,
    required String billCode,
    required List items,
    required int subtotal,
    required Map shopData,
  }) {
    final target = _targetName(zoneId, index);
    showModalBottomSheet(
      context: ctx,
      builder: (sCtx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(12),
          children: [
            Text('$billCode • $target (${_vnd(subtotal)})', style: const TextStyle(fontWeight: FontWeight.w900)),
            const Divider(),
            ListTile(
              title: const Center(child: Text('Hủy đơn hàng', style: TextStyle(color: Colors.red, fontWeight: FontWeight.w800))),
              onTap: () {
                Navigator.pop(sCtx);
                _cancelTableOrder(zoneId, index);
              },
            ),
            ListTile(
              title: const Center(child: Text('Chuyển bàn')),
              onTap: () {
                Navigator.pop(sCtx);
                _pickTargetTableDialog(ctx, 'Chuyển bàn sang', (toZ, toI) => _moveTable(zoneId, index, toZ, toI));
              },
            ),
            ListTile(
              title: const Center(child: Text('Gộp bàn')),
              onTap: () {
                Navigator.pop(sCtx);
                _pickTargetTableDialog(ctx, 'Gộp vào bàn', (toZ, toI) => _mergeTable(zoneId, index, toZ, toI));
              },
            ),
            ListTile(
              title: const Center(child: Text('Tách đơn')),
              onTap: () {
                Navigator.pop(sCtx);
                _splitOrderHalf(zoneId, index);
              },
            ),
            ListTile(
              title: const Center(child: Text('In tạm tính')),
              onTap: () {
                Navigator.pop(sCtx);
                _logSimple(action: 'REPRINT', target: target, detail: 'In tạm tính $billCode', amount: subtotal);
              },
            ),
            ListTile(
              title: const Center(child: Text('In kiểm món')),
              onTap: () {
                Navigator.pop(sCtx);
                _logSimple(action: 'REPRINT', target: target, detail: 'In kiểm món $billCode');
              },
            ),
            ListTile(
              title: const Center(child: Text('Trả món')),
              onTap: () {
                Navigator.pop(sCtx);
                if (items.isNotEmpty) {
                  final first = items.first as Map;
                  _removeOneFromTable(zoneId: zoneId, index: index, dishId: '${first['id']}');
                }
              },
            ),
            ListTile(
              title: const Center(child: Text('In bếp')),
              onTap: () {
                Navigator.pop(sCtx);
                _logSimple(action: 'KITCHEN_PRINT', target: target, detail: 'In bếp $billCode');
              },
            ),
            TextButton(
              onPressed: () => Navigator.pop(sCtx),
              child: const Text('Đóng', style: TextStyle(color: Colors.red, fontWeight: FontWeight.w800)),
            ),
          ],
        ),
      ),
    );
  }

  void _pickTargetTableDialog(BuildContext ctx, String title, void Function(String z, int i) onPick) {
    String z = 'via_he';
    int idx = 1;
    showDialog(
      context: ctx,
      builder: (dCtx) => StatefulBuilder(
        builder: (dCtx, setD) => AlertDialog(
          title: Text(title),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButton<String>(
                value: z,
                items: const [
                  DropdownMenuItem(value: 'via_he', child: Text('Vỉa hè')),
                  DropdownMenuItem(value: 'trong_nha', child: Text('Trong nhà')),
                  DropdownMenuItem(value: 'vong', child: Text('Võng')),
                ],
                onChanged: (v) => setD(() => z = v ?? 'via_he'),
              ),
              DropdownButton<int>(
                value: idx,
                items: [for (int k = 1; k <= 20; k++) DropdownMenuItem(value: k, child: Text('Số $k'))],
                onChanged: (v) => setD(() => idx = v ?? 1),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dCtx), child: const Text('Hủy')),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(dCtx);
                onPick(z, idx);
              },
              child: const Text('Xác nhận'),
            ),
          ],
        ),
      ),
    );
  }

  void _openCheckoutScreen({
    required String channel,
    required String tableName,
    required String billCode,
    required List items,
    required int subtotal,
    required Map shopData,
    String? clearTableDocId,
  }) {
    final discCtrl = TextEditingController(text: '0');
    bool isPercent = false;
    String method = _paymentMethod;
    int cashGiven = subtotal;

    final payCfg = _asMap(shopData['paymentConfig']) ?? {};
    final bankName = (payCfg['bankName'] ?? 'Ngân hàng TMCP Kỹ thương Việt Nam').toString();
    final accountNo = (payCfg['accountNo'] ?? '1792793379').toString();
    final accountName = (payCfg['accountName'] ?? 'QUANG TRONG MANH').toString();

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setLocal) {
            final rawDisc = int.tryParse(discCtrl.text.trim()) ?? 0;
            final discAmt = isPercent ? (subtotal * rawDisc ~/ 100) : rawDisc;
            final total = (subtotal - discAmt).clamp(0, 1 << 30);
            final quickAmounts = [total, ((total ~/ 5000) + 1) * 5000, ((total ~/ 10000) + 1) * 10000, 100000];

            return Scaffold(
              appBar: AppBar(
                backgroundColor: const Color(0xFFFF9800),
                foregroundColor: Colors.white,
                title: Text('$billCode   $tableName', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
              ),
              body: ListView(
                padding: const EdgeInsets.all(14),
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        children: [
                          _kv('Tạm tính', _vnd(subtotal)),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              const Text('Giảm giá'),
                              const SizedBox(width: 12),
                              Expanded(
                                child: TextField(
                                  controller: discCtrl,
                                  keyboardType: TextInputType.number,
                                  onChanged: (_) => setLocal(() {}),
                                  decoration: const InputDecoration(isDense: true, border: OutlineInputBorder()),
                                ),
                              ),
                              const SizedBox(width: 6),
                              ChoiceChip(label: const Text('%'), selected: isPercent, onSelected: (_) => setLocal(() => isPercent = true)),
                              const SizedBox(width: 4),
                              ChoiceChip(label: const Text('đ'), selected: !isPercent, onSelected: (_) => setLocal(() => isPercent = false)),
                            ],
                          ),
                          const Divider(height: 20),
                          _kv('Tổng cộng', _vnd(total), color: const Color(0xFF008A1E)),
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
                          const Text('Phương thức thanh toán', style: TextStyle(fontWeight: FontWeight.w900)),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              for (final m in ['Tiền mặt', 'Chuyển khoản', 'Ghi nợ'])
                                Expanded(
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 3),
                                    child: OutlinedButton(
                                      style: OutlinedButton.styleFrom(
                                        backgroundColor: method == m ? const Color(0xFFFFF3E0) : Colors.white,
                                        side: BorderSide(color: method == m ? const Color(0xFFFF9800) : Colors.grey.shade300),
                                      ),
                                      onPressed: () => setLocal(() {
                                        method = m;
                                        cashGiven = total;
                                      }),
                                      child: Text(m, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            children: [
                              for (final amt in quickAmounts)
                                ChoiceChip(
                                  label: Text(_vnd(amt)),
                                  selected: cashGiven == amt,
                                  onSelected: (_) => setLocal(() => cashGiven = amt),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
SizedBox(
                    height: 54,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFF9800), foregroundColor: Colors.white),
                      onPressed: () {
                        _paymentMethod = method;
                        _savePaidOrder(
                          channel: channel,
                          tableName: tableName,
                          billCode: billCode,
                          items: items,
                          gross: subtotal,
                          discountAmt: discAmt,
                          surchargeAmt: 0,
                          total: total,
                          method: method,
                          cashGiven: cashGiven,
                          clearTableDocId: clearTableDocId,
                          onSaved: (saved) {
                            if (!ctx.mounted) return;
                            if (method == 'Chuyển khoản') {
                              _openVietQrScreen(
                                order: saved,
                                shopData: shopData,
                                bankName: bankName,
                                accountNo: accountNo,
                                accountName: accountName,
                              );
                            } else {
                              _openReceiptScreen(order: saved, shopData: shopData);
                            }
                          },
                        );
                      },
                      child: Text('Thanh toán - ${_vnd(total)}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  void _openVietQrScreen({    required Map order,
    required Map shopData,
    required String bankName,
    required String accountNo,
    required String accountName,
  }) {
    final billCode = order['billCode'];
    final total = (order['total'] as int?) ?? 0;
    final qrPayload = 'VIETQR|$bankName|$accountNo|$accountName|$total|Thanh toan don hang $billCode';
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (ctx) => Scaffold(
          appBar: AppBar(backgroundColor: const Color(0xFFFF9800), foregroundColor: Colors.white, title: const Text('Thanh toán VietQR')),
          body: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                const Text('Quét mã QR dưới đây để thanh toán', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
                const SizedBox(height: 16),
                Container(
                  width: 220,
                  height: 220,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: Colors.white, border: Border.all(color: Colors.black87, width: 2)),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.qr_code_2, size: 140),
                      Text(billCode.toString(), style: const TextStyle(fontWeight: FontWeight.w900)),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Text('Số tiền: ${_vnd(total)}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                Text('Nội dung: Thanh toán đơn hàng $billCode'),
                Text('Tên chủ TK: $accountName', style: const TextStyle(fontWeight: FontWeight.w800)),
                Text('STK: $accountNo', style: const TextStyle(fontWeight: FontWeight.w900)),
                Text(bankName, textAlign: TextAlign.center),
                const Spacer(),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF5E35B1), foregroundColor: Colors.white),
                    onPressed: () {
                      _logSimple(action: 'VIETQR_CONFIRM', target: '${order['tableName']}', detail: qrPayload, amount: total);
                      _openReceiptScreen(order: order, shopData: shopData);
                    },
                    child: const Text('Thanh toán', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _openReceiptScreen({required Map order, required Map shopData}) {
    final shopName = (shopData['shopName'] ?? 'Vip coffee').toString();
    final shopAddr = (shopData['shopAddress'] ?? 'ấp Thắng Lợi, Vĩnh Tuy, An Giang').toString();
    final shopPhone = (shopData['shopPhone'] ?? '+84819914199').toString();
    final items = _parseItems(order['items']);
    final total = (order['total'] as int?) ?? 0;
    final cashGiven = (order['cashGiven'] as int?) ?? total;

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (ctx) => Scaffold(
          appBar: AppBar(backgroundColor: const Color(0xFFFF9800), foregroundColor: Colors.white, title: const Text('Hóa đơn')),
          body: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              children: [
                Expanded(
                  child: Container(
                    width: double.infinity,
                    color: Colors.white,
                    padding: const EdgeInsets.all(16),
                    child: ListView(
                      children: [
                        Text(shopName, textAlign: TextAlign.center, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
                        Text(shopAddr, textAlign: TextAlign.center),
                        Text(shopPhone, textAlign: TextAlign.center),
                        const SizedBox(height: 10),
                        const Text('Phiếu Thanh Toán', textAlign: TextAlign.center, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
                        Text('Số phiếu ${order['billCode']}', textAlign: TextAlign.center),
                        const SizedBox(height: 10),
                        _kv('T.Ngân: ${order['paidBy']}', '${order['tableName']}'),
                        const Divider(),
                        for (final e in items)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(child: Text('${(e as Map)['name']}')),
                                Text('${e['qty']}'),
                                const SizedBox(width: 18),
                                Text(_vnd(((e['price'] as int?) ?? 0) * ((e['qty'] as int?) ?? 1))),
                              ],
                            ),
                          ),
                        const Divider(),
                        _kv('Tổng thanh toán', _vnd(total)),
                        _kv('+ ${order['paymentMethod']}', _vnd(total)),
                        _kv('Tiền khách đưa', _vnd(cashGiven)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.print, color: Color(0xFFFF9800), size: 30),
                      onPressed: () {
                        _logSimple(action: 'REPRINT', target: '${order['tableName']}', detail: 'In lại phiếu ${order['billCode']}', amount: total);
                        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Đã ghi log in phiếu.')));
                      },
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: SizedBox(
                        height: 52,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFF9800), foregroundColor: Colors.white),
                          onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
                          child: const Text('Tạo đơn mới', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _openEditDishDialog(Map? existing, void Function(Map<String, dynamic> dish) onSaved) {
    final nameCtrl = TextEditingController(text: existing?['name']?.toString() ?? '');
    final groupCtrl = TextEditingController(text: existing?['group']?.toString() ?? 'COFFEE');
    final priceCtrl = TextEditingController(text: existing?['price']?.toString() ?? '15000');
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(existing == null ? 'Thêm món mới' : 'Sửa món'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Tên món')),
            TextField(controller: groupCtrl, decoration: const InputDecoration(labelText: 'Nhóm (COFFEE, TRÀ, SODA...)')),
            TextField(controller: priceCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Giá bán (VNĐ)')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Hủy')),
          ElevatedButton(
            onPressed: () {
              final name = nameCtrl.text.trim();
              if (name.isEmpty) return;
              Navigator.pop(ctx);
              onSaved({
                'id': existing?['id'] ?? 'm_${DateTime.now().millisecondsSinceEpoch}',
                'name': name,
                'group': groupCtrl.text.trim().isEmpty ? 'COFFEE' : groupCtrl.text.trim().toUpperCase(),
                'price': int.tryParse(priceCtrl.text.trim()) ?? 0,
              });
            },
            child: const Text('Xong'),
          ),
        ],
      ),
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
                      onPressed: () => _openEditDishDialog(null, (c) => setSheet(() => items.add(c))),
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
                        subtitle: Text('${m['group'] ?? 'COFFEE'} • ${_vnd((m['price'] as int?) ?? 0)}'),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.edit, size: 20),
                              onPressed: () => _openEditDishDialog(m, (u) => setSheet(() => items[i] = u)),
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
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF008A1E), foregroundColor: Colors.white),
                    onPressed: () {
                      _shopRef.set({'menu': items}, SetOptions(merge: true));
                      _logSimple(action: 'EDIT_MENU', target: 'Thực đơn', detail: 'Đồng bộ ${items.length} món');
                      Navigator.pop(ctx);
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

  void _openVietQrConfigDialog(Map shopData) {
    final cfg = _asMap(shopData['paymentConfig']) ?? {};
    final bankCtrl = TextEditingController(text: (cfg['bankName'] ?? 'Ngân hàng TMCP Kỹ thương Việt Nam').toString());
    final stkCtrl = TextEditingController(text: (cfg['accountNo'] ?? '1792793379').toString());
    final nameCtrl = TextEditingController(text: (cfg['accountName'] ?? 'QUANG TRONG MANH').toString());
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cấu hình VietQR'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: bankCtrl, decoration: const InputDecoration(labelText: 'Tên ngân hàng')),
            TextField(controller: stkCtrl, decoration: const InputDecoration(labelText: 'Số tài khoản')),
            TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Chủ tài khoản')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Hủy')),
          ElevatedButton(
            onPressed: () {
              _shopRef.set({
                'paymentConfig': {
                  'bankName': bankCtrl.text.trim(),
                  'accountNo': stkCtrl.text.trim(),
                  'accountName': nameCtrl.text.trim().toUpperCase(),
                },
              }, SetOptions(merge: true));
              Navigator.pop(ctx);
            },
            child: const Text('Lưu'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final titles = ['Bán Hàng • ${widget.modeLabel}', 'Báo cáo & Chi tiết ngày', 'Kiểm soát & Lịch sử', 'Thiết lập'];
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
            IconButton(icon: const Icon(Icons.home), onPressed: () => setState(() => _homeSection = 0)),
        ],
      ),
      body: StreamBuilder<DocumentSnapshot>(
        stream: _shopRef.snapshots(),
        builder: (context, shopSnap) {
          final shopData = _asMap(shopSnap.data?.data()) ?? {};
          final zones = _asMap(shopData['zones']) ?? {};
          final counts = {
            'via_he': (zones['via_he'] as int?) ?? 6,
            'trong_nha': (zones['trong_nha'] as int?) ?? 6,
            'vong': (zones['vong'] as int?) ?? 6,
          };
          final rawMenu = shopData['menu'];
          final menu = (rawMenu is List && rawMenu.isNotEmpty) ? rawMenu : _defaultMenu;

          Widget body;
          if (_navTab == 0) {
            body = _homeSection == 0
                ? _buildHomeHub()
                : (_homeSection == 1 ? _buildTablesBoard(counts, menu, shopData) : _buildCounterQuick(menu, shopData));
          } else if (_navTab == 1) {
            body = _buildReports();
          } else if (_navTab == 2) {
            body = _buildAuditLogs();
          } else {
            body = _buildSettings(counts, menu, shopData);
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
      child: GridView.count(
        crossAxisCount: 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 1.05,
        children: [
          _hubTile(Icons.room_service, 'Tại bàn', const Color(0xFFE53935), () => setState(() => _homeSection = 1)),
          _hubTile(Icons.storefront, 'Tại quầy', const Color(0xFF008A1E), () => setState(() => _homeSection = 2)),
          _hubTile(Icons.bar_chart, 'Báo cáo', const Color(0xFFFF9800), () => setState(() => _navTab = 1)),
          _hubTile(Icons.sync, 'Đồng bộ', const Color(0xFFD81B60), () {
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Firestore đang đồng bộ 6 máy.')));
          }),
          _hubTile(Icons.dashboard_customize, 'Kiểm soát', const Color(0xFF757575), () => setState(() => _navTab = 2)),
        ],
      ),
    );
  }

  Widget _hubTile(IconData icon, String label, Color color, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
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

  Widget _buildTablesBoard(Map<String, int> counts, List menu, Map shopData) {
    return StreamBuilder<QuerySnapshot>(
      stream: _tablesCol.snapshots(),
      builder: (context, tableSnap) {
        final map = {for (final d in tableSnap.data?.docs ?? const []) d.id: _asMap(d.data())};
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
                  final total = items.fold<int>(0, (s, e) => s + (((e['price'] as int?) ?? 0) * ((e['qty'] as int?) ?? 1)));
                  return InkWell(
                    onTap: () => _openOrderBuilder(zoneId: _zoneId, index: idx, menu: menu, shopData: shopData),
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: hasOrder ? const Color(0xFFFFF8D6) : Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: hasOrder ? const Color(0xFF008A1E) : Colors.grey.shade300, width: hasOrder ? 2 : 1),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('${_unitLabel(_zoneId)} $idx', style: const TextStyle(fontWeight: FontWeight.w900)),
                              if (hasOrder) Text(_vnd(total), style: const TextStyle(color: Color(0xFF008A1E), fontWeight: FontWeight.w900)),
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

  Widget _buildCounterQuick(List menu, Map shopData) {
    final gross = _counterCart.fold<int>(0, (s, e) => s + (((e['price'] as int?) ?? 0) * ((e['qty'] as int?) ?? 1)));
    return Column(
      children: [
        Expanded(
          child: GridView.builder(
            padding: const EdgeInsets.all(10),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, childAspectRatio: 1.45, crossAxisSpacing: 8, mainAxisSpacing: 8),
            itemCount: menu.length,
            itemBuilder: (_, i) {
              final m = menu[i] as Map;
              return ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.white, foregroundColor: Colors.black87),
                onPressed: () => setState(() => _counterCart.add({'id': m['id'], 'name': m['name'], 'price': m['price'], 'qty': 1})),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text('${m['name']}', textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800)),
                    Text(_vnd((m['price'] as int?) ?? 0), style: const TextStyle(color: Color(0xFF008A1E))),
                  ],
                ),
              );
            },
          ),
        ),
        Container(
          color: Colors.white,
          padding: const EdgeInsets.all(12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Quầy: ${_counterCart.length} món • ${_vnd(gross)}', style: const TextStyle(fontWeight: FontWeight.w900)),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFF9800), foregroundColor: Colors.white),
                onPressed: _counterCart.isEmpty
                    ? null
                    : () => _openCheckoutScreen(
                          channel: 'Tại quầy',
                          tableName: 'Quầy / Mang đi',
                          billCode: _nextBillCode(),
                          items: List.from(_counterCart),
                          subtotal: gross,
                          shopData: shopData,
                        ),
                child: const Text('Thanh toán'),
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
        final dayOrders = [];
        for (final d in docs) {
          final m = _asMap(d.data());
          if (m == null) continue;
          final ts = m['createdAt'];
          DateTime? dt;
          if (ts is Timestamp) dt = ts.toDate();
          if (dt == null || (dt.year == _selectedDay.year && dt.month == _selectedDay.month && dt.day == _selectedDay.day)) {
            dayOrders.add(m);
          }
        }
        int gross = 0, discount = 0, net = 0;
        final byItemRev = {};
        final byItemQty = {};
        for (final rawO in dayOrders) {
          final o = rawO as Map;
          gross += (o['gross'] as int?) ?? 0;
          discount += (o['discount'] as int?) ?? 0;
          net += (o['total'] as int?) ?? 0;
          for (final it in _parseItems(o['items'])) {
            final item = it as Map;
            final name = (item['name'] as String?) ?? 'Món';
            final qty = (item['qty'] as int?) ?? 1;
            final price = (item['price'] as int?) ?? 0;
            byItemRev[name] = ((byItemRev[name] as int?) ?? 0) + price * qty;
            byItemQty[name] = ((byItemQty[name] as int?) ?? 0) + qty;
          }
        }
        final top = byItemRev.entries.toList()..sort((a, b) => ((b.value as int?) ?? 0).compareTo((a.value as int?) ?? 0));
        return ListView(
          padding: const EdgeInsets.all(12),
          children: [
            Card(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(icon: const Icon(Icons.chevron_left), onPressed: () => setState(() => _selectedDay = _selectedDay.subtract(const Duration(days: 1)))),
                  Text(_dateLabel(_selectedDay), style: const TextStyle(fontWeight: FontWeight.w800)),
                  IconButton(icon: const Icon(Icons.chevron_right), onPressed: () => setState(() => _selectedDay = _selectedDay.add(const Duration(days: 1)))),
                ],
              ),
            ),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  children: [
                    _kv('Thu thuần', _vnd(net), color: const Color(0xFF008A1E)),
                    _kv('Doanh số', _vnd(gross)),
                    _kv('Giảm giá', _vnd(discount), color: Colors.red),
                    _kv('Số đơn hàng', '${dayOrders.length}'),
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
                    for (final e in top.take(10))
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text('${e.key}'),
                        trailing: Text('${_vnd((e.value as int?) ?? 0)} • SL ${byItemQty[e.key] ?? 0}'),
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

  Widget _kv(String k, String v, {Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [Text(k), Text(v, style: TextStyle(fontWeight: FontWeight.w800, color: color))],
      ),
    );
  }

  Widget _buildAuditLogs() {
    return StreamBuilder<QuerySnapshot>(
      stream: _logsCol.orderBy('createdAt', descending: true).limit(150).snapshots(),
      builder: (context, snap) {
        final docs = snap.data?.docs ?? const [];
        return ListView.builder(
          padding: const EdgeInsets.all(10),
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
        );
      },
    );
  }

  Widget _buildSettings(Map<String, int> counts, List menu, Map shopData) {
    int viaHe = counts['via_he'] ?? 6;
    int trongNha = counts['trong_nha'] ?? 6;
    int vong = counts['vong'] ?? 6;
    return StatefulBuilder(
      builder: (context, setLocal) => ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Card(
            child: ListTile(
              leading: const Icon(Icons.restaurant_menu, color: Color(0xFFFF9800)),
              title: const Text('Quản lý thực đơn & giá', style: TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text('${menu.length} món • đồng bộ Firestore 6 máy'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _openMenuManagerSheet(menu),
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.qr_code, color: Color(0xFF5E35B1)),
              title: const Text('Cấu hình VietQR & thông tin quán', style: TextStyle(fontWeight: FontWeight.bold)),
              subtitle: const Text('Ngân hàng, STK, tên chủ tài khoản'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _openVietQrConfigDialog(shopData),
            ),
          ),
          _zoneStepper('Vỉa hè', viaHe, (v) => setLocal(() => viaHe = v)),
          _zoneStepper('Trong nhà', trongNha, (v) => setLocal(() => trongNha = v)),
          _zoneStepper('Võng', vong, (v) => setLocal(() => vong = v)),
          const SizedBox(height: 10),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF3E1800), foregroundColor: Colors.white),
            onPressed: () {
              _shopRef.set({'zones': {'via_he': viaHe, 'trong_nha': trongNha, 'vong': vong}}, SetOptions(merge: true));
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
