import 'dart:io';
import 'dart:math' as math;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:excel/excel.dart' as xls;
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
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
  final _actorCtrl = TextEditingController(text: 'TRONG MANH');

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() async {
    final p = await SharedPreferences.getInstance();
    _shopCtrl.text = p.getString('shop_code') ?? 'VIP-NPT-01';
    _actorCtrl.text = p.getString('actor_name') ?? 'TRONG MANH';
    if (mounted) setState(() {});
  }

  void _enter() async {
    final shop =
        _shopCtrl.text.trim().isEmpty ? 'VIP-NPT-01' : _shopCtrl.text.trim();
    final actor =
        _actorCtrl.text.trim().isEmpty ? 'TRONG MANH' : _actorCtrl.text.trim();
    final p = await SharedPreferences.getInstance();
    await p.setString('shop_code', shop);
    await p.setString('actor_name', actor);
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => VipPosShell(shopCode: shop, actorName: actor),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFFFF9800),
        foregroundColor: Colors.white,
        title: const Text('Bán Hàng • UỐNG'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TextField(
              controller: _shopCtrl,
              decoration: const InputDecoration(
                labelText: 'Mã quán (đồng bộ 6 máy)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _actorCtrl,
              decoration: const InputDecoration(
                labelText: 'Tên máy / thu ngân',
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
                child: const Text('VÀO BÁN HÀNG',
                    style: TextStyle(fontWeight: FontWeight.w900)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class VipPosShell extends StatefulWidget {
  final String shopCode;
  final String actorName;
  const VipPosShell({
    super.key,
    required this.shopCode,
    required this.actorName,
  });

  @override
  State<VipPosShell> createState() => _VipPosShellState();
}

class _VipPosShellState extends State<VipPosShell> {
  int _bottomTab = 0; // 0: Trang chủ, 1: Báo cáo, 2: Kiểm soát, 3: Thiết lập
  int _homeMode = 0; // 0: Hub, 1: Sơ đồ bàn xanh, 2: Tại quầy
  String _zoneId = 'via_he';
  String _selectedGroup = 'TẤT CẢ';
  String _policy = 'Tại cửa hàng';
  String _paymentMethod = 'Tiền mặt';
  DateTime _day = DateTime.now();
  int _billSeq = 21;
  int _poSeq = 3;

  final List _counterCart = [];
  BannerAd? _bannerAd;
  bool _bannerLoaded = false;

  final _defaultGroups = [
    'COFFEE',
    'TRÀ',
    'NƯỚC HOA QUẢ',
    'SINH TỐ',
    'NƯỚC CHAI/ L...',
    'THUỐC LÁ',
    'SODA',
    'ĐÁ XAY',
    'SẠC XE ĐIỆN',
  ];

  final _defaultMenu = [
    {
      'id': 'm1',
      'name': 'Bạc Xỉu',
      'group': 'COFFEE',
      'price': 20000,
      'cost': 14000,
      'importPrice': 11000,
      'note': '',
      'imageUrl': '',
    },
    {
      'id': 'm2',
      'name': 'Cacao',
      'group': 'COFFEE',
      'price': 17000,
      'cost': 11000,
      'importPrice': 9000,
      'note': '',
      'imageUrl': '',
    },
    {
      'id': 'm3',
      'name': 'Cacao Sữa',
      'group': 'COFFEE',
      'price': 20000,
      'cost': 12000,
      'importPrice': 10000,
      'note': '',
      'imageUrl': '',
    },
    {
      'id': 'm4',
      'name': 'Cafe PHIN',
      'group': 'COFFEE',
      'price': 14000,
      'cost': 8000,
      'importPrice': 7000,
      'note': '',
      'imageUrl': '',
    },
    {
      'id': 'm5',
      'name': 'Trà Lipton',
      'group': 'TRÀ',
      'price': 14000,
      'cost': 8000,
      'importPrice': 6500,
      'note': '',
      'imageUrl': '',
    },
    {
      'id': 'm6',
      'name': 'Trà Đường',
      'group': 'TRÀ',
      'price': 12000,
      'cost': 6000,
      'importPrice': 5000,
      'note': '',
      'imageUrl': '',
    },
    {
      'id': 'm7',
      'name': 'Sinh Tố Mãng Cầu',
      'group': 'SINH TỐ',
      'price': 28000,
      'cost': 16000,
      'importPrice': 14000,
      'note': '',
      'imageUrl': '',
    },
    {
      'id': 'm8',
      'name': 'Sữa chua lắc Dâu',
      'group': 'NƯỚC HOA QUẢ',
      'price': 33000,
      'cost': 19000,
      'importPrice': 17000,
      'note': '',
      'imageUrl': '',
    },
    {
      'id': 'm9',
      'name': 'Gói SAIGON',
      'group': 'NƯỚC CHAI/ L...',
      'price': 19000,
      'cost': 15000,
      'importPrice': 14000,
      'note': '',
      'imageUrl': '',
    },
    {
      'id': 'm10',
      'name': 'Soda Chanh',
      'group': 'SODA',
      'price': 18000,
      'cost': 9000,
      'importPrice': 8000,
      'note': '',
      'imageUrl': '',
    },
    {
      'id': 'm11',
      'name': 'Đá xay Matcha',
      'group': 'ĐÁ XAY',
      'price': 30000,
      'cost': 17000,
      'importPrice': 15000,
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
  CollectionReference get _tablesCol => _shopRef.collection('tables');
  CollectionReference get _ordersCol => _shopRef.collection('orders');
  CollectionReference get _purchasesCol => _shopRef.collection('purchases');
  CollectionReference get _logsCol => _shopRef.collection('audit_logs');

  Map<String, dynamic>? _asMap(Object? raw) {
    if (raw is Map<String, dynamic>) return raw;
    if (raw is Map) return Map<String, dynamic>.from(raw);
    return null;
  }

  List _parseItems(Object? raw) {
    if (raw is! List) return const [];
    return raw
        .where((e) => e is Map)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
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

  String _fmtDateTime(Object? ts) {
    DateTime dt = DateTime.now();
    if (ts is Timestamp) dt = ts.toDate();
    final dd = dt.day.toString().padLeft(2, '0');
    final mm = dt.month.toString().padLeft(2, '0');
    final hh = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    return '$dd-$mm-${dt.year} $hh:$min';
  }

  String _safeBillCode(Map o) {
    final raw = o['billCode'];
    if (raw != null &&
        raw.toString().trim().isNotEmpty &&
        raw.toString() != 'null') {
      return raw.toString();
    }
    final id = (o['_id'] ?? '').toString();
    return id.isEmpty
        ? 'BH00000'
        : 'BH${id.substring(0, id.length >= 5 ? 5 : id.length).toUpperCase()}';
  }

  String _zoneTitle(String id) =>
      id == 'trong_nha' ? 'Trong nhà' : (id == 'vong' ? 'VÕNG' : 'Vỉa hè');
  String _unitTitle(String id) => id == 'vong' ? 'Võng' : 'Bàn';

  bool _sameDay(Object? ts) {
    if (ts is! Timestamp) return true;
    final dt = ts.toDate();
    return dt.year == _day.year && dt.month == _day.month && dt.day == _day.day;
  }

  Future<void> _exportAccountingExcel(
      List orders, List purchases, Map shopData) async {
    try {
      final excel = xls.Excel.createExcel();
      const sheetName = 'Bao_Cao_Ban_Hang';
      final sheet = excel[sheetName];
      excel.setDefaultSheet(sheetName);
      if (excel.tables.containsKey('Sheet1')) {
        excel.delete('Sheet1');
      }

      final shopName = (shopData['shopName'] ?? 'VIP COFFEE').toString();
      final shopAddr =
          (shopData['shopAddress'] ?? 'Ấp Thắng Lợi, xã Vĩnh Tuy, tỉnh An Giang')
              .toString();
      final now = DateTime.now();
      final dateStr =
          '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/${now.year}';

      sheet.appendRow(
          [xls.TextCellValue('ĐƠN VỊ: $shopName ($shopAddr)')]);
      sheet.appendRow([xls.TextCellValue('BÁO CÁO BÁN HÀNG')]);
      sheet.appendRow([
        xls.TextCellValue(
            'Ngày lập: $dateStr  |  Mã đơn vị: ${widget.shopCode}  |  Đơn vị tính: VNĐ')
      ]);
      sheet.appendRow([xls.TextCellValue('')]);
      sheet.appendRow([
        xls.TextCellValue('Ngày tháng năm'),
        xls.TextCellValue('Số phiếu'),
        xls.TextCellValue('Tên hàng hóa'),
        xls.TextCellValue('Đơn giá'),
        xls.TextCellValue('Số lượng'),
        xls.TextCellValue('Doanh thu'),
        xls.TextCellValue('Giá vốn'),
        xls.TextCellValue('Lợi nhuận'),
      ]);

      int totalQty = 0;
      int totalRev = 0;
      int totalCost = 0;
      int totalProfit = 0;

      for (final raw in orders) {
        final o = raw as Map;
        final bill = _safeBillCode(o);
        final ts = o['createdAt'];
        final dt = ts is Timestamp ? ts.toDate() : now;
        final rowDate =
            '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';
        final items = _parseItems(o['items']);

        for (final itRaw in items) {
          final it = itRaw as Map;
          final name = (it['name'] ?? 'Món').toString();
          final price = (it['price'] as int?) ?? 0;
          final qty = (it['qty'] as int?) ?? 1;
          final unitCost = (it['cost'] as int?) ?? 0;
          final rev = price * qty;
          final cost = unitCost * qty;
          final profit = rev - cost;

          totalQty += qty;
          totalRev += rev;
          totalCost += cost;
          totalProfit += profit;

          sheet.appendRow([
            xls.TextCellValue(rowDate),
            xls.TextCellValue(bill),
            xls.TextCellValue(name),
            xls.IntCellValue(price),
            xls.IntCellValue(qty),
            xls.IntCellValue(rev),
            xls.IntCellValue(cost),
            xls.IntCellValue(profit),
          ]);
        }
      }

      sheet.appendRow([
        xls.TextCellValue('TỔNG CỘNG'),
        xls.TextCellValue(''),
        xls.TextCellValue(''),
        xls.TextCellValue(''),
        xls.IntCellValue(totalQty),
        xls.IntCellValue(totalRev),
        xls.IntCellValue(totalCost),
        xls.IntCellValue(totalProfit),
      ]);

      if (purchases.isNotEmpty) {
        sheet.appendRow([xls.TextCellValue('')]);
        sheet.appendRow([xls.TextCellValue('BẢNG KÊ NHẬP KHO TRONG NGÀY')]);
        sheet.appendRow([
          xls.TextCellValue('Ngày tháng năm'),
          xls.TextCellValue('Số phiếu'),
          xls.TextCellValue('Nhà cung cấp'),
          xls.TextCellValue('Mặt hàng'),
          xls.TextCellValue('Trạng thái'),
          xls.TextCellValue('Tiền nhập'),
        ]);
        for (final raw in purchases) {
          final p = raw as Map;
          final ts = p['createdAt'];
          final dt = ts is Timestamp ? ts.toDate() : now;
          final rowDate =
              '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}/${dt.year}';
          sheet.appendRow([
            xls.TextCellValue(rowDate),
            xls.TextCellValue((p['poCode'] ?? '').toString()),
            xls.TextCellValue((p['supplier'] ?? '').toString()),
            xls.TextCellValue((p['itemName'] ?? '').toString()),
            xls.TextCellValue((p['status'] ?? 'Đã nhập').toString()),
            xls.IntCellValue((p['total'] as int?) ?? 0),
          ]);
        }
      }

      final bytes = excel.encode();
      if (bytes == null) return;

      final dir = await getTemporaryDirectory();
      final fileName =
          'Bao_Cao_Ban_Hang_${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}.xlsx';
      final file = File('${dir.path}/$fileName');
      await file.writeAsBytes(bytes, flush: true);

      if (!mounted) return;
      await Share.shareXFiles(
        [XFile(file.path)],
        text: 'Báo cáo bán hàng $shopName ($dateStr)',
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Lỗi xuất Excel: $e')),
      );
    }
  }

  void _addItemToTable(String zoneId, int idx, Map item) async {
    final ref = _tablesCol.doc('${zoneId}_$idx');
    await FirebaseFirestore.instance.runTransaction((tx) async {
      final snap = await tx.get(ref);
      final data = _asMap(snap.data()) ?? {};
      final items = List.from(_parseItems(data['items']));
      final i = items.indexWhere((e) => (e as Map)['id'] == item['id']);
      if (i >= 0) {
        final cur = Map<String, dynamic>.from(items[i] as Map);
        cur['qty'] = ((cur['qty'] as int?) ?? 1) + 1;
        items[i] = cur;
      } else {
        items.add({
          'id': item['id'],
          'name': item['name'],
          'group': item['group'] ?? 'COFFEE',
          'price': item['price'],
          'cost': item['cost'] ?? item['importPrice'] ?? 0,
          'qty': 1,
        });
      }
      tx.set(
        ref,
        {
          'zoneId': zoneId,
          'index': idx,
          'openedBy': data['openedBy'] ?? widget.actorName,
          'openedAt': data['openedAt'] ?? FieldValue.serverTimestamp(),
          'guests': (data['guests'] as int?) ?? 1,
          'items': items,
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
    });
  }

  void _removeOneFromTable(String zoneId, int idx, String id) async {
    final ref = _tablesCol.doc('${zoneId}_$idx');
    await FirebaseFirestore.instance.runTransaction((tx) async {
      final snap = await tx.get(ref);
      final items = List.from(_parseItems(_asMap(snap.data())?['items']));
      final i = items.indexWhere((e) => (e as Map)['id'] == id);
      if (i < 0) return;
      final cur = Map<String, dynamic>.from(items[i] as Map);
      final q = (cur['qty'] as int?) ?? 1;
      if (q <= 1) {
        items.removeAt(i);
      } else {
        cur['qty'] = q - 1;
        items[i] = cur;
      }
      tx.set(ref, {'items': items, 'updatedAt': FieldValue.serverTimestamp()},
          SetOptions(merge: true));
    });
  }

  void _checkoutTable({
    required String zoneId,
    required int idx,
    required List items,
    required Map shopData,
  }) async {
    if (items.isEmpty) return;
    _billSeq += 1;
    final code = 'BH${_billSeq.toString().padLeft(5, '0')}';
    int total = 0;
    int totalCost = 0;
    for (final raw in items) {
      final m = raw as Map;
      final q = (m['qty'] as int?) ?? 1;
      total += ((m['price'] as int?) ?? 0) * q;
      totalCost += ((m['cost'] as int?) ?? 0) * q;
    }
    await FirebaseFirestore.instance.runTransaction((tx) async {
      tx.set(_ordersCol.doc(), {
        'billCode': code,
        'tableName': '${_zoneTitle(zoneId)} - ${_unitTitle(zoneId)} $idx',
        'items': items,
        'total': total,
        'cashGiven': total,
        'totalCost': totalCost,
        'profit': total - totalCost,
        'paymentMethod': _paymentMethod,
        'paidBy': widget.actorName,
        'createdAt': FieldValue.serverTimestamp(),
      });
      tx.set(_tablesCol.doc('${zoneId}_$idx'),
          {'items': [], 'note': '', 'updatedAt': FieldValue.serverTimestamp()},
          SetOptions(merge: true));
      tx.set(_logsCol.doc(), {
        'action': 'CHECKOUT',
        'actor': widget.actorName,
        'target': '${_unitTitle(zoneId)} $idx',
        'detail': '$code - ${_vnd(total)} ($_paymentMethod)',
        'createdAt': FieldValue.serverTimestamp(),
      });
    });
    if (!mounted) return;
    _openReceiptSheet(
      billCode: code,
      tableName: '${_zoneTitle(zoneId)} - ${_unitTitle(zoneId)} $idx',
      items: items,
      total: total,
      method: _paymentMethod,
      shopData: shopData,
      cashier: widget.actorName,
      cashGiven: total,
    );
  }

  String _buildReceiptText({
    required String billCode,
    required String tableName,
    required String createdAtText,
    required String cashier,
    required List items,
    required int total,
    required int cashGiven,
    required String method,
    required Map shopData,
  }) {
    final name = (shopData['shopName'] ?? 'Vip coffee').toString();
    final addr =
        (shopData['shopAddress'] ?? 'ấp Thắng Lợi, Vĩnh Tuy, An Giang')
            .toString();
    final phone = (shopData['shopPhone'] ?? '081 9914199').toString();
    final b = StringBuffer();
    b.writeln(name);
    b.writeln(addr);
    b.writeln(phone);
    b.writeln('Phiếu Thanh Toán');
    b.writeln('Số phiếu $billCode');
    b.writeln('Ngày tạo: $createdAtText');
    b.writeln('T.Ngân: $cashier | $tableName');
    b.writeln('--------------------------------');
    int totalQty = 0;
    for (final raw in items) {
      if (raw is! Map) continue;
      final q = (raw['qty'] as int?) ?? 1;
      final p = (raw['price'] as int?) ?? 0;
      totalQty += q;
      b.writeln('${raw['name']}  x$q  ${_vnd(p * q)}');
    }
    b.writeln('--------------------------------');
    b.writeln('Tổng SL món: $totalQty');
    b.writeln('Thành tiền: ${_vnd(total)}');
    b.writeln('Tổng thanh toán: ${_vnd(total)}');
    b.writeln('+ $method: ${_vnd(total)}');
    b.writeln('Tiền khách đưa: ${_vnd(cashGiven)}');
    return b.toString();
  }

  void _openReceiptSheet({
    required String billCode,
    required String tableName,
    required List items,
    required int total,
    required String method,
    required Map shopData,
    Object? createdAt,
    String? cashier,
    int? cashGiven,
  }) {
    final cleanCode =
        (billCode.isEmpty || billCode == 'null') ? 'BH00000' : billCode;
    final cleanTable = (tableName.isEmpty || tableName == 'null')
        ? 'Tại cửa hàng'
        : tableName;
    final cleanCashier =
        (cashier == null || cashier.isEmpty || cashier == 'null')
            ? widget.actorName
            : cashier;
    final dateText = _fmtDateTime(createdAt);
    final given = cashGiven ?? total;
    final shopName = (shopData['shopName'] ?? 'Vip coffee').toString();
    final shopAddr =
        (shopData['shopAddress'] ?? 'ấp Thắng Lợi, Vĩnh Tuy, An Giang')
            .toString();
    final shopPhone = (shopData['shopPhone'] ?? '081 9914199').toString();

    int totalQty = 0;
    final parsed = [];
    for (final raw in items) {
      if (raw is! Map) continue;
      final q = (raw['qty'] as int?) ?? 1;
      final p = (raw['price'] as int?) ?? 0;
      totalQty += q;
      parsed.add({
        'name': (raw['name'] ?? 'Món').toString(),
        'qty': q,
        'lineTotal': p * q,
      });
    }

    final text = _buildReceiptText(
      billCode: cleanCode,
      tableName: cleanTable,
      createdAtText: dateText,
      cashier: cleanCashier,
      items: items,
      total: total,
      cashGiven: given,
      method: method,
      shopData: shopData,
    );

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (ctx) => Scaffold(
          backgroundColor: Colors.white,
          appBar: AppBar(
            backgroundColor: const Color(0xFFFF9800),
            foregroundColor: Colors.white,
            title: const Text('Hóa đơn',
                style: TextStyle(fontWeight: FontWeight.w800)),
          ),
          body: SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(22, 20, 22, 16),
                    children: [
                      Text(shopName,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              fontSize: 24, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 4),
                      Text(shopAddr,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              fontSize: 16, color: Colors.black87)),
                      Text(shopPhone,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              fontSize: 15, color: Colors.black87)),
                      const SizedBox(height: 14),
                      const Text('Phiếu Thanh Toán',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              fontSize: 22, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 4),
                      Text('Số phiếu $cleanCode',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              fontSize: 16, color: Colors.black87)),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Ngày tạo',
                              style: TextStyle(fontSize: 16)),
                          Text(dateText, style: const TextStyle(fontSize: 16)),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('T.Ngân: $cleanCashier',
                              style: const TextStyle(fontSize: 16)),
                          Text(cleanTable,
                              style: const TextStyle(
                                  fontSize: 16, fontWeight: FontWeight.w700)),
                        ],
                      ),
                      const SizedBox(height: 14),
                      const Row(
                        children: [
                          Expanded(
                              flex: 5,
                              child: Text('Tên:',
                                  style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700))),
                          Expanded(
                              flex: 2,
                              child: Text('Sl:',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700))),
                          Expanded(
                              flex: 3,
                              child: Text('Tổng:',
                                  textAlign: TextAlign.right,
                                  style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700))),
                        ],
                      ),
                      const Divider(thickness: 1.2, color: Colors.black54),
                      for (final row in parsed) ...[
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Row(
                            children: [
                              Expanded(
                                  flex: 5,
                                  child: Text('${(row as Map)['name']}',
                                      style: const TextStyle(fontSize: 16))),
                              Expanded(
                                  flex: 2,
                                  child: Text('${row['qty']}',
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(fontSize: 16))),
                              Expanded(
                                  flex: 3,
                                  child: Text(
                                      _vnd((row['lineTotal'] as int?) ?? 0),
                                      textAlign: TextAlign.right,
                                      style: const TextStyle(fontSize: 16))),
                            ],
                          ),
                        ),
                      ],
                      const Divider(thickness: 1.2, color: Colors.black54),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Tổng SL món',
                              style: TextStyle(fontSize: 16)),
                          Text('$totalQty',
                              style: const TextStyle(fontSize: 16)),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Thành tiền',
                              style: TextStyle(
                                  fontSize: 17, fontWeight: FontWeight.w800)),
                          Text(_vnd(total),
                              style: const TextStyle(
                                  fontSize: 17, fontWeight: FontWeight.w800)),
                        ],
                      ),
                      const Divider(thickness: 1.2, color: Colors.black54),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Tổng thanh toán',
                              style: TextStyle(
                                  fontSize: 17, fontWeight: FontWeight.w800)),
                          Text(_vnd(total),
                              style: const TextStyle(
                                  fontSize: 17, fontWeight: FontWeight.w800)),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('+ $method',
                              style: const TextStyle(fontSize: 16)),
                          Text(_vnd(total),
                              style: const TextStyle(fontSize: 16)),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Tiền khách đưa',
                              style: TextStyle(fontSize: 16)),
                          Text(_vnd(given),
                              style: const TextStyle(fontSize: 16)),
                        ],
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.fromLTRB(18, 10, 18, 16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    border:
                        Border(top: BorderSide(color: Colors.grey.shade200)),
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        icon: const Icon(Icons.share,
                            color: Color(0xFFFF9800), size: 28),
                        tooltip: 'Copy hóa đơn',
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: text));
                          ScaffoldMessenger.of(ctx).showSnackBar(
                            const SnackBar(
                                content: Text('Đã copy nội dung hóa đơn.')),
                          );
                        },
                      ),
                      const SizedBox(width: 6),
                      IconButton(
                        icon: const Icon(Icons.print,
                            color: Color(0xFFFF9800), size: 30),
                        tooltip: 'Ghi log in lại',
                        onPressed: () {
                          _logsCol.add({
                            'action': 'REPRINT',
                            'actor': widget.actorName,
                            'target': cleanCode,
                            'detail':
                                'In lại hóa đơn $cleanCode (${_vnd(total)})',
                            'createdAt': FieldValue.serverTimestamp(),
                          });
                          ScaffoldMessenger.of(ctx).showSnackBar(
                            const SnackBar(
                                content: Text('Đã ghi log in lại hóa đơn.')),
                          );
                        },
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: SizedBox(
                          height: 50,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFFF9800),
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            onPressed: () =>
                                Navigator.of(ctx).popUntil((r) => r.isFirst),
                            child: const Text('Tạo đơn mới',
                                style: TextStyle(
                                    fontSize: 17, fontWeight: FontWeight.w800)),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _openOrderSummaryScreen({
    required String zoneId,
    required int idx,
    required List menu,
    required List groups,
    required Map shopData,
  }) {
    final tableDoc = _tablesCol.doc('${zoneId}_$idx');
    final billCode = 'BH${(_billSeq + 1).toString().padLeft(5, '0')}';
    final tableLabel = '${_zoneTitle(zoneId)} - ${_unitTitle(zoneId)} $idx';
    TextEditingController? noteCtrl;
    String lastNote = '';

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (ctx) => StreamBuilder<DocumentSnapshot>(
          stream: tableDoc.snapshots(),
          builder: (ctx, snap) {
            final data = _asMap(snap.data?.data()) ?? {};
            final items = _parseItems(data['items']);
            final noteVal = (data['note'] ?? '').toString();
            if (noteCtrl == null) {
              noteCtrl = TextEditingController(text: noteVal);
              lastNote = noteVal;
            } else if (noteVal != lastNote && noteCtrl!.text == lastNote) {
              noteCtrl!.text = noteVal;
              lastNote = noteVal;
            }

            int totalQty = 0;
            int subtotal = 0;
            for (final raw in items) {
              final m = raw as Map;
              final q = (m['qty'] as int?) ?? 1;
              final p = (m['price'] as int?) ?? 0;
              totalQty += q;
              subtotal += p * q;
            }

            return Scaffold(
              backgroundColor: const Color(0xFFF5F5F7),
              appBar: AppBar(
                backgroundColor: const Color(0xFFFF9800),
                foregroundColor: Colors.white,
                title: Row(
                  children: [
                    Text(billCode,
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w700)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(tableLabel,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 18, fontWeight: FontWeight.w800)),
                    ),
                  ],
                ),
                actions: [
                  IconButton(
                    icon: const Icon(Icons.person_add_alt_1),
                    tooltip: 'Khách',
                    onPressed: () {
                      final nextGuests = ((data['guests'] as int?) ?? 1) + 1;
                      tableDoc.set({'guests': nextGuests}, SetOptions(merge: true));
                      ScaffoldMessenger.of(ctx).showSnackBar(
                        SnackBar(content: Text('Số khách: $nextGuests')),
                      );
                    },
                  ),
                  IconButton(
                    icon: const Icon(Icons.edit_note),
                    tooltip: 'Lưu ghi chú',
                    onPressed: () {
                      final txt = noteCtrl?.text.trim() ?? '';
                      tableDoc.set({'note': txt}, SetOptions(merge: true));
                      lastNote = txt;
                      ScaffoldMessenger.of(ctx).showSnackBar(
                        const SnackBar(content: Text('Đã lưu ghi chú bàn.')),
                      );
                    },
                  ),
                ],
              ),
              body: Column(
                children: [
                  Container(
                    color: Colors.white,
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                    child: Row(
                      children: [
                        Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFF3E0),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Icon(Icons.card_giftcard,
                              color: Color(0xFFE53935)),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: SizedBox(
                            height: 46,
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: const Color(0xFFFF9800),
                                side: const BorderSide(
                                    color: Color(0xFFFF9800), width: 1.4),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8)),
                              ),
                              icon: const Icon(Icons.add, size: 22),
                              label: const Text('Thêm món',
                                  style: TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w700)),
                              onPressed: () {
                                Navigator.pop(ctx);
                                _openTableOrderScreen(
                                  zoneId: zoneId,
                                  idx: idx,
                                  menu: menu,
                                  groups: groups,
                                  shopData: shopData,
                                );
                              },
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  Expanded(
                    child: items.isEmpty
                        ? const Center(
                            child: Text('Bàn chưa có món nào.',
                                style: TextStyle(color: Colors.black54)))
                        : ListView.separated(
                            itemCount: items.length,
                            separatorBuilder: (_, __) =>
                                const Divider(height: 1, color: Colors.black12),
                            itemBuilder: (_, i) {
                              final m = items[i] as Map;
                              final id = (m['id'] ?? '').toString();
                              final qty = (m['qty'] as int?) ?? 1;
                              final price = (m['price'] as int?) ?? 0;
                              final lineTotal = price * qty;
                              return Container(
                                color: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 16, vertical: 14),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          RichText(
                                            text: TextSpan(
                                              style: const TextStyle(
                                                  color: Colors.black87,
                                                  fontSize: 17),
                                              children: [
                                                TextSpan(
                                                  text: '${qty}x ',
                                                  style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.w800),
                                                ),
                                                TextSpan(
                                                  text: '${m['name']}',
                                                  style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.w700),
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(_vnd(price),
                                              style: const TextStyle(
                                                  color: Colors.black54,
                                                  fontSize: 14)),
                                        ],
                                      ),
                                    ),
                                    Text(_vnd(lineTotal),
                                        style: const TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.w800)),
                                    const SizedBox(width: 12),
                                    InkWell(
                                      onTap: () =>
                                          _removeOneFromTable(zoneId, idx, id),
                                      child: const Icon(Icons.delete_outline,
                                          color: Color(0xFFE53935), size: 22),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                  ),
                  Container(
                    color: const Color(0xFFFCE4EC),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: noteCtrl,
                            decoration: const InputDecoration(
                              isDense: true,
                              border: InputBorder.none,
                              hintText: 'Ghi chú đơn...',
                              prefixText: 'Ghi chú: ',
                              prefixStyle: TextStyle(
                                  color: Color(0xFF880E4F),
                                  fontWeight: FontWeight.w600),
                            ),
                            style: const TextStyle(
                                color: Color(0xFF880E4F), fontSize: 15),
                            onSubmitted: (v) {
                              tableDoc.set(
                                  {'note': v.trim()}, SetOptions(merge: true));
                              lastNote = v.trim();
                            },
                          ),
                        ),
                        InkWell(
                          onTap: () {
                            noteCtrl?.clear();
                            lastNote = '';
                            tableDoc.set({'note': ''}, SetOptions(merge: true));
                          },
                          child: const CircleAvatar(
                            radius: 13,
                            backgroundColor: Color(0xFFE53935),
                            child: Icon(Icons.close,
                                size: 16, color: Colors.white),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    color: Colors.white,
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Tạm tính',
                                style: TextStyle(
                                    color: Colors.black54, fontSize: 15)),
                            Text(_vnd(subtotal),
                                style: const TextStyle(
                                    fontSize: 16, fontWeight: FontWeight.w700)),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            InkWell(
                              onTap: () {
                                _logsCol.add({
                                  'action': 'TEMP_PRINT',
                                  'actor': widget.actorName,
                                  'target': tableLabel,
                                  'detail':
                                      'In tạm tính $billCode (${_vnd(subtotal)})',
                                  'createdAt': FieldValue.serverTimestamp(),
                                });
                                ScaffoldMessenger.of(ctx).showSnackBar(
                                  const SnackBar(
                                      content: Text('Đã ghi log in tạm tính.')),
                                );
                              },
                              child: const Column(
                                children: [
                                  Icon(Icons.print_outlined,
                                      color: Colors.black54, size: 26),
                                  Text('In tạm tính',
                                      style: TextStyle(
                                          fontSize: 11, color: Colors.black54)),
                                ],
                              ),
                            ),
                            const Spacer(),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text('Tổng cộng ($totalQty)',
                                    style: const TextStyle(
                                        fontSize: 14, color: Colors.black54)),
                                Text(_vnd(subtotal),
                                    style: const TextStyle(
                                        fontSize: 20,
                                        fontWeight: FontWeight.w900,
                                        color: Color(0xFF1E88E5))),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            SizedBox(
                              width: 48,
                              height: 48,
                              child: OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                  padding: EdgeInsets.zero,
                                  backgroundColor: const Color(0xFFEDE7F6),
                                  side: BorderSide.none,
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8)),
                                ),
                                onPressed: () => Navigator.pop(ctx),
                                child: const Icon(Icons.keyboard_arrow_up,
                                    color: Colors.black87),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: SizedBox(
                                height: 48,
                                child: OutlinedButton(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: const Color(0xFFFF9800),
                                    side: const BorderSide(
                                        color: Color(0xFFFF9800), width: 1.4),
                                    shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8)),
                                  ),
                                  onPressed: () {
                                    tableDoc.set({
                                      'note': noteCtrl?.text.trim() ?? '',
                                      'updatedAt':
                                          FieldValue.serverTimestamp(),
                                    }, SetOptions(merge: true));
                                    Navigator.pop(ctx);
                                  },
                                  child: const Text('Lưu',
                                      style: TextStyle(
                                          fontSize: 17,
                                          fontWeight: FontWeight.w800)),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: SizedBox(
                                height: 48,
                                child: ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFFFF9800),
                                    foregroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8)),
                                  ),
                                  onPressed: items.isEmpty
                                      ? null
                                      : () {
                                          Navigator.pop(ctx);
                                          _checkoutTable(
                                            zoneId: zoneId,
                                            idx: idx,
                                            items: items,
                                            shopData: shopData,
                                          );
                                        },
                                  child: const Text('Thanh toán',
                                      style: TextStyle(
                                          fontSize: 17,
                                          fontWeight: FontWeight.w800)),
                                ),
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
    );
  }

  void _openTableOrderScreen({
    required String zoneId,
    required int idx,
    required List menu,
    required List groups,
    required Map shopData,
  }) {
    final tableDoc = _tablesCol.doc('${zoneId}_$idx');
    final tableLabel = '${_zoneTitle(zoneId)} - ${_unitTitle(zoneId)} $idx';
    final billCode = 'BH${(_billSeq + 1).toString().padLeft(5, '0')}';

    String grp = _selectedGroup;
    String q = '';
    String policy = _policy;
    bool showSearch = false;
    TextEditingController? noteCtrl;
    String lastNote = '';

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setLocal) => StreamBuilder<DocumentSnapshot>(
            stream: tableDoc.snapshots(),
            builder: (ctx, snap) {
              final docData = _asMap(snap.data?.data()) ?? {};
              final items = _parseItems(docData['items']);
              final noteVal = (docData['note'] ?? '').toString();
              if (noteCtrl == null) {
                noteCtrl = TextEditingController(text: noteVal);
                lastNote = noteVal;
              } else if (noteVal != lastNote && noteCtrl!.text == lastNote) {
                noteCtrl!.text = noteVal;
                lastNote = noteVal;
              }

              int totalQty = 0;
              int subtotal = 0;
              final qtyMap = {};
              for (final raw in items) {
                final m = raw as Map;
                final k = (m['qty'] as int?) ?? 1;
                final p = (m['price'] as int?) ?? 0;
                totalQty += k;
                subtotal += p * k;
                qtyMap[m['id']] = ((qtyMap[m['id']] as int?) ?? 0) + k;
              }

              final filtered = menu.where((raw) {
                final m = raw as Map;
                final okG = grp == 'TẤT CẢ' || (m['group'] ?? '') == grp;
                final okQ = q.trim().isEmpty ||
                    (m['name'] ?? '')
                        .toString()
                        .toLowerCase()
                        .contains(q.toLowerCase());
                return okG && okQ;
              }).toList();

              return Scaffold(
                backgroundColor: Colors.white,
                appBar: AppBar(
                  backgroundColor: const Color(0xFFFF9800),
                  foregroundColor: Colors.white,
                  title: Text('$billCode  $tableLabel',
                      style: const TextStyle(
                          fontSize: 17, fontWeight: FontWeight.w800)),
                  actions: [
                    IconButton(
                      icon: const Icon(Icons.person_add_alt_1),
                      onPressed: () {
                        final g = ((docData['guests'] as int?) ?? 1) + 1;
                        tableDoc.set({'guests': g}, SetOptions(merge: true));
                      },
                    ),
                    IconButton(
                      icon: const Icon(Icons.check_box_outlined),
                      onPressed: () {
                        tableDoc.set({
                          'note': noteCtrl?.text.trim() ?? '',
                          'updatedAt': FieldValue.serverTimestamp(),
                        }, SetOptions(merge: true));
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          const SnackBar(content: Text('Đã lưu tạm đơn.')),
                        );
                      },
                    ),
                    IconButton(
                      icon: const Icon(Icons.more_vert),
                      onPressed: () => _openOrderSummaryScreen(
                        zoneId: zoneId,
                        idx: idx,
                        menu: menu,
                        groups: groups,
                        shopData: shopData,
                      ),
                    ),
                  ],
                ),
                body: Column(
                  children: [
                    Container(
                      color: Colors.white,
                      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFF3E0),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Icon(Icons.card_giftcard,
                                  color: Color(0xFFE53935)),
                            ),
                            const SizedBox(width: 8),
                            _topToolChip(
                              icon: Icons.search,
                              label: 'Tìm kiếm',
                              onTap: () =>
                                  setLocal(() => showSearch = !showSearch),
                            ),
                            const SizedBox(width: 8),
                            _topToolChip(
                              icon: Icons.local_offer_outlined,
                              label: policy,
                              showChevron: true,
                              onTap: () => setLocal(() => policy =
                                  policy == 'Tại cửa hàng'
                                      ? 'Mang đi'
                                      : 'Tại cửa hàng'),
                            ),
                            const SizedBox(width: 8),
                            _topToolChip(
                              icon: Icons.gavel,
                              label: 'Chính sách',
                              onTap: () {
                                _policy = policy;
                                ScaffoldMessenger.of(ctx).showSnackBar(
                                  SnackBar(content: Text('Chính sách: $policy')),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (showSearch)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
                        child: TextField(
                          autofocus: true,
                          decoration: const InputDecoration(
                            isDense: true,
                            prefixIcon: Icon(Icons.search),
                            hintText: 'Tìm tên món...',
                            border: OutlineInputBorder(),
                          ),
                          onChanged: (v) => setLocal(() => q = v),
                        ),
                      ),
                    Expanded(
                      child: Row(
                        children: [
                          SizedBox(
                            width: 108,
                            child: ListView.builder(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 6),
                              itemCount: groups.length,
                              itemBuilder: (_, i) {
                                final label = groups[i].toString();
                                final active = grp == label;
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(10),
                                    onTap: () => setLocal(() {
                                      grp = label;
                                      _selectedGroup = label;
                                    }),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 14, horizontal: 6),
                                      decoration: BoxDecoration(
                                        color: active
                                            ? const Color(0xFFFF9800)
                                            : const Color(0xFFF6F6F8),
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                          color: active
                                              ? const Color(0xFFFF9800)
                                              : Colors.grey.shade300,
                                        ),
                                      ),
                                      child: Text(
                                        label,
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w800,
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
                          Expanded(
                            child: GridView.builder(
                              padding: const EdgeInsets.fromLTRB(4, 6, 10, 10),
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 2,
                                childAspectRatio: 0.72,
                                crossAxisSpacing: 10,
                                mainAxisSpacing: 10,
                              ),
                              itemCount: filtered.length,
                              itemBuilder: (_, i) {
                                final m = filtered[i] as Map;
                                final id = (m['id'] ?? '').toString();
                                final qty = (qtyMap[id] as int?) ?? 0;
                                final img = (m['imageUrl'] ?? '').toString();
                                return InkWell(
                                  onTap: () => _addItemToTable(zoneId, idx, m),
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                          color: Colors.grey.shade200),
                                    ),
                                    clipBehavior: Clip.antiAlias,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        Expanded(
                                          child: Stack(
                                            fit: StackFit.expand,
                                            children: [
                                              img.startsWith('http')
                                                  ? Image.network(img,
                                                      fit: BoxFit.cover)
                                                  : Container(
                                                      color: const Color(
                                                          0xFFFFF3E0),
                                                      child: const Icon(
                                                          Icons.local_cafe,
                                                          size: 46,
                                                          color: Color(
                                                              0xFF3E1800)),
                                                    ),
                                              if (qty > 0)
                                                Positioned(
                                                  top: 6,
                                                  left: 6,
                                                  child: CircleAvatar(
                                                    radius: 13,
                                                    backgroundColor:
                                                        const Color(0xFF008A1E),
                                                    child: Text('$qty',
                                                        style: const TextStyle(
                                                            color: Colors.white,
                                                            fontSize: 12,
                                                            fontWeight:
                                                                FontWeight
                                                                    .w900)),
                                                  ),
                                                ),
                                              if (qty > 0)
                                                Positioned(
                                                  top: 6,
                                                  right: 6,
                                                  child: GestureDetector(
                                                    onTap: () =>
                                                        _removeOneFromTable(
                                                            zoneId, idx, id),
                                                    child: const CircleAvatar(
                                                      radius: 13,
                                                      backgroundColor:
                                                          Colors.red,
                                                      child: Icon(Icons.remove,
                                                          size: 16,
                                                          color: Colors.white),
                                                    ),
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                        Padding(
                                          padding: const EdgeInsets.fromLTRB(
                                              10, 10, 10, 12),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text('${m['name']}',
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                      fontSize: 16,
                                                      fontWeight:
                                                          FontWeight.w700)),
                                              const SizedBox(height: 6),
                                              Text(
                                                  _vnd((m['price'] as int?) ??
                                                      0),
                                                  style: const TextStyle(
                                                      fontSize: 16,
                                                      color: Color(0xFFFF9800),
                                                      fontWeight:
                                                          FontWeight.w800)),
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
                      color: const Color(0xFFFCE4EC),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: noteCtrl,
                              decoration: const InputDecoration(
                                isDense: true,
                                border: InputBorder.none,
                                hintText: 'Ghi chú...',
                                prefixText: 'Ghi chú: ',
                                prefixStyle: TextStyle(
                                    color: Color(0xFF880E4F),
                                    fontWeight: FontWeight.w600),
                              ),
                              style: const TextStyle(
                                  color: Color(0xFF880E4F), fontSize: 15),
                              onSubmitted: (v) {
                                tableDoc.set({'note': v.trim()},
                                    SetOptions(merge: true));
                                lastNote = v.trim();
                              },
                            ),
                          ),
                          InkWell(
                            onTap: () {
                              noteCtrl?.clear();
                              lastNote = '';
                              tableDoc.set(
                                  {'note': ''}, SetOptions(merge: true));
                            },
                            child: const CircleAvatar(
                              radius: 13,
                              backgroundColor: Color(0xFFE53935),
                              child: Icon(Icons.close,
                                  size: 16, color: Colors.white),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      color: Colors.white,
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                      child: Column(
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              InkWell(
                                onTap: () {
                                  _logsCol.add({
                                    'action': 'TEMP_PRINT',
                                    'actor': widget.actorName,
                                    'target': tableLabel,
                                    'detail':
                                        'In tạm tính $billCode (${_vnd(subtotal)})',
                                    'createdAt': FieldValue.serverTimestamp(),
                                  });
                                  ScaffoldMessenger.of(ctx).showSnackBar(
                                    const SnackBar(
                                        content:
                                            Text('Đã ghi log in tạm tính.')),
                                  );
                                },
                                child: const Column(
                                  children: [
                                    Icon(Icons.print_outlined,
                                        color: Colors.black54, size: 26),
                                    Text('In tạm tính',
                                        style: TextStyle(
                                            fontSize: 11,
                                            color: Colors.black54)),
                                  ],
                                ),
                              ),
                              const Spacer(),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text('Tổng cộng ($totalQty)',
                                      style: const TextStyle(
                                          fontSize: 14, color: Colors.black54)),
                                  Text(_vnd(subtotal),
                                      style: const TextStyle(
                                          fontSize: 20,
                                          fontWeight: FontWeight.w900,
                                          color: Color(0xFF1E88E5))),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: SizedBox(
                                  height: 48,
                                  child: OutlinedButton(
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: const Color(0xFFFF9800),
                                      side: const BorderSide(
                                          color: Color(0xFFFF9800), width: 1.4),
                                      shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(8)),
                                    ),
                                    onPressed: () {
                                      Navigator.pop(ctx);
                                      _openOrderSummaryScreen(
                                        zoneId: zoneId,
                                        idx: idx,
                                        menu: menu,
                                        groups: groups,
                                        shopData: shopData,
                                      );
                                    },
                                    child: const Text('Xem đơn',
                                        style: TextStyle(
                                            fontSize: 17,
                                            fontWeight: FontWeight.w800)),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: SizedBox(
                                  height: 48,
                                  child: ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFFFF9800),
                                      foregroundColor: Colors.white,
                                      shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(8)),
                                    ),
                                    onPressed: () {
                                      tableDoc.set({
                                        'note': noteCtrl?.text.trim() ?? '',
                                        'updatedAt':
                                            FieldValue.serverTimestamp(),
                                      }, SetOptions(merge: true));
                                      Navigator.pop(ctx);
                                    },
                                    child: const Text('Lưu',
                                        style: TextStyle(
                                            fontSize: 17,
                                            fontWeight: FontWeight.w800)),
                                  ),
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

  Widget _topToolChip({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool showChevron = false,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: const Color(0xFFF6F6F8),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            Icon(icon, size: 19, color: Colors.black87),
            const SizedBox(width: 6),
            Text(label,
                style:
                    const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
            if (showChevron) ...[
              const SizedBox(width: 4),
              const Icon(Icons.keyboard_arrow_down,
                  size: 18, color: Colors.black54),
            ],
          ],
        ),
      ),
    );
  }

  void _openProductSheet(List menu, List groups, Map? existing) {
    final nameCtrl =
        TextEditingController(text: existing?['name']?.toString() ?? '');
    final grpCtrl = TextEditingController(
        text: existing?['group']?.toString() ??
            (_selectedGroup == 'TẤT CẢ' ? 'COFFEE' : _selectedGroup));
    final priceCtrl =
        TextEditingController(text: existing?['price']?.toString() ?? '20000');
    final costCtrl =
        TextEditingController(text: existing?['cost']?.toString() ?? '12000');
    final impCtrl = TextEditingController(
        text: existing?['importPrice']?.toString() ?? '10000');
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
              Text(existing == null ? 'Thêm sản phẩm' : 'Sửa sản phẩm',
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w900)),
              TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Tên món *')),
              TextField(
                  controller: grpCtrl,
                  decoration: const InputDecoration(labelText: 'Nhóm')),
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
                          controller: impCtrl,
                          keyboardType: TextInputType.number,
                          decoration:
                              const InputDecoration(labelText: 'Giá nhập'))),
                ],
              ),
              TextField(
                  controller: imgCtrl,
                  decoration: const InputDecoration(labelText: 'Link ảnh món')),
              TextField(
                  controller: noteCtrl,
                  decoration: const InputDecoration(labelText: 'Ghi chú')),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                height: 46,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFFF9800),
                      foregroundColor: Colors.white),
                  onPressed: () {
                    final name = nameCtrl.text.trim();
                    if (name.isEmpty) return;
                    final g = grpCtrl.text.trim().isEmpty
                        ? 'COFFEE'
                        : grpCtrl.text.trim().toUpperCase();
                    final rec = {
                      'id': existing?['id'] ??
                          'm_${DateTime.now().millisecondsSinceEpoch}',
                      'name': name,
                      'group': g,
                      'price': int.tryParse(priceCtrl.text.trim()) ?? 0,
                      'cost': int.tryParse(costCtrl.text.trim()) ?? 0,
                      'importPrice': int.tryParse(impCtrl.text.trim()) ?? 0,
                      'note': noteCtrl.text.trim(),
                      'imageUrl': imgCtrl.text.trim(),
                    };
                    final next = List.from(menu
                        .map((e) => Map<String, dynamic>.from(e as Map)));
                    if (existing == null) {
                      next.add(rec);
                    } else {
                      final idx =
                          next.indexWhere((e) => e['id'] == existing['id']);
                      if (idx >= 0) next[idx] = rec;
                    }
                    final nextG = List.from(groups);
                    if (!nextG.contains(g)) nextG.add(g);
                    _shopRef.set(
                        {'menu': next, 'groups': nextG}, SetOptions(merge: true));
                    Navigator.pop(ctx);
                  },
                  child: const Text('CẬP NHẬT'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openPurchaseDialog() {
    final supCtrl = TextEditingController(text: 'Nhà cung cấp');
    final itemCtrl = TextEditingController(text: 'Sữa đặc, trà');
    final amtCtrl = TextEditingController(text: '320000');
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nhập hàng (Kho)'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
                controller: supCtrl,
                decoration: const InputDecoration(labelText: 'Nhà cung cấp')),
            TextField(
                controller: itemCtrl,
                decoration: const InputDecoration(labelText: 'Mặt hàng')),
            TextField(
                controller: amtCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Tiền nhập')),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Hủy')),
          ElevatedButton(
            onPressed: () {
              _poSeq += 1;
              _purchasesCol.add({
                'poCode': 'PN${_poSeq.toString().padLeft(5, '0')}',
                'supplier': supCtrl.text.trim(),
                'itemName': itemCtrl.text.trim(),
                'total': int.tryParse(amtCtrl.text.trim()) ?? 0,
                'status': 'Đã nhập',
                'createdBy': widget.actorName,
                'createdAt': FieldValue.serverTimestamp(),
              });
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
    return StreamBuilder<DocumentSnapshot>(
      stream: _shopRef.snapshots(),
      builder: (context, shopSnap) {
        final shopData = _asMap(shopSnap.data?.data()) ?? {};
        final rawMenu = shopData['menu'];
        final menu =
            (rawMenu is List && rawMenu.isNotEmpty) ? rawMenu : _defaultMenu;
        final rawGroups = shopData['groups'];
        final groups = (rawGroups is List && rawGroups.isNotEmpty)
            ? rawGroups
            : _defaultGroups;
        final zones = _asMap(shopData['zones']) ?? {};
        final counts = {
          'via_he': (zones['via_he'] as int?) ?? 10,
          'trong_nha': (zones['trong_nha'] as int?) ?? 3,
          'vong': (zones['vong'] as int?) ?? 15,
        };

        return StreamBuilder<QuerySnapshot>(
          stream: _ordersCol
              .orderBy('createdAt', descending: true)
              .limit(300)
              .snapshots(),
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
              netSales += (m['total'] as int?) ?? 0;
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
            final itemStats = [
              for (final e in revMap.entries)
                {
                  'name': e.key.toString(),
                  'qty': (qtyMap[e.key] as int?) ?? 0,
                  'revenue': (e.value as int?) ?? 0,
                  'cost': (costMap[e.key] as int?) ?? 0,
                }
            ]..sort((a, b) => ((b['revenue'] as int?) ?? 0)
                .compareTo((a['revenue'] as int?) ?? 0));

            return StreamBuilder<QuerySnapshot>(
              stream: _purchasesCol
                  .orderBy('createdAt', descending: true)
                  .limit(200)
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

                Widget body;
                if (_bottomTab == 0) {
                  if (_homeMode == 0) {
                    body = _hubView(
                        menu, groups, dayOrders, dayPurchases, shopData);
                  } else if (_homeMode == 1) {
                    body = _greenTablesView(counts, menu, groups, shopData);
                  } else {
                    body = _counterView(menu, groups, shopData);
                  }
                } else if (_bottomTab == 1) {
                  body = _reportPieView(
                      netSales, totalImport, itemStats, dayPurchases);
                } else if (_bottomTab == 2) {
                  body = _controlView(dayOrders, dayPurchases, shopData);
                } else {
                  body = _settingsView(menu, groups, shopData, counts);
                }

                return Scaffold(
                  appBar: AppBar(
                    backgroundColor: const Color(0xFFFF9800),
                    foregroundColor: Colors.white,
                    title: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Bán Hàng • UỐNG',
                            style: TextStyle(fontWeight: FontWeight.w900)),
                        Text('${widget.shopCode} • ${widget.actorName}',
                            style: const TextStyle(fontSize: 12)),
                      ],
                    ),
                    actions: [
                      IconButton(
                        icon: const Icon(Icons.home),
                        onPressed: () => setState(() {
                          _bottomTab = 0;
                          _homeMode = 0;
                        }),
                      ),
                    ],
                  ),
                  body: Column(
                    children: [
                      Expanded(child: body),
                      if (_bannerLoaded && _bannerAd != null)
                        SafeArea(
                          top: false,
                          child: SizedBox(
                            width: _bannerAd!.size.width.toDouble(),
                            height: _bannerAd!.size.height.toDouble(),
                            child: AdWidget(ad: _bannerAd!),
                          ),
                        ),
                    ],
                  ),
                  bottomNavigationBar: BottomNavigationBar(
                    currentIndex: _bottomTab,
                    type: BottomNavigationBarType.fixed,
                    selectedItemColor: const Color(0xFFFF9800),
                    onTap: (i) => setState(() {
                      _bottomTab = i;
                      if (i == 0) _homeMode = 0;
                    }),
                    items: const [
                      BottomNavigationBarItem(
                          icon: Icon(Icons.home), label: 'Trang chủ'),
                      BottomNavigationBarItem(
                          icon: Icon(Icons.bar_chart), label: 'Báo cáo'),
                      BottomNavigationBarItem(
                          icon: Icon(Icons.receipt_long), label: 'Kiểm soát'),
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

  Widget _hubView(
      List menu, List groups, List orders, List purchases, Map shopData) {
    return Padding(
      padding: const EdgeInsets.all(14),
      child: GridView.count(
        crossAxisCount: 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        children: [
          _hubBtn(Icons.room_service, 'Tại bàn', const Color(0xFFE53935),
              () => setState(() => _homeMode = 1)),
          _hubBtn(Icons.storefront, 'Tại quầy', const Color(0xFF008A1E),
              () => setState(() => _homeMode = 2)),
          _hubBtn(Icons.bar_chart, 'Báo cáo', const Color(0xFFFF9800),
              () => setState(() => _bottomTab = 1)),
          _hubBtn(Icons.file_download, 'Xuất Excel', const Color(0xFF1E88E5),
              () => _exportAccountingExcel(orders, purchases, shopData)),
          _hubBtn(Icons.inventory_2, 'Nhập kho', const Color(0xFF8E24AA),
              _openPurchaseDialog),
          _hubBtn(Icons.receipt_long, 'Kiểm soát', const Color(0xFF757575),
              () => setState(() => _bottomTab = 2)),
        ],
      ),
    );
  }

  Widget _hubBtn(IconData icon, String label, Color color, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        decoration: BoxDecoration(
            color: Colors.white, borderRadius: BorderRadius.circular(18)),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircleAvatar(
                radius: 32,
                backgroundColor: color,
                child: Icon(icon, color: Colors.white, size: 32)),
            const SizedBox(height: 10),
            Text(label,
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          ],
        ),
      ),
    );
  }

  Widget _greenTablesView(
      Map<String, int> counts, List menu, List groups, Map shopData) {
    return StreamBuilder<QuerySnapshot>(
      stream: _tablesCol.snapshots(),
      builder: (context, snap) {
        final tMap = {
          for (final d in snap.data?.docs ?? const []) d.id: _asMap(d.data())
        };
        int busyViaHe = 0, busyNha = 0, busyVong = 0;
        for (int i = 1; i <= (counts['via_he'] ?? 10); i++) {
          if (_parseItems(tMap['via_he_$i']?['items']).isNotEmpty) busyViaHe++;
        }
        for (int i = 1; i <= (counts['trong_nha'] ?? 3); i++) {
          if (_parseItems(tMap['trong_nha_$i']?['items']).isNotEmpty) busyNha++;
        }
        for (int i = 1; i <= (counts['vong'] ?? 15); i++) {
          if (_parseItems(tMap['vong_$i']?['items']).isNotEmpty) busyVong++;
        }
        final totalSlots = (counts['via_he'] ?? 10) +
            (counts['trong_nha'] ?? 3) +
            (counts['vong'] ?? 15);
        final emptySlots = totalSlots - (busyViaHe + busyNha + busyVong);
        final n = counts[_zoneId] ?? 10;

        return Column(
          children: [
            Container(
              color: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Row(
                children: [
                  Text('Đang trống $emptySlots',
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(width: 14),
                  _zoneChip(
                      'via_he', 'Vỉa hè', '$busyViaHe/${counts['via_he']}'),
                  const SizedBox(width: 10),
                  _zoneChip('vong', 'VÕNG', '$busyVong/${counts['vong']}'),
                  const SizedBox(width: 10),
                  _zoneChip('trong_nha', 'Trong nhà',
                      '$busyNha/${counts['trong_nha']}'),
                ],
              ),
            ),
            Expanded(
              child: GridView.builder(
                padding: const EdgeInsets.all(10),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  childAspectRatio: 1.15,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                ),
                itemCount: n,
                itemBuilder: (_, i) {
                  final idx = i + 1;
                  final tData = tMap['${_zoneId}_$idx'] ?? {};
                  final items = _parseItems(tData['items']);
                  final busy = items.isNotEmpty;
                  final total = items.fold<int>(
                      0,
                      (s, e) =>
                          s +
                          (((e as Map)['price'] as int?) ?? 0) *
                              ((e['qty'] as int?) ?? 1));
                  return InkWell(
                    onTap: () => _openTableOrderScreen(
                        zoneId: _zoneId,
                        idx: idx,
                        menu: menu,
                        groups: groups,
                        shopData: shopData),
                    child: Container(
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                            color: busy
                                ? const Color(0xFF4CAF50)
                                : Colors.grey.shade300),
                      ),
                      child: Column(
                        children: [
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 6),
                            color: busy
                                ? const Color(0xFF4CAF50)
                                : const Color(0xFFE0E0E0),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                    busy
                                        ? (tData['openedBy'] ?? widget.actorName)
                                            .toString()
                                        : 'Bàn trống',
                                    style: TextStyle(
                                        color: busy
                                            ? Colors.white
                                            : Colors.black87,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 12)),
                                if (busy)
                                  InkWell(
                                    onTap: () => _checkoutTable(
                                        zoneId: _zoneId,
                                        idx: idx,
                                        items: items,
                                        shopData: shopData),
                                    child: const Icon(Icons.payments,
                                        color: Colors.white, size: 18),
                                  ),
                              ],
                            ),
                          ),
                          Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text('${_unitTitle(_zoneId)} $idx',
                                    style: TextStyle(
                                        fontSize: 18,
                                        fontWeight: FontWeight.w900,
                                        color: busy
                                            ? const Color(0xFF2E7D32)
                                            : Colors.black87)),
                                if (busy)
                                  Text(_vnd(total),
                                      style: const TextStyle(
                                          color: Color(0xFF2E7D32),
                                          fontWeight: FontWeight.w800)),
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
        );
      },
    );
  }

  Widget _zoneChip(String id, String label, String badge) {
    final active = _zoneId == id;
    return InkWell(
      onTap: () => setState(() => _zoneId = id),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          border: Border(
              bottom: BorderSide(
                  color: active ? const Color(0xFFFF9800) : Colors.transparent,
                  width: 3)),
        ),
        child: Row(
          children: [
            Text(label,
                style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: active ? const Color(0xFFFF9800) : Colors.black87)),
            const SizedBox(width: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(
                  color: active ? const Color(0xFFFF9800) : Colors.grey.shade500,
                  borderRadius: BorderRadius.circular(10)),
              child: Text(badge,
                  style: const TextStyle(color: Colors.white, fontSize: 10)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _counterView(List menu, List groups, Map shopData) {
    final sum = _counterCart.fold<int>(
        0,
        (s, e) =>
            s + (((e as Map)['price'] as int?) ?? 0) * ((e['qty'] as int?) ?? 1));
    final allGroups = ['TẤT CẢ', ...groups.map((e) => e.toString())];
    final filtered = menu.where((raw) {
      final m = raw as Map;
      return _selectedGroup == 'TẤT CẢ' || (m['group'] ?? '') == _selectedGroup;
    }).toList();

    return Column(
      children: [
        Expanded(
          child: Row(
            children: [
              SizedBox(
                width: 108,
                child: ListView.builder(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  itemCount: allGroups.length,
                  itemBuilder: (_, i) {
                    final label = allGroups[i];
                    final active = _selectedGroup == label;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => setState(() => _selectedGroup = label),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              vertical: 14, horizontal: 6),
                          decoration: BoxDecoration(
                            color: active
                                ? const Color(0xFFFF9800)
                                : const Color(0xFFF6F6F8),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: active
                                  ? const Color(0xFFFF9800)
                                  : Colors.grey.shade300,
                            ),
                          ),
                          child: Text(
                            label,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: active ? Colors.white : Colors.black87,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              Expanded(
                child: GridView.builder(
                  padding: const EdgeInsets.fromLTRB(4, 6, 10, 10),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    childAspectRatio: 0.72,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                  ),
                  itemCount: filtered.length,
                  itemBuilder: (_, i) {
                    final m = filtered[i] as Map;
                    final img = (m['imageUrl'] ?? '').toString();
                    return InkWell(
                      onTap: () => setState(() => _counterCart.add({
                            'id': m['id'],
                            'name': m['name'],
                            'price': m['price'],
                            'cost': m['cost'] ?? m['importPrice'] ?? 0,
                            'qty': 1,
                          })),
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.grey.shade200),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              child: img.startsWith('http')
                                  ? Image.network(img, fit: BoxFit.cover)
                                  : Container(
                                      color: const Color(0xFFFFF3E0),
                                      child: const Icon(Icons.local_cafe,
                                          size: 46, color: Color(0xFF3E1800)),
                                    ),
                            ),
                            Padding(
                              padding:
                                  const EdgeInsets.fromLTRB(10, 10, 10, 12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('${m['name']}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w700)),
                                  const SizedBox(height: 6),
                                  Text(_vnd((m['price'] as int?) ?? 0),
                                      style: const TextStyle(
                                          fontSize: 16,
                                          color: Color(0xFFFF9800),
                                          fontWeight: FontWeight.w800)),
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
          padding: const EdgeInsets.all(12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Quầy: ${_counterCart.length} món • ${_vnd(sum)}',
                  style: const TextStyle(
                      fontWeight: FontWeight.w900, color: Color(0xFF1E88E5))),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFFF9800),
                    foregroundColor: Colors.white),
                onPressed: _counterCart.isEmpty
                    ? null
                    : () async {
                        _billSeq += 1;
                        final code = 'BH${_billSeq.toString().padLeft(5, '0')}';
                        final items = List.from(_counterCart);
                        int totalCost = 0;
                        for (final raw in items) {
                          final it = raw as Map;
                          totalCost += ((it['cost'] as int?) ?? 0) *
                              ((it['qty'] as int?) ?? 1);
                        }
                        await _ordersCol.add({
                          'billCode': code,
                          'tableName': 'Quầy / Mang đi',
                          'items': items,
                          'total': sum,
                          'cashGiven': sum,
                          'totalCost': totalCost,
                          'profit': sum - totalCost,
                          'paymentMethod': _paymentMethod,
                          'paidBy': widget.actorName,
                          'createdAt': FieldValue.serverTimestamp(),
                        });
                        setState(() => _counterCart.clear());
                        if (!mounted) return;
                        _openReceiptSheet(
                          billCode: code,
                          tableName: 'Quầy',
                          items: items,
                          total: sum,
                          method: _paymentMethod,
                          shopData: shopData,
                          cashier: widget.actorName,
                          cashGiven: sum,
                        );
                      },
                child: const Text('Thanh toán'),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _reportPieView(
      int netSales, int totalImport, List itemStats, List purchases) {
    final values = [
      for (int i = 0; i < math.min(6, itemStats.length); i++)
        (((itemStats[i] as Map)['revenue'] as int?) ?? 0).toDouble()
    ];
    final colors = [
      const Color(0xFFFF9800),
      const Color(0xFF008A1E),
      const Color(0xFF1E88E5),
      const Color(0xFF8E24AA),
      const Color(0xFFE53935),
      const Color(0xFF00ACC1),
    ];
    int sumCost = 0;
    for (final raw in itemStats) {
      sumCost += ((raw as Map)['cost'] as int?) ?? 0;
    }
    final profit = netSales - sumCost;

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                const Text('BẢN ĐỒ TỔNG HỢP DOANH THU',
                    style: TextStyle(fontWeight: FontWeight.w900)),
                const SizedBox(height: 12),
                SizedBox(
                  height: 180,
                  width: 180,
                  child: CustomPaint(
                    painter: _DonutPainter(values: values, colors: colors),
                    child: Center(
                        child: Text(_vnd(netSales),
                            style: const TextStyle(
                                fontWeight: FontWeight.w900, fontSize: 15))),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                    'Doanh thu: ${_vnd(netSales)} • Giá vốn: ${_vnd(sumCost)} • Lợi nhuận: ${_vnd(profit)} • Nhập kho: ${_vnd(totalImport)}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w700)),
              ],
            ),
          ),
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('CHI TIẾT TỪNG MÓN (LỢI NHUẬN = DT - GIÁ VỐN)',
                    style: TextStyle(fontWeight: FontWeight.w900)),
                const Divider(),
                for (final raw in itemStats) ...[
                  Builder(builder: (_) {
                    final m = raw as Map;
                    final rev = (m['revenue'] as int?) ?? 0;
                    final cost = (m['cost'] as int?) ?? 0;
                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text('${m['name']} (SL ${m['qty']})',
                          style: const TextStyle(fontWeight: FontWeight.w800)),
                      subtitle: Text('DT: ${_vnd(rev)} • Vốn: ${_vnd(cost)}'),
                      trailing: Text('LN: ${_vnd(rev - cost)}',
                          style: const TextStyle(
                              color: Color(0xFF008A1E),
                              fontWeight: FontWeight.w900)),
                    );
                  }),
                ],
                const Divider(),
                const Text('NHẬP HÀNG TRONG NGÀY',
                    style: TextStyle(fontWeight: FontWeight.w900)),
                for (final raw in purchases) ...[
                  Builder(builder: (_) {
                    final p = raw as Map;
                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text('${p['poCode']} • ${p['supplier']}'),
                      subtitle: Text('${p['itemName']}'),
                      trailing: Text(_vnd((p['total'] as int?) ?? 0),
                          style: const TextStyle(fontWeight: FontWeight.w900)),
                    );
                  }),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _controlView(List orders, List purchases, Map shopData) {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        const Text('ĐƠN BÁN LẺ (XÓA / IN LẠI)',
            style: TextStyle(fontWeight: FontWeight.w900)),
        for (final raw in orders) ...[
          Builder(builder: (_) {
            final o = raw as Map;
            final code = _safeBillCode(o);
            return Card(
              child: ListTile(
                title: Text('$code • ${_vnd((o['total'] as int?) ?? 0)}'),
                subtitle: Text('${o['tableName']} • ${o['paymentMethod']}'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.print),
                      onPressed: () => _openReceiptSheet(
                        billCode: code,
                        tableName: (o['tableName'] ?? 'Tại cửa hàng').toString(),
                        items: _parseItems(o['items']),
                        total: (o['total'] as int?) ?? 0,
                        method: (o['paymentMethod'] ?? 'Tiền mặt').toString(),
                        shopData: shopData,
                        createdAt: o['createdAt'],
                        cashier: o['paidBy']?.toString(),
                        cashGiven: (o['cashGiven'] as int?) ??
                            ((o['total'] as int?) ?? 0),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_outline, color: Colors.red),
                      onPressed: () =>
                          _ordersCol.doc(o['_id'].toString()).delete(),
                    ),
                  ],
                ),
              ),
            );
          }),
        ],
        const SizedBox(height: 8),
        const Text('PHIẾU NHẬP KHO',
            style: TextStyle(fontWeight: FontWeight.w900)),
        for (final raw in purchases) ...[
          Builder(builder: (_) {
            final p = raw as Map;
            return Card(
              child: ListTile(
                title:
                    Text('${p['poCode']} • ${_vnd((p['total'] as int?) ?? 0)}'),
                subtitle: Text('${p['supplier']} • ${p['itemName']}'),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline, color: Colors.red),
                  onPressed: () =>
                      _purchasesCol.doc(p['_id'].toString()).delete(),
                ),
              ),
            );
          }),
        ],
      ],
    );
  }

  Widget _settingsView(
      List menu, List groups, Map shopData, Map<String, int> counts) {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Card(
          child: ListTile(
            leading: const Icon(Icons.add_circle, color: Color(0xFFFF9800)),
            title: const Text('Thêm sản phẩm (ảnh, giá nhập, giá vốn, ghi chú)'),
            onTap: () => _openProductSheet(menu, groups, null),
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.inventory_2, color: Color(0xFF008A1E)),
            title: const Text('Tạo phiếu nhập hàng (Kho)'),
            onTap: _openPurchaseDialog,
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.payments),
            title: const Text('Thanh toán mặc định'),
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
        for (final raw in menu) ...[
          Builder(builder: (_) {
            final m = raw as Map;
            return Card(
              child: ListTile(
                title: Text('${m['name']} (${m['group']})'),
                subtitle: Text(
                    'Bán: ${_vnd((m['price'] as int?) ?? 0)} • Vốn: ${_vnd((m['cost'] as int?) ?? 0)} • Nhập: ${_vnd((m['importPrice'] as int?) ?? 0)}'),
                trailing: IconButton(
                  icon: const Icon(Icons.edit),
                  onPressed: () => _openProductSheet(menu, groups, m),
                ),
              ),
            );
          }),
        ],
      ],
    );
  }
}

class _DonutPainter extends CustomPainter {
  final List<double> values;
  final List<Color> colors;
  _DonutPainter({required this.values, required this.colors});

  @override
  void paint(Canvas canvas, Size size) {
    final total = values.fold<double>(0, (s, v) => s + (v > 0 ? v : 0));
    final rect = Rect.fromLTWH(8, 8, size.width - 16, size.height - 16);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 26;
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
  bool shouldRepaint(covariant _DonutPainter oldDelegate) => true;
}