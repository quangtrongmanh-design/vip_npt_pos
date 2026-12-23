import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
  runApp(const BanHangApp());
}

class AdIds {
  static String get bannerUnitId => Platform.isAndroid
      ? 'ca-app-pub-3940256099942544/6300978111'
      : 'ca-app-pub-3940256099942544/2934735716';
}

class BanHangApp extends StatelessWidget {
  const BanHangApp({super.key});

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
          ? const GateScreen()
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

class GateScreen extends StatefulWidget {
  const GateScreen({super.key});

  @override
  State<GateScreen> createState() => _GateScreenState();
}

class _GateScreenState extends State<GateScreen> {
  final _shopCtrl = TextEditingController(text: 'VIP-NPT-01');
  final _actorCtrl = TextEditingController(text: 'ĐỨC DUY');

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() async {
    final p = await SharedPreferences.getInstance();
    _shopCtrl.text = p.getString('shop_code') ?? 'VIP-NPT-01';
    _actorCtrl.text = p.getString('actor_name') ?? 'ĐỨC DUY';
    if (mounted) setState(() {});
  }

  void _enter() async {
    final shop =
        _shopCtrl.text.trim().isEmpty ? 'VIP-NPT-01' : _shopCtrl.text.trim();
    final actor =
        _actorCtrl.text.trim().isEmpty ? 'ĐỨC DUY' : _actorCtrl.text.trim();
    final p = await SharedPreferences.getInstance();
    await p.setString('shop_code', shop);
    await p.setString('actor_name', actor);
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => OneScreenPosHub(shopCode: shop, actorName: actor),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFFFF9800),
        foregroundColor: Colors.white,
        title: const Text('Bán Hàng • Đồng bộ 6 máy'),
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
                labelText: 'Tên thu ngân / máy',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF3E1800),
                  foregroundColor: Colors.white,
                ),
                onPressed: _enter,
                child: const Text('VÀO BÁN HÀNG 1-CHẠM',
                    style: TextStyle(fontWeight: FontWeight.w900)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class OneScreenPosHub extends StatefulWidget {
  final String shopCode;
  final String actorName;
  const OneScreenPosHub({
    super.key,
    required this.shopCode,
    required this.actorName,
  });

  @override
  State<OneScreenPosHub> createState() => _OneScreenPosHubState();
}

class _OneScreenPosHubState extends State<OneScreenPosHub> {
  int _bottomTab = 0; // 0: 1-Chạm, 1: Báo cáo tròn, 2: Thiết lập
  int _sideSection = 0; // 0: Bán hàng 2 cột, 1: Nhập kho, 2: Danh mục SP, 3: Kiểm soát
  DateTime _day = DateTime.now();
  String _search = '';
  String _selectedGroup = 'COFFEE';
  String _paymentMethod = 'Tiền mặt';
  int _billSeq = 21;
  int _poSeq = 3;

  final List _quickCart = [];
  BannerAd? _bannerAd;
  bool _bannerLoaded = false;

  final _defaultGroups = [
    'COFFEE',
    'TRÀ',
    'SINH TỐ',
    'NƯỚC HOA QUẢ',
    'NƯỚC CHAI/ LON',
    'SODA',
    'ĐÁ XAY',
  ];

  final _defaultProducts = [
    {
      'id': 'SP00085',
      'name': '15k Trà Sữa',
      'group': 'TRÀ',
      'unit': 'ly',
      'price': 15000,
      'cost': 10000,
      'importPrice': 8000,
      'note': 'Best-seller, đá riêng',
      'imageUrl': '',
    },
    {
      'id': 'SP00010',
      'name': 'Bạc Xỉu',
      'group': 'COFFEE',
      'unit': 'ly',
      'price': 20000,
      'cost': 14000,
      'importPrice': 11000,
      'note': '',
      'imageUrl': '',
    },
    {
      'id': 'SP00011',
      'name': 'Cacao Sữa',
      'group': 'COFFEE',
      'unit': 'ly',
      'price': 20000,
      'cost': 12000,
      'importPrice': 9000,
      'note': '',
      'imageUrl': '',
    },
    {
      'id': 'SP00012',
      'name': 'Cafe PHIN',
      'group': 'COFFEE',
      'unit': 'ly',
      'price': 14000,
      'cost': 9000,
      'importPrice': 7000,
      'note': '',
      'imageUrl': '',
    },
    {
      'id': 'SP00020',
      'name': 'Sinh Tố Mãng Cầu',
      'group': 'SINH TỐ',
      'unit': 'ly',
      'price': 28000,
      'cost': 16000,
      'importPrice': 14000,
      'note': '',
      'imageUrl': '',
    },
    {
      'id': 'SP00030',
      'name': 'Soda Chanh',
      'group': 'SODA',
      'unit': 'ly',
      'price': 18000,
      'cost': 8000,
      'importPrice': 7000,
      'note': '',
      'imageUrl': '',
    },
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
        onAdLoaded: (a) => setState(() {
          _bannerAd = a as BannerAd;
          _bannerLoaded = true;
        }),
        onAdFailedToLoad: (a, _) => a.dispose(),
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
  CollectionReference get _ordersCol => _shopRef.collection('orders');
  CollectionReference get _purchasesCol => _shopRef.collection('purchases');
  CollectionReference get _logsCol => _shopRef.collection('audit_logs');

  Map<String, dynamic>? _asMap(Object? raw) {
    if (raw is Map<String, dynamic>) return raw;
    if (raw is Map) return Map<String, dynamic>.from(raw);
    return null;
  }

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

  String _fmtDay(DateTime d) {
    final now = DateTime.now();
    final same = d.year == now.year && d.month == now.month && d.day == now.day;
    final dd = d.day.toString().padLeft(2, '0');
    final mm = d.month.toString().padLeft(2, '0');
    return same ? 'Hôm nay, $dd/$mm/${d.year}' : '$dd/$mm/${d.year}';
  }

  bool _sameDay(Object? ts) {
    if (ts is! Timestamp) return true;
    final dt = ts.toDate();
    return dt.year == _day.year && dt.month == _day.month && dt.day == _day.day;
  }

  int _cartQty(String id) {
    for (final raw in _quickCart) {
      final m = raw as Map;
      if (m['id'] == id) return (m['qty'] as int?) ?? 0;
    }
    return 0;
  }

  void _addQuickItem(Map item) {
    final idx = _quickCart.indexWhere((e) => (e as Map)['id'] == item['id']);
    setState(() {
      if (idx >= 0) {
        final cur = Map<String, dynamic>.from(_quickCart[idx] as Map);
        cur['qty'] = ((cur['qty'] as int?) ?? 1) + 1;
        _quickCart[idx] = cur;
      } else {
        _quickCart.add({
          'id': item['id'],
          'name': item['name'],
          'group': item['group'] ?? 'KHÁC',
          'price': item['price'],
          'cost': item['cost'] ?? item['importPrice'] ?? 0,
          'qty': 1,
        });
      }
    });
  }

  void _removeQuickItem(String id) {
    final idx = _quickCart.indexWhere((e) => (e as Map)['id'] == id);
    if (idx < 0) return;
    setState(() {
      final cur = Map<String, dynamic>.from(_quickCart[idx] as Map);
      final q = (cur['qty'] as int?) ?? 1;
      if (q <= 1) {
        _quickCart.removeAt(idx);
      } else {
        cur['qty'] = q - 1;
        _quickCart[idx] = cur;
      }
    });
  }

  void _saveQuickOrder(Map shopData) async {
    if (_quickCart.isEmpty) return;
    _billSeq += 1;
    final code = 'BH${_billSeq.toString().padLeft(5, '0')}';
    int total = 0;
    int totalCost = 0;
    for (final raw in _quickCart) {
      final m = raw as Map;
      final q = (m['qty'] as int?) ?? 1;
      total += ((m['price'] as int?) ?? 0) * q;
      totalCost += ((m['cost'] as int?) ?? 0) * q;
    }
    final payload = {
      'billCode': code,
      'tableName': 'Quầy / Mang đi',
      'items': List.from(_quickCart),
      'total': total,
      'totalCost': totalCost,
      'profit': total - totalCost,
      'paymentMethod': _paymentMethod,
      'status': 'Hoàn thành',
      'paidBy': widget.actorName,
      'createdAt': FieldValue.serverTimestamp(),
    };
    await _ordersCol.add(payload);
    await _logsCol.add({
      'action': 'CHECKOUT',
      'actor': widget.actorName,
      'target': code,
      'detail': 'Thu nhanh ${_vnd(total)} ($_paymentMethod)',
      'createdAt': FieldValue.serverTimestamp(),
    });
    final snapshotCart = List.from(_quickCart);
    setState(() => _quickCart.clear());
    if (!mounted) return;
    if (_paymentMethod == 'Chuyển khoản') {
      _showVietQrDialog(code, total, shopData, snapshotCart);
    } else {
      _openReceiptSheet(
        billCode: code,
        tableName: 'Quầy / Mang đi',
        items: snapshotCart,
        total: total,
        method: _paymentMethod,
        shopData: shopData,
      );
    }
  }

  String _buildReceiptText({
    required String billCode,
    required String tableName,
    required List items,
    required int total,
    required String method,
    required Map shopData,
  }) {
    final name = (shopData['shopName'] ?? 'VIP COFFEE').toString();
    final addr =
        (shopData['shopAddress'] ?? 'Ấp Thắng Lợi, xã Vĩnh Tuy, An Giang')
            .toString();
    final phone = (shopData['shopPhone'] ?? '081 9914199').toString();
    final b = StringBuffer();
    b.writeln('==============================');
    b.writeln('        $name');
    b.writeln('  $addr');
    b.writeln('  ĐT: $phone');
    b.writeln('     PHIẾU THANH TOÁN BÁN LẺ');
    b.writeln('Số phiếu: $billCode | $tableName');
    b.writeln('Thu ngân: ${widget.actorName}');
    b.writeln('------------------------------');
    for (final raw in items) {
      final m = raw as Map;
      final q = (m['qty'] as int?) ?? 1;
      final p = (m['price'] as int?) ?? 0;
      b.writeln('${m['name']} x$q  ->  ${_vnd(p * q)}');
    }
    b.writeln('------------------------------');
    b.writeln('TỔNG THANH TOÁN: ${_vnd(total)}');
    b.writeln('Hình thức: $method');
    b.writeln('==============================');
    return b.toString();
  }

  void _openReceiptSheet({
    required String billCode,
    required String tableName,
    required List items,
    required int total,
    required String method,
    required Map shopData,
  }) {
    final text = _buildReceiptText(
      billCode: billCode,
      tableName: tableName,
      items: items,
      total: total,
      method: method,
      shopData: shopData,
    );
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('HÓA ĐƠN BÁN LẺ (IN K80)',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: Colors.grey.shade300),
                borderRadius: BorderRadius.circular(10),
              ),
              child: SelectableText(
                text,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.copy),
                    label: const Text('Copy hóa đơn'),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: text));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Đã copy hóa đơn bán lẻ.')),
                      );
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFFF9800),
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.print),
                    label: const Text('Ghi log In'),
                    onPressed: () {
                      _logsCol.add({
                        'action': 'REPRINT',
                        'actor': widget.actorName,
                        'target': billCode,
                        'detail': 'In hóa đơn bán lẻ ${_vnd(total)}',
                        'createdAt': FieldValue.serverTimestamp(),
                      });
                      Navigator.pop(ctx);
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showVietQrDialog(
      String code, int total, Map shopData, List items) {
    final cfg = _asMap(shopData['paymentConfig']) ?? {};
    final bank =
        (cfg['bankName'] ?? 'Ngân hàng TMCP Kỹ thương Việt Nam').toString();
    final stk = (cfg['accountNo'] ?? '1792793379').toString();
    final owner = (cfg['accountName'] ?? 'QUANG TRONG MANH').toString();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Thanh toán VietQR'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.qr_code_2, size: 140),
            Text('Số tiền: ${_vnd(total)}',
                style: const TextStyle(fontWeight: FontWeight.w900)),
            Text('Nội dung: Thanh toán đơn hàng $code'),
            Text('Chủ TK: $owner'),
            Text('STK: $stk'),
            Text(bank, textAlign: TextAlign.center),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              _openReceiptSheet(
                billCode: code,
                tableName: 'Quầy / Mang đi',
                items: items,
                total: total,
                method: 'Chuyển khoản',
                shopData: shopData,
              );
            },
            child: const Text('Xem hóa đơn'),
          ),
          ElevatedButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Xong')),
        ],
      ),
    );
  }

  void _openAddGroupDialog(List groups) {
    final ctrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Thêm nhóm hàng hóa'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(hintText: 'VD: TRÀ SỮA, MÌ CAY...'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Hủy')),
          ElevatedButton(
            onPressed: () {
              final g = ctrl.text.trim().toUpperCase();
              if (g.isEmpty) return;
              final next = List.from(groups);
              if (!next.contains(g)) next.add(g);
              _shopRef.set({'groups': next}, SetOptions(merge: true));
              setState(() => _selectedGroup = g);
              Navigator.pop(ctx);
            },
            child: const Text('Lưu nhóm'),
          ),
        ],
      ),
    );
  }

  void _openProductEditor(List currentMenu, List groups, Map? existing) {
    final idCtrl = TextEditingController(
        text: existing?['id']?.toString() ?? 'SP${DateTime.now().second}85');
    final nameCtrl =
        TextEditingController(text: existing?['name']?.toString() ?? '');
    final groupCtrl = TextEditingController(
        text: existing?['group']?.toString() ?? _selectedGroup);
    final unitCtrl =
        TextEditingController(text: existing?['unit']?.toString() ?? 'ly');
    final priceCtrl =
        TextEditingController(text: existing?['price']?.toString() ?? '15000');
    final costCtrl =
        TextEditingController(text: existing?['cost']?.toString() ?? '10000');
    final importCtrl = TextEditingController(
        text: existing?['importPrice']?.toString() ?? '8000');
    final noteCtrl =
        TextEditingController(text: existing?['note']?.toString() ?? '');
    final imgCtrl =
        TextEditingController(text: existing?['imageUrl']?.toString() ?? '');

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
            16, 16, 16, MediaQuery.of(ctx).viewInsets.bottom + 20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(existing == null ? 'Thêm sản phẩm' : 'Chỉnh sửa sản phẩm',
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w900)),
              const SizedBox(height: 10),
              TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Tên sản phẩm *')),
              Row(
                children: [
                  Expanded(
                      child: TextField(
                          controller: idCtrl,
                          decoration: const InputDecoration(labelText: 'Mã SP'))),
                  const SizedBox(width: 8),
                  Expanded(
                      child: TextField(
                          controller: groupCtrl,
                          decoration: const InputDecoration(labelText: 'Nhóm'))),
                  const SizedBox(width: 8),
                  Expanded(
                      child: TextField(
                          controller: unitCtrl,
                          decoration: const InputDecoration(labelText: 'ĐVT'))),
                ],
              ),
              Row(
                children: [
                  Expanded(
                      child: TextField(
                          controller: priceCtrl,
                          keyboardType: TextInputType.number,
                          decoration:
                              const InputDecoration(labelText: 'Giá bán'))),
                  const SizedBox(width: 8),
                  Expanded(
                      child: TextField(
                          controller: costCtrl,
                          keyboardType: TextInputType.number,
                          decoration:
                              const InputDecoration(labelText: 'Giá vốn'))),
                  const SizedBox(width: 8),
                  Expanded(
                      child: TextField(
                          controller: importCtrl,
                          keyboardType: TextInputType.number,
                          decoration:
                              const InputDecoration(labelText: 'Giá nhập'))),
                ],
              ),
              TextField(
                  controller: imgCtrl,
                  decoration: const InputDecoration(
                      labelText: 'Link ảnh sản phẩm (tùy chọn)')),
              TextField(
                  controller: noteCtrl,
                  decoration: const InputDecoration(
                      labelText: 'Ghi chú (vd: Best-seller, đá riêng)')),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFFF9800),
                      foregroundColor: Colors.white),
                  onPressed: () {
                    final name = nameCtrl.text.trim();
                    if (name.isEmpty) return;
                    final grp = groupCtrl.text.trim().isEmpty
                        ? 'KHÁC'
                        : groupCtrl.text.trim().toUpperCase();
                    final record = {
                      'id': idCtrl.text.trim().isEmpty
                          ? 'SP_${DateTime.now().millisecondsSinceEpoch}'
                          : idCtrl.text.trim(),
                      'name': name,
                      'group': grp,
                      'unit': unitCtrl.text.trim().isEmpty
                          ? 'ly'
                          : unitCtrl.text.trim(),
                      'price': int.tryParse(priceCtrl.text.trim()) ?? 0,
                      'cost': int.tryParse(costCtrl.text.trim()) ?? 0,
                      'importPrice': int.tryParse(importCtrl.text.trim()) ?? 0,
                      'note': noteCtrl.text.trim(),
                      'imageUrl': imgCtrl.text.trim(),
                    };
                    final nextMenu = List.from(
                        currentMenu.map((e) => Map<String, dynamic>.from(e as Map)));
                    if (existing == null) {
                      nextMenu.add(record);
                    } else {
                      final idx =
                          nextMenu.indexWhere((e) => e['id'] == existing['id']);
                      if (idx >= 0) nextMenu[idx] = record;
                    }
                    final nextGroups = List.from(groups);
                    if (!nextGroups.contains(grp)) nextGroups.add(grp);
                    _shopRef.set(
                        {'menu': nextMenu, 'groups': nextGroups},
                        SetOptions(merge: true));
                    Navigator.pop(ctx);
                  },
                  child: const Text('CẬP NHẬT & ĐỒNG BỘ 6 MÁY',
                      style: TextStyle(fontWeight: FontWeight.w900)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openPurchaseDialog(Map? product) {
    final supplierCtrl = TextEditingController(text: 'Nhà cung cấp');
    final itemCtrl = TextEditingController(
        text: product?['name']?.toString() ?? 'Sữa đặc, trà');
    final qtyCtrl = TextEditingController(text: '1');
    final priceCtrl = TextEditingController(
        text: product?['importPrice']?.toString() ?? '320000');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Phiếu nhập hàng (Kho)'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
                controller: supplierCtrl,
                decoration: const InputDecoration(labelText: 'Nhà cung cấp')),
            TextField(
                controller: itemCtrl,
                decoration:
                    const InputDecoration(labelText: 'Mặt hàng / Nguyên liệu')),
            TextField(
                controller: qtyCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Số lượng')),
            TextField(
                controller: priceCtrl,
                keyboardType: TextInputType.number,
                decoration:
                    const InputDecoration(labelText: 'Thành tiền nhập (VNĐ)')),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Hủy')),
          ElevatedButton(
            onPressed: () {
              _poSeq += 1;
              final code = 'PN${_poSeq.toString().padLeft(5, '0')}';
              final amount = int.tryParse(priceCtrl.text.trim()) ?? 0;
              _purchasesCol.add({
                'poCode': code,
                'supplier': supplierCtrl.text.trim(),
                'itemName': itemCtrl.text.trim(),
                'qty': int.tryParse(qtyCtrl.text.trim()) ?? 1,
                'total': amount,
                'status': 'Đã nhập',
                'createdBy': widget.actorName,
                'createdAt': FieldValue.serverTimestamp(),
              });
              Navigator.pop(ctx);
            },
            child: const Text('Lưu phiếu nhập'),
          ),
        ],
      ),
    );
  }

  void _exportCsvModal(List orders, List purchases, List itemStats) {
    final buf = StringBuffer();
    buf.writeln('\uFEFFTenMon,DoanhThu,GiaVon,LoiNhuan');
    for (final raw in itemStats) {
      final m = raw as Map;
      final rev = (m['revenue'] as int?) ?? 0;
      final cost = (m['cost'] as int?) ?? 0;
      buf.writeln('"${m['name']}",$rev,$cost,${rev - cost}');
    }
    buf.writeln('\nLoai,MaPhieu,NoiDung,SoTien,TrangThai,NguoiThucHien');
    for (final raw in orders) {
      final o = raw as Map;
      buf.writeln(
          'BAN_LE,${o['billCode']},"${o['tableName']}",${o['total'] ?? 0},${o['paymentMethod'] ?? ''},${o['paidBy'] ?? ''}');
    }
    for (final raw in purchases) {
      final p = raw as Map;
      buf.writeln(
          'NHAP_KHO,${p['poCode']},"${p['supplier']} - ${p['itemName']}",${p['total'] ?? 0},${p['status'] ?? ''},${p['createdBy'] ?? ''}');
    }
    final csv = buf.toString();
    showModalBottomSheet(
      context: context,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Xuất Excel (CSV UTF-8 BOM)',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
            const SizedBox(height: 8),
            SizedBox(
              height: 200,
              child: SingleChildScrollView(
                  child: Text(csv, style: const TextStyle(fontSize: 12))),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                icon: const Icon(Icons.copy),
                label: const Text('Copy CSV dán vào Excel / Sheets'),
                onPressed: () {
                  Clipboard.setData(ClipboardData(
                      text: base64Encode(utf8.encode(csv)).isEmpty ? csv : csv));
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Đã copy dữ liệu Excel.')));
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot>(
      stream: _shopRef.snapshots(),
      builder: (context, shopSnap) {
        final shopData = _asMap(shopSnap.data?.data()) ?? {};
        final rawMenu = shopData['menu'];
        final menu =
            (rawMenu is List && rawMenu.isNotEmpty) ? rawMenu : _defaultProducts;
        final rawGroups = shopData['groups'];
        final groups = (rawGroups is List && rawGroups.isNotEmpty)
            ? rawGroups
            : _defaultGroups;
        if (!groups.contains(_selectedGroup) && groups.isNotEmpty) {
          _selectedGroup = groups.first.toString();
        }

        return StreamBuilder<QuerySnapshot>(
          stream:
              _ordersCol.orderBy('createdAt', descending: true).limit(300).snapshots(),
          builder: (context, ordSnap) {
            final dayOrders = [];
            int netSales = 0;
            final revMap = {};
            final costMap = {};
            final qtyMap = {};

            for (final d in ordSnap.data?.docs ?? const []) {
              final m = _asMap(d.data());
              if (m == null || !_sameDay(m['createdAt'])) continue;
              dayOrders.add({'_id': d.id, ...m});
              final total = (m['total'] as int?) ?? 0;
              netSales += total;
              final items = m['items'];
              if (items is List) {
                for (final itRaw in items) {
                  final it = itRaw as Map;
                  final name = (it['name'] ?? 'Món').toString();
                  final q = (it['qty'] as int?) ?? 1;
                  final p = (it['price'] as int?) ?? 0;
                  final c = (it['cost'] as int?) ?? 0;
                  revMap[name] = ((revMap[name] as int?) ?? 0) + p * q;
                  costMap[name] = ((costMap[name] as int?) ?? 0) + c * q;
                  qtyMap[name] = ((qtyMap[name] as int?) ?? 0) + q;
                }
              }
            }

            final itemStats = [];
            for (final entry in revMap.entries) {
              final name = entry.key.toString();
              final rev = (entry.value as int?) ?? 0;
              final cost = (costMap[name] as int?) ?? 0;
              itemStats.add({
                'name': name,
                'qty': (qtyMap[name] as int?) ?? 0,
                'revenue': rev,
                'cost': cost,
                'profit': rev - cost,
              });
            }
            itemStats.sort((a, b) => (((b as Map)['revenue'] as int?) ?? 0)
                .compareTo(((a as Map)['revenue'] as int?) ?? 0));

            return StreamBuilder<QuerySnapshot>(
              stream: _purchasesCol
                  .orderBy('createdAt', descending: true)
                  .limit(300)
                  .snapshots(),
              builder: (context, purSnap) {
                final dayPurchases = [];
                int totalImport = 0;
                for (final d in purSnap.data?.docs ?? const []) {
                  final m = _asMap(d.data());
                  if (m == null || !_sameDay(m['createdAt'])) continue;
                  dayPurchases.add({'_id': d.id, ...m});
                  totalImport += (m['total'] as int?) ?? 0;
                }

                final estProfit = netSales - totalImport;
                final cartTotal = _quickCart.fold<int>(
                  0,
                  (s, e) =>
                      s + (((e as Map)['price'] as int?) ?? 0) * ((e['qty'] as int?) ?? 1),
                );

                return Scaffold(
                  appBar: AppBar(
                    backgroundColor: const Color(0xFFFF9800),
                    foregroundColor: Colors.white,
                    title: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _bottomTab == 0
                              ? 'BÁN HÀNG 1-CHẠM • NHÓM & MÓN'
                              : (_bottomTab == 1
                                  ? 'BÁO CÁO TRÒN & LỢI NHUẬN MÓN'
                                  : 'THIẾT LẬP HỆ THỐNG'),
                          style: const TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w900),
                        ),
                        Text(
                            'VIP COFFEE • 081 9914199  |  Ca: ${widget.actorName}',
                            style: const TextStyle(fontSize: 11)),
                      ],
                    ),
                    actions: [
                      IconButton(
                        icon: const Icon(Icons.table_chart),
                        tooltip: 'Xuất Excel',
                        onPressed: () =>
                            _exportCsvModal(dayOrders, dayPurchases, itemStats),
                      ),
                    ],
                  ),
                  body: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          IconButton(
                              icon: const Icon(Icons.chevron_left),
                              onPressed: () => setState(() =>
                                  _day = _day.subtract(const Duration(days: 1)))),
                          Chip(
                              label: Text(_fmtDay(_day),
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w800))),
                          IconButton(
                              icon: const Icon(Icons.chevron_right),
                              onPressed: () => setState(() =>
                                  _day = _day.add(const Duration(days: 1)))),
                        ],
                      ),
                      if (_bottomTab == 0)
                        Expanded(
                          child: _twoColumnSalesBody(
                            menu: menu,
                            groups: groups,
                            shopData: shopData,
                            dayOrders: dayOrders,
                            dayPurchases: dayPurchases,
                            netSales: netSales,
                            totalImport: totalImport,
                            estProfit: estProfit,
                          ),
                        )
                      else if (_bottomTab == 1)
                        Expanded(
                          child: _pieAndProfitReport(
                            netSales: netSales,
                            totalImport: totalImport,
                            estProfit: estProfit,
                            itemStats: itemStats,
                          ),
                        )
                      else
                        Expanded(child: _settingsTab(shopData, menu, groups)),
                      if (_bottomTab == 0)
                        Container(
                          color: Colors.white,
                          padding: const EdgeInsets.all(8),
                          child: Row(
                            children: [
                              Expanded(
                                child: ElevatedButton.icon(
                                  style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFF008A1E),
                                      foregroundColor: Colors.white),
                                  icon: const Icon(Icons.file_download),
                                  label: const Text('EXCEL',
                                      style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w900)),
                                  onPressed: () => _exportCsvModal(
                                      dayOrders, dayPurchases, itemStats),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                flex: 2,
                                child: ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFFFF9800),
                                      foregroundColor: Colors.white),
                                  onPressed: _quickCart.isEmpty
                                      ? null
                                      : () => _saveQuickOrder(shopData),
                                  child: Text(
                                    'THU & IN • ${_vnd(cartTotal)}',
                                    style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w900),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              ElevatedButton(
                                onPressed: () => _openPurchaseDialog(null),
                                child: const Icon(Icons.add_box),
                              ),
                            ],
                          ),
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
                    currentIndex: _bottomTab,
                    type: BottomNavigationBarType.fixed,
                    selectedItemColor: const Color(0xFFFF9800),
                    onTap: (i) => setState(() => _bottomTab = i),
                    items: const [
                      BottomNavigationBarItem(
                          icon: Icon(Icons.flash_on), label: 'Bán hàng'),
                      BottomNavigationBarItem(
                          icon: Icon(Icons.pie_chart), label: 'Báo cáo'),
                      BottomNavigationBarItem(
                          icon: Icon(Icons.settings), label: 'Thiết lập'),
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _twoColumnSalesBody({
    required List menu,
    required List groups,
    required Map shopData,
    required List dayOrders,
    required List dayPurchases,
    required int netSales,
    required int totalImport,
    required int estProfit,
  }) {
    final groupItems = menu.where((raw) {
      final m = raw as Map;
      final g = (m['group'] ?? 'COFFEE').toString();
      final name = (m['name'] ?? '').toString().toLowerCase();
      final okGroup = _selectedGroup == 'TẤT CẢ' || g == _selectedGroup;
      final okSearch =
          _search.trim().isEmpty || name.contains(_search.toLowerCase());
      return okGroup && okSearch;
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            children: [
              Expanded(
                  child: _miniKpi('Thu thuần', _vnd(netSales),
                      const Color(0xFF008A1E))),
              const SizedBox(width: 6),
              Expanded(
                  child: _miniKpi('Tổng nhập', _vnd(totalImport),
                      const Color(0xFFE65100))),
              const SizedBox(width: 6),
              Expanded(
                  child: _miniKpi(
                      'Lợi nhuận',
                      '${estProfit >= 0 ? '+' : ''}${_vnd(estProfit)}',
                      const Color(0xFF00897B))),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Expanded(
          child: Row(
            children: [
              // CỘT TRÁI: NHÓM HÀNG HÓA (cuộn lên/xuống + thêm/bớt)
              SizedBox(
                width: 112,
                child: Container(
                  color: const Color(0xFFF0F1F4),
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(6),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('NHÓM',
                                style: TextStyle(
                                    fontSize: 11, fontWeight: FontWeight.w900)),
                            InkWell(
                              onTap: () => _openAddGroupDialog(groups),
                              child: const Icon(Icons.add_circle,
                                  color: Color(0xFFFF9800), size: 20),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: ListView.builder(
                          itemCount: groups.length + 1,
                          itemBuilder: (_, i) {
                            final label =
                                i == 0 ? 'TẤT CẢ' : groups[i - 1].toString();
                            final active = _selectedGroup == label;
                            return Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 3),
                              child: InkWell(
                                onTap: () =>
                                    setState(() => _selectedGroup = label),
                                onLongPress: i == 0
                                    ? null
                                    : () {
                                        final next = List.from(groups)
                                          ..removeAt(i - 1);
                                        _shopRef.set({'groups': next},
                                            SetOptions(merge: true));
                                      },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      vertical: 11, horizontal: 6),
                                  decoration: BoxDecoration(
                                    color: active
                                        ? const Color(0xFFFF9800)
                                        : Colors.white,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                        color: active
                                            ? const Color(0xFFFF9800)
                                            : Colors.grey.shade300),
                                  ),
                                  child: Text(
                                    label,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w900,
                                      color: active
                                          ? Colors.white
                                          : Colors.black87,
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              // CỘT PHẢI: DANH SÁCH / THANH TRƯỢT SẢN PHẨM THUỘC NHÓM ĐÃ CHỌN
              Expanded(
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextField(
                              decoration: const InputDecoration(
                                isDense: true,
                                prefixIcon: Icon(Icons.search, size: 18),
                                hintText: 'Tìm món...',
                                border: OutlineInputBorder(),
                              ),
                              onChanged: (v) => setState(() => _search = v),
                            ),
                          ),
                          const SizedBox(width: 6),
                          IconButton(
                            icon: const Icon(Icons.add_box,
                                color: Color(0xFFFF9800)),
                            onPressed: () =>
                                _openProductEditor(menu, groups, null),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        itemCount: groupItems.length,
                        itemBuilder: (_, i) {
                          final m = groupItems[i] as Map;
                          final id = (m['id'] ?? '').toString();
                          final qty = _cartQty(id);
                          final imgUrl = (m['imageUrl'] ?? '').toString();
                          return Card(
                            margin: const EdgeInsets.only(bottom: 6),
                            child: ListTile(
                              dense: true,
                              leading: CircleAvatar(
                                backgroundColor: const Color(0xFFFFF3E0),
                                backgroundImage: imgUrl.startsWith('http')
                                    ? NetworkImage(imgUrl)
                                    : null,
                                child: imgUrl.startsWith('http')
                                    ? null
                                    : const Icon(Icons.local_cafe,
                                        color: Color(0xFF3E1800)),
                              ),
                              title: Text('${m['name']}',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 13)),
                              subtitle: Text(
                                'Bán: ${_vnd((m['price'] as int?) ?? 0)} • Vốn: ${_vnd((m['cost'] as int?) ?? 0)}'
                                '${(m['note'] ?? '').toString().isEmpty ? '' : '\n${m['note']}'}',
                                style: const TextStyle(fontSize: 11),
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (qty > 0)
                                    IconButton(
                                      icon: const Icon(
                                          Icons.remove_circle_outline,
                                          color: Colors.red),
                                      onPressed: () => _removeQuickItem(id),
                                    ),
                                  if (qty > 0)
                                    Text('$qty',
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w900)),
                                  IconButton(
                                    icon: const Icon(Icons.add_circle,
                                        color: Color(0xFFFF9800)),
                                    onPressed: () => _addQuickItem(m),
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
            ],
          ),
        ),
        // DANH SÁCH ĐƠN BÁN LẺ NGAY DƯỚI ĐỂ IN / XÓA NHANH
        SizedBox(
          height: 110,
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            itemCount: dayOrders.length,
            itemBuilder: (_, i) {
              final o = dayOrders[i] as Map;
              return Card(
                margin: const EdgeInsets.only(bottom: 4),
                child: ListTile(
                  dense: true,
                  title: Text('${o['billCode']} • ${_vnd((o['total'] as int?) ?? 0)}',
                      style: const TextStyle(fontWeight: FontWeight.w800)),
                  subtitle: Text('${o['paymentMethod']} • ${o['paidBy']}'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.print, size: 18),
                        onPressed: () => _openReceiptSheet(
                          billCode: (o['billCode'] ?? 'BH').toString(),
                          tableName: (o['tableName'] ?? 'Quầy').toString(),
                          items: (o['items'] is List) ? o['items'] as List : const [],
                          total: (o['total'] as int?) ?? 0,
                          method: (o['paymentMethod'] ?? 'Tiền mặt').toString(),
                          shopData: shopData,
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline,
                            color: Colors.red, size: 18),
                        onPressed: () =>
                            _ordersCol.doc(o['_id'].toString()).delete(),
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
  }

  Widget _pieAndProfitReport({
    required int netSales,
    required int totalImport,
    required int estProfit,
    required List itemStats,
  }) {
    final values = <double>[];
    final colors = [
      const Color(0xFFFF9800),
      const Color(0xFF008A1E),
      const Color(0xFF1E88E5),
      const Color(0xFF8E24AA),
      const Color(0xFFE53935),
      const Color(0xFF00ACC1),
    ];
    for (int i = 0; i < math.min(6, itemStats.length); i++) {
      values.add((((itemStats[i] as Map)['revenue'] as int?) ?? 0).toDouble());
    }
    int sumCost = 0;
    int sumProfit = 0;
    for (final raw in itemStats) {
      final m = raw as Map;
      sumCost += (m['cost'] as int?) ?? 0;
      sumProfit += (m['profit'] as int?) ?? 0;
    }

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                const Text('BẢN ĐỒ TỔNG HỢP DOANH THU (HÌNH TRÒN)',
                    style: TextStyle(fontWeight: FontWeight.w900, fontSize: 14)),
                const SizedBox(height: 12),
                SizedBox(
                  height: 190,
                  width: 190,
                  child: CustomPaint(
                    painter: _PieChartPainter(values: values, colors: colors),
                    child: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text('Doanh thu',
                              style: TextStyle(fontSize: 11, color: Colors.grey)),
                          Text(_vnd(netSales),
                              style: const TextStyle(
                                  fontWeight: FontWeight.w900, fontSize: 15)),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 12,
                  runSpacing: 6,
                  children: [
                    _legend('Doanh thu', _vnd(netSales), const Color(0xFFFF9800)),
                    _legend('Giá vốn', _vnd(sumCost), const Color(0xFFE53935)),
                    _legend('Lợi nhuận', _vnd(sumProfit), const Color(0xFF008A1E)),
                    _legend('Nhập kho', _vnd(totalImport), const Color(0xFF1E88E5)),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('CHI TIẾT TỪNG MÓN (LỢI NHUẬN = DT - GIÁ VỐN)',
                    style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13)),
                const Divider(),
                if (itemStats.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(12),
                    child: Text('Chưa có đơn bán lẻ trong ngày.'),
                  ),
                for (final raw in itemStats) ...[
                  Builder(builder: (_) {
                    final m = raw as Map;
                    final rev = (m['revenue'] as int?) ?? 0;
                    final cost = (m['cost'] as int?) ?? 0;
                    final profit = rev - cost;
                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text('${m['name']} (SL: ${m['qty']})',
                          style: const TextStyle(fontWeight: FontWeight.w800)),
                      subtitle: Text(
                          'DT: ${_vnd(rev)}  •  Vốn: ${_vnd(cost)}'),
                      trailing: Text(
                        'LN: ${profit >= 0 ? '+' : ''}${_vnd(profit)}',
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          color: profit >= 0
                              ? const Color(0xFF008A1E)
                              : Colors.red,
                        ),
                      ),
                    );
                  }),
                  const Divider(height: 4),
                ],
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Tổng lợi nhuận (DT - Vốn):',
                        style: TextStyle(fontWeight: FontWeight.w900)),
                    Text(
                      '${estProfit >= 0 ? '+' : ''}${_vnd(sumProfit)}',
                      style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF008A1E)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _legend(String label, String val, Color c) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 10, height: 10, color: c),
        const SizedBox(width: 4),
        Text('$label: $val',
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
      ],
    );
  }

  Widget _miniKpi(String label, String val, Color c) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
          color: Colors.white, borderRadius: BorderRadius.circular(10)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 10, color: Colors.grey)),
          Text(val,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: 12, fontWeight: FontWeight.w900, color: c)),
        ],
      ),
    );
  }

  Widget _settingsTab(Map shopData, List menu, List groups) {
    final cfg = _asMap(shopData['paymentConfig']) ?? {};
    final bankCtrl = TextEditingController(
        text: (cfg['bankName'] ?? 'Ngân hàng TMCP Kỹ thương Việt Nam')
            .toString());
    final stkCtrl =
        TextEditingController(text: (cfg['accountNo'] ?? '1792793379').toString());
    final ownerCtrl = TextEditingController(
        text: (cfg['accountName'] ?? 'QUANG TRONG MANH').toString());

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Card(
          child: ListTile(
            leading: const Icon(Icons.restaurant_menu, color: Color(0xFFFF9800)),
            title: const Text('Quản lý sản phẩm (Ảnh, Giá vốn, Giá nhập, Ghi chú)',
                style: TextStyle(fontWeight: FontWeight.w800)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _openProductEditor(menu, groups, null),
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.create_new_folder, color: Color(0xFF008A1E)),
            title: const Text('Thêm nhóm hàng hóa (cột trái)',
                style: TextStyle(fontWeight: FontWeight.w800)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _openAddGroupDialog(groups),
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.payments),
            title: const Text('Phương thức thanh toán mặc định'),
            trailing: DropdownButton<String>(
              value: _paymentMethod,
              items: const [
                DropdownMenuItem(value: 'Tiền mặt', child: Text('Tiền mặt')),
                DropdownMenuItem(
                    value: 'Chuyển khoản', child: Text('Chuyển khoản')),
                DropdownMenuItem(value: 'Ghi nợ', child: Text('Ghi nợ')),
              ],
              onChanged: (v) =>
                  setState(() => _paymentMethod = v ?? 'Tiền mặt'),
            ),
          ),
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Cấu hình VietQR',
                    style: TextStyle(fontWeight: FontWeight.w900)),
                TextField(
                    controller: bankCtrl,
                    decoration: const InputDecoration(labelText: 'Ngân hàng')),
                TextField(
                    controller: stkCtrl,
                    decoration:
                        const InputDecoration(labelText: 'Số tài khoản')),
                TextField(
                    controller: ownerCtrl,
                    decoration: const InputDecoration(labelText: 'Tên chủ TK')),
                const SizedBox(height: 8),
                ElevatedButton(
                  onPressed: () => _shopRef.set({
                    'paymentConfig': {
                      'bankName': bankCtrl.text.trim(),
                      'accountNo': stkCtrl.text.trim(),
                      'accountName': ownerCtrl.text.trim().toUpperCase(),
                    },
                  }, SetOptions(merge: true)),
                  child: const Text('Lưu VietQR'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _PieChartPainter extends CustomPainter {
  final List<double> values;
  final List<Color> colors;
  _PieChartPainter({required this.values, required this.colors});

  @override
  void paint(Canvas canvas, Size size) {
    final total = values.fold<double>(0, (s, v) => s + (v > 0 ? v : 0));
    final rect = Rect.fromLTWH(8, 8, size.width - 16, size.height - 16);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 28;

    if (total <= 0) {
      paint.color = const Color(0xFFE0E0E0);
      canvas.drawArc(rect, 0, math.pi * 2, false, paint);
      return;
    }

    double start = -math.pi / 2;
    for (int i = 0; i < values.length; i++) {
      final v = values[i];
      if (v <= 0) continue;
      final sweep = (v / total) * math.pi * 2;
      paint.color = colors[i % colors.length];
      canvas.drawArc(rect, start, sweep, false, paint);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _PieChartPainter oldDelegate) => true;
}