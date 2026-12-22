import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  await MobileAds.instance.initialize();
  runApp(const VipNptEcosystemApp());
}

class AdIds {
  // Test IDs chính thức của Google (đổi sang ID thật khi lên bản chính thức)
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
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFFFFD600)),
        useMaterial3: true,
      ),
      home: const SplashEntryScreen(),
    );
  }
}

// ======================= 1. MÀN HÌNH KHỞI ĐỘNG VIP NPT =======================
class SplashEntryScreen extends StatefulWidget {
  const SplashEntryScreen({super.key});

  @override
  State<SplashEntryScreen> createState() => _SplashEntryScreenState();
}

class _SplashEntryScreenState extends State<SplashEntryScreen> {
  double _sliderValue = 1.0; // 0: ĂN, 1: UỐNG, 2: ĂN UỐNG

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

// ======================= 2. ĐĂNG NHẬP MÃ QUÁN & TÊN MÁY =======================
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
    setState(() {});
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
        backgroundColor: const Color(0xFFFFE500),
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
                labelText: 'Tên máy / người thao tác (vd: Quầy, Máy 2)',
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
                  'VÀO SƠ ĐỒ ĐỒNG BỘ',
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

// ======================= 3. POS ĐỒNG BỘ + LỊCH SỬ + ADMOB =======================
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
  int _tab = 0; // 0: Sơ đồ, 1: Lịch sử thao tác, 2: Số bàn/võng
  String _zoneId = 'via_he';
  BannerAd? _bannerAd;
  bool _bannerLoaded = false;

  final List> _menu = [
    {'id': 'm1', 'name': 'Cà phê máy Đen', 'price': 15000},
    {'id': 'm2', 'name': 'Cà phê máy Sữa', 'price': 18000},
    {'id': 'm3', 'name': 'Cà phê phin', 'price': 12000},
    {'id': 'm4', 'name': 'Cà phê muối', 'price': 22000},
    {'id': 'm5', 'name': 'Trà trái cây', 'price': 22000},
    {'id': 'm6', 'name': 'Sinh tố bơ', 'price': 25000},
  ];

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

  DocumentReference> get _shopRef =>
      FirebaseFirestore.instance.collection('shops').doc(widget.shopCode);
  CollectionReference> get _tablesCol =>
      _shopRef.collection('tables');
  CollectionReference> get _logsCol =>
      _shopRef.collection('audit_logs');
  CollectionReference> get _ordersCol =>
      _shopRef.collection('orders');

  String _zoneLabel(String id) =>
      id == 'trong_nha' ? 'Trong nhà' : (id == 'vong' ? 'Võng' : 'Vỉa hè');
  String _unitLabel(String id) => id == 'vong' ? 'Võng' : 'Bàn';
  String _targetName(String zoneId, int idx) =>
      '${_zoneLabel(zoneId)} • ${_unitLabel(zoneId)} $idx';

  String _vnd(int n) {
    final s = n.toString();
    final b = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) b.write('.');
      b.write(s[i]);
    }
    return '${b.toString()}đ';
  }

  void _writeLog(
    Transaction tx, {
    required String action,
    required String target,
    required String detail,
  }) {
    tx.set(_logsCol.doc(), {
      'action': action,
      'actor': widget.actorName,
      'target': target,
      'detail': detail,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> _addItem({
    required String zoneId,
    required int index,
    required Map<String, dynamic> menuItem,
    String note = '',
  }) async {
    final ref = _tablesCol.doc('${zoneId}_$index');
    final target = _targetName(zoneId, index);
    await FirebaseFirestore.instance.runTransaction((tx) async {
      final snap = await tx.get(ref);
      final items = List>.from(
        ((snap.data()?['items'] as List?) ?? [])
            .map((e) => Map<String, dynamic>.from(e)),
      );
      items.add({
        'lineId': '${DateTime.now().microsecondsSinceEpoch}_${menuItem['id']}',
        'id': menuItem['id'],
        'name': menuItem['name'],
        'price': menuItem['price'],
        'qty': 1,
        'note': note.trim(),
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
        detail: 'Thêm 1x ${menuItem['name']}',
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
      final items = List>.from(
        ((snap.data()?['items'] as List?) ?? [])
            .map((e) => Map<String, dynamic>.from(e)),
      );
      final i = items.indexWhere((e) => e['lineId'] == lineId);
      if (i < 0) return;
      final cur = items[i];
      final oldQty = (cur['qty'] as int?) ?? 1;
      final oldNote = (cur['note'] as String?) ?? '';
      final name = cur['name'] as String? ?? '';

      if (newQty != null && newQty <= 0) {
        items.removeAt(i);
        _writeLog(
          tx,
          action: 'REMOVE_ITEM',
          target: target,
          detail: 'Xóa ${oldQty}x $name',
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
            detail:
                'Sửa ghi chú $name: "$oldNote" -> "${newNote.trim()}"',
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

  Future<void> _editNoteDialog(
      String zoneId, int index, Map<String, dynamic> line) async {
    final ctrl = TextEditingController(text: (line['note'] as String?) ?? '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Ghi chú: ${line['name']}'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(
            hintText: 'VD: ít đá, thêm sữa, không đường',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Hủy'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Lưu'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await _mutateLine(
        zoneId: zoneId,
        index: index,
        lineId: line['lineId'],
        newNote: ctrl.text,
      );
    }
  }

  Future<void> _checkout(String zoneId, int index) async {
    final ref = _tablesCol.doc('${zoneId}_$index');
    final target = _targetName(zoneId, index);
    await FirebaseFirestore.instance.runTransaction((tx) async {
      final snap = await tx.get(ref);
      final items = List>.from(
        ((snap.data()?['items'] as List?) ?? [])
            .map((e) => Map<String, dynamic>.from(e)),
      );
      if (items.isEmpty) return;
      final total = items.fold<int>(
        0,
        (s, e) => s + ((e['price'] as int? ?? 0) * (e['qty'] as int? ?? 1)),
      );
      tx.set(_ordersCol.doc(), {
        'tableName': target,
        'items': items,
        'total': total,
        'paidBy': widget.actorName,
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
        detail: 'Thanh toán ${_vnd(total)}',
      );
    });
  }

  void _openTableSheet(String zoneId, int index) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StreamBuilder<DocumentSnapshot>>(
        stream: _tablesCol.doc('${zoneId}_$index').snapshots(),
        builder: (ctx, snap) {
          final items = List>.from(
            ((snap.data?.data()?['items'] as List?) ?? [])
                .map((e) => Map<String, dynamic>.from(e)),
          );
          final total = items.fold<int>(
            0,
            (s, e) => s + ((e['price'] as int? ?? 0) * (e['qty'] as int? ?? 1)),
          );
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _targetName(zoneId, index),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: _menu
                      .map(
                        (m) => ActionChip(
                          label: Text('+ ${m['name']}'),
                          onPressed: () => _addItem(
                            zoneId: zoneId,
                            index: index,
                            menuItem: m,
                          ),
                        ),
                      )
                      .toList(),
                ),
                const Divider(),
                if (items.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(12),
                    child: Text('Chưa có món.'),
                  )
                else
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 260),
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: items.length,
                      itemBuilder: (_, i) {
                        final e = items[i];
                        final qty = (e['qty'] as int?) ?? 1;
                        final note = (e['note'] as String?) ?? '';
                        return ListTile(
                          dense: true,
                          title: Text(
                            '${e['name']} • ${_vnd((e['price'] as int) * qty)}',
                          ),
                          subtitle: Text(
                            '${note.isEmpty ? 'Không ghi chú' : 'Ghi chú: $note'} • Thêm: ${e['addedBy']} • Sửa: ${e['updatedBy']}',
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.edit_note),
                                onPressed: () =>
                                    _editNoteDialog(zoneId, index, e),
                              ),
                              IconButton(
                                icon: const Icon(Icons.remove),
                                onPressed: () => _mutateLine(
                                  zoneId: zoneId,
                                  index: index,
                                  lineId: e['lineId'],
                                  newQty: qty - 1,
                                ),
                              ),
                              Text(
                                '$qty',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.add),
                                onPressed: () => _mutateLine(
                                  zoneId: zoneId,
                                  index: index,
                                  lineId: e['lineId'],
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
                              await _checkout(zoneId, index);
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
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFFFFE500),
        title: Text(
          'VIP NPT (${widget.modeLabel}) • ${widget.actorName}',
          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: _tab == 0
                ? _buildBoard()
                : (_tab == 1 ? _buildLogs() : _buildZones()),
          ),
          if (_bannerLoaded && _bannerAd != null)
            SizedBox(
              width: _bannerAd!.size.width.toDouble(),
              height: _bannerAd!.size.height.toDouble(),
              child: AdWidget(ad: _bannerAd!),
            ),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _tab,
        onTap: (i) => setState(() => _tab = i),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.grid_view), label: 'Sơ đồ'),
          BottomNavigationBarItem(
            icon: Icon(Icons.history),
            label: 'Lịch sử thao tác',
          ),
          BottomNavigationBarItem(icon: Icon(Icons.tune), label: 'Số bàn/võng'),
        ],
      ),
    );
  }

  Widget _buildBoard() {
    return StreamBuilder<DocumentSnapshot>>(
      stream: _shopRef.snapshots(),
      builder: (context, shopSnap) {
        final zones = (shopSnap.data?.data()?['zones'] as Map?) ?? {};
        final counts = {
          'via_he': (zones['via_he'] as int?) ?? 5,
          'trong_nha': (zones['trong_nha'] as int?) ?? 5,
          'vong': (zones['vong'] as int?) ?? 5,
        };
        return StreamBuilder<QuerySnapshot>>(
          stream: _tablesCol.snapshots(),
          builder: (context, tableSnap) {
            final map = {
              for (final d in tableSnap.data?.docs ?? []) d.id: d.data(),
            };
            final n = counts[_zoneId] ?? 5;
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(10),
                  child: SegmentedButton<String>(
                    segments: [
                      ButtonSegment(
                        value: 'via_he',
                        label: Text('Vỉa hè (${counts['via_he']})'),
                      ),
                      ButtonSegment(
                        value: 'trong_nha',
                        label: Text('Trong nhà (${counts['trong_nha']})'),
                      ),
                      ButtonSegment(
                        value: 'vong',
                        label: Text('Võng (${counts['vong']})'),
                      ),
                    ],
                    selected: {_zoneId},
                    onSelectionChanged: (s) => setState(() => _zoneId = s.first),
                  ),
                ),
                Expanded(
                  child: GridView.builder(
                    padding: const EdgeInsets.all(10),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          childAspectRatio: 1.05,
                          crossAxisSpacing: 10,
                          mainAxisSpacing: 10,
                        ),
                    itemCount: n,
                    itemBuilder: (_, i) {
                      final idx = i + 1;
                      final items = List>.from(
                        ((map['${_zoneId}_$idx']?['items']) as List?) ?? [],
                      );
                      final hasOrder = items.isNotEmpty;
                      final total = items.fold<int>(
                        0,
                        (s, e) =>
                            s +
                            ((e['price'] as int? ?? 0) *
                                (e['qty'] as int? ?? 1)),
                      );
                      return InkWell(
                        onTap: () => _openTableSheet(_zoneId, idx),
                        child: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: hasOrder
                                ? const Color(0xFFFFF8D6)
                                : Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: hasOrder
                                  ? const Color(0xFF008A1E)
                                  : Colors.grey.shade300,
                              width: hasOrder ? 2 : 1,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    '${_unitLabel(_zoneId)} $idx',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                  if (hasOrder)
                                    Text(
                                      _vnd(total),
                                      style: const TextStyle(
                                        color: Color(0xFF008A1E),
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Expanded(
                                child: hasOrder
                                    ? Text(
                                        items
                                            .map((e) => '${e['qty']}x ${e['name']}')
                                            .join('\n'),
                                        maxLines: 4,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontSize: 12),
                                      )
                                    : const Center(
                                        child: Text(
                                          'Trống',
                                          style: TextStyle(color: Colors.grey),
                                        ),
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
            );
          },
        );
      },
    );
  }

  Widget _buildLogs() {
    return StreamBuilder<QuerySnapshot>>(
      stream:
          _logsCol.orderBy('createdAt', descending: true).limit(150).snapshots(),
      builder: (context, snap) {
        final docs = snap.data?.docs ?? [];
        if (docs.isEmpty) {
          return const Center(child: Text('Chưa có lịch sử thao tác.'));
        }
        return ListView.builder(
          padding: const EdgeInsets.all(10),
          itemCount: docs.length,
          itemBuilder: (_, i) {
            final d = docs[i].data();
            return Card(
              child: ListTile(
                dense: true,
                title: Text(
                  '${d['actor']} • ${d['target']}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Text('${d['detail']}'),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildZones() {
    return StreamBuilder<DocumentSnapshot>>(
      stream: _shopRef.snapshots(),
      builder: (context, snap) {
        final zones = (snap.data?.data()?['zones'] as Map?) ?? {};
        int viaHe = (zones['via_he'] as int?) ?? 5;
        int trongNha = (zones['trong_nha'] as int?) ?? 5;
        int vong = (zones['vong'] as int?) ?? 5;
        return StatefulBuilder(
          builder: (context, setLocal) => Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                ListTile(
                  title: const Text('Vỉa hè (bàn)'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        onPressed:
                            viaHe > 1 ? () => setLocal(() => viaHe--) : null,
                        icon: const Icon(Icons.remove),
                      ),
                      Text('$viaHe'),
                      IconButton(
                        onPressed: () => setLocal(() => viaHe++),
                        icon: const Icon(Icons.add),
                      ),
                    ],
                  ),
                ),
                ListTile(
                  title: const Text('Trong nhà (bàn)'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        onPressed: trongNha > 1
                            ? () => setLocal(() => trongNha--)
                            : null,
                        icon: const Icon(Icons.remove),
                      ),
                      Text('$trongNha'),
                      IconButton(
                        onPressed: () => setLocal(() => trongNha++),
                        icon: const Icon(Icons.add),
                      ),
                    ],
                  ),
                ),
                ListTile(
                  title: const Text('Võng'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        onPressed:
                            vong > 1 ? () => setLocal(() => vong--) : null,
                        icon: const Icon(Icons.remove),
                      ),
                      Text('$vong'),
                      IconButton(
                        onPressed: () => setLocal(() => vong++),
                        icon: const Icon(Icons.add),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: () async {
                      await FirebaseFirestore.instance.runTransaction((tx) async {
                        tx.set(
                          _shopRef,
                          {
                            'zones': {
                              'via_he': viaHe,
                              'trong_nha': trongNha,
                              'vong': vong,
                            },
                          },
                          SetOptions(merge: true),
                        );
                        _writeLog(
                          tx,
                          action: 'UPDATE_ZONES',
                          target: 'Khu vực',
                          detail:
                              'Vỉa hè $viaHe, Trong nhà $trongNha, Võng $vong',
                        );
                      });
                    },
                    child: const Text('LƯU SỐ LƯỢNG'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
