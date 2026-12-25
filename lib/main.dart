import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:excel/excel.dart' as xls;
import 'package:file_picker/file_picker.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:image_picker/image_picker.dart';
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

Widget _fallbackCafeIcon(double size) {
  return Container(
    color: const Color(0xFFFFF3E0),
    child: Icon(Icons.local_cafe, size: size, color: const Color(0xFF3E1800)),
  );
}

Widget _buildDishImage(String raw, {double iconSize = 46}) {
  final src = raw.trim();
  if (src.startsWith('data:image')) {
    final comma = src.indexOf(',');
    if (comma > 0) {
      try {
        final bytes = base64Decode(src.substring(comma + 1));
        return Image.memory(
          bytes,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _fallbackCafeIcon(iconSize),
        );
      } catch (_) {}
    }
  }
  if (src.startsWith('http://') || src.startsWith('https://')) {
    return Image.network(
      src,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => _fallbackCafeIcon(iconSize),
    );
  }
  if (src.isNotEmpty && File(src).existsSync()) {
    return Image.file(
      File(src),
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => _fallbackCafeIcon(iconSize),
    );
  }
  return _fallbackCafeIcon(iconSize);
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
          ? const _StartupGate()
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

class _StartupGate extends StatefulWidget {
  const _StartupGate();

  @override
  State<_StartupGate> createState() => _StartupGateState();
}

class _StartupGateState extends State<_StartupGate> {
  Widget? _target;

  @override
  void initState() {
    super.initState();
    _resolveSession();
  }

  Future<void> _resolveSession() async {
    final p = await SharedPreferences.getInstance();
    final shop = (p.getString('shop_code') ?? '').trim();
    final actor = (p.getString('actor_name') ?? '').trim();
    final pin = (p.getString('actor_pin') ?? '').trim();
    final isOwner = p.getBool('is_owner') ?? true;

    if (shop.isEmpty || actor.isEmpty || pin.length != 4) {
      if (mounted) setState(() => _target = const GateScreen());
      return;
    }

    if (!isOwner) {
      try {
        final subDocId = '${actor.toUpperCase()}_$pin';
        final snap = await FirebaseFirestore.instance
            .collection('sub_devices')
            .doc(subDocId)
            .get();
        if (!snap.exists ||
            (snap.data()?['shopCode'] ?? '').toString() != shop) {
          await p.remove('actor_pin');
          if (mounted) setState(() => _target = const GateScreen());
          return;
        }
      } catch (_) {}
    }

    if (mounted) {
      setState(() => _target = VipPosShell(
            shopCode: shop,
            actorName: actor,
            isOwner: isOwner,
          ));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_target != null) return _target!;
    return const Scaffold(
      body: Center(
        child: CircularProgressIndicator(color: Color(0xFFFF9800)),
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
  final _nameCtrl = TextEditingController();
  final _pinCtrl = TextEditingController();
  bool _loading = false;
  String? _err;

  @override
  void initState() {
    super.initState();
    _loadSaved();
  }

  void _loadSaved() async {
    final p = await SharedPreferences.getInstance();
    final savedName = p.getString('actor_name');
    if (savedName != null && savedName.isNotEmpty) {
      _nameCtrl.text = savedName;
    }
    if (mounted) setState(() {});
  }

  String _makeShopCode(String name, String pin) {
    final clean = name
        .trim()
        .toUpperCase()
        .replaceAll(RegExp(r'[^A-Z0-9]'), '');
    final prefix = clean.isEmpty ? 'VIP' : clean;
    return '${prefix}_$pin';
  }

  Future<void> _enter() async {
    final name = _nameCtrl.text.trim();
    final pin = _pinCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _err = 'Vui lòng nhập tên đăng nhập.');
      return;
    }
    if (pin.length != 4 || int.tryParse(pin) == null) {
      setState(() => _err = 'Mã PIN phải là 4 số bất kỳ.');
      return;
    }

    setState(() {
      _loading = true;
      _err = null;
    });

    try {
      final fs = FirebaseFirestore.instance;
      String targetShopCode = '';
      bool isOwner = true;

      final subDocId = '${name.toUpperCase()}_$pin';
      final subSnap = await fs.collection('sub_devices').doc(subDocId).get();
      if (subSnap.exists && subSnap.data() != null) {
        final data = subSnap.data()!;
        targetShopCode = (data['shopCode'] ?? '').toString();
        isOwner = false;
      } else {
        targetShopCode = _makeShopCode(name, pin);
        await fs.collection('shops').doc(targetShopCode).set({
          'ownerName': name,
          'ownerPin': pin,
          'shopName': name,
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }

      final p = await SharedPreferences.getInstance();
      await p.setString('shop_code', targetShopCode);
      await p.setString('actor_name', name);
      await p.setString('actor_pin', pin);
      await p.setBool('is_owner', isOwner);

      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => VipPosShell(
            shopCode: targetShopCode,
            actorName: name,
            isOwner: isOwner,
          ),
        ),
      );
    } catch (e) {
      if (mounted) setState(() => _err = 'Lỗi kết nối: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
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
            const Icon(Icons.storefront, size: 64, color: Color(0xFFFF9800)),
            const SizedBox(height: 16),
            TextField(
              controller: _nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Tên đăng nhập',
                hintText: 'Nhập tên',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.person),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _pinCtrl,
              keyboardType: TextInputType.number,
              maxLength: 4,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'Mã PIN',
                hintText: 'Nhập 4 số bất kỳ',
                counterText: '',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.pin),
              ),
            ),
            if (_err != null) ...[
              const SizedBox(height: 8),
              Text(_err!,
                  style: const TextStyle(
                      color: Colors.red, fontWeight: FontWeight.w700)),
            ],
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF3E1800),
                  foregroundColor: Colors.white,
                ),
                onPressed: _loading ? null : _enter,
                child: _loading
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text('VÀO BÁN HÀNG',
                        style: TextStyle(fontWeight: FontWeight.w900)),
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Máy con: nhập đúng Tên máy con & PIN 4 số do máy chủ tạo để tự động đồng bộ.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: Colors.black54),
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
  final bool isOwner;
  const VipPosShell({
    super.key,
    required this.shopCode,
    required this.actorName,
    this.isOwner = true,
  });

  @override
  State<VipPosShell> createState() => _VipPosShellState();
}

class _VipPosShellState extends State<VipPosShell> {
  int _bottomTab = 0;
  int _homeMode = 0;
  String _zoneId = 'via_he';
  String _selectedGroup = 'TẤT CẢ';
  String _policy = 'Tại cửa hàng';
  String _paymentMethod = 'Tiền mặt';
  final DateTime _day = DateTime.now();
  int _billSeq = 21;
  int _poSeq = 3;

  final _counterCart = >[];
  final _counterHeldOrders = >[];
  String? _activeCounterHeldId;
  int _counterHeldSeq = 1;

  // Cấu hình VietQR (mặc định Tiền mặt, cho phép sửa STK/Chủ TK/Ngân hàng)
  String _bankBin = '970407';
  String _bankName = 'Ngân hàng TMCP Kỹ thương Việt Nam';
  String _bankAccount = '';
  String _bankOwner = '';
  String _selectedPaymentMethod = 'cash'; // 'cash' | 'transfer'
String _reportFilter = 'day'; // 'day' | 'week' | 'month' | 'year'

Card(
          child: ListTile(
            leading: const Icon(Icons.qr_code_2, color: Color(0xFF008A1E)),
            title: const Text('Cấu hình VietQR',
                style: TextStyle(fontWeight: FontWeight.w800)),
            subtitle: Text(
              _bankAccount.isEmpty
                  ? 'Chưa nhập STK / Chủ tài khoản'
                  : '$_bankName • $_bankAccount • $_bankOwner',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: _editBankConfigDialog,
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.print, color: Color(0xFF1E88E5)),
            title: const Text('Thiết lập in hóa đơn',
                style: TextStyle(fontWeight: FontWeight.w800)),
            subtitle: Text(
              '$_shopName • K$_printerPaperMm • ${_printerId.isEmpty ? 'Chưa có ID máy in' : _printerId}',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: _editPrintConfigDialog,
          ),
        ),
  
List> _filterOrdersByPeriod(List> orders) {
  final now = DateTime.now();
  return orders.where((o) {
    final raw = o['createdAt'];
    final dt = raw is DateTime
        ? raw
        : (raw is Timestamp ? raw.toDate() : DateTime.tryParse('$raw') ?? now);
    if (_reportFilter == 'day') {
      return dt.year == now.year && dt.month == now.month && dt.day == now.day;
    } else if (_reportFilter == 'week') {
      final startOfWeek = DateTime(now.year, now.month, now.day).subtract(Duration(days: now.weekday - 1));
      return dt.isAfter(startOfWeek.subtract(const Duration(seconds: 1)));
    } else if (_reportFilter == 'month') {
      return dt.year == now.year && dt.month == now.month;
    } else {
      return dt.year == now.year;
    }
  }).toList();
}
  
  // Cấu hình in hóa đơn (chỉ in khi bấm biểu tượng máy in)
  String _shopName = 'VIP COFFEE';
  String _shopAddress = 'Ấp Thắng Lợi, xã Vĩnh Tuy, An Giang';
  String _printerId = '';
  int _printerPaperMm = 58; // 58 hoặc 80

  void _syncShopConfigs(Map<String, dynamic>? shopData) {
    if (shopData == null) return;
    _bankBin = (shopData['bankBin'] ?? _bankBin).toString().trim();
    _bankName = (shopData['bankName'] ?? _bankName).toString().trim();
    _bankAccount = (shopData['bankAccount'] ?? _bankAccount).toString().trim();
    _bankOwner = (shopData['bankOwner'] ?? _bankOwner).toString().trim();

    _shopName = (shopData['shopName'] ?? _shopName).toString().trim();
    _shopAddress = (shopData['shopAddress'] ?? _shopAddress).toString().trim();
    _printerId = (shopData['printerId'] ?? _printerId).toString().trim();
    final paper = shopData['printerPaperMm'];
    if (paper is int && (paper == 58 || paper == 80)) {
      _printerPaperMm = paper;
    }
  }
  
  final _counterCart = >[];
  // Danh sách đơn chờ/đã lưu tại quầy: mỗi phần tử có {'id', 'label', 'note', 'items'}
  final _counterHeldOrders = >[];
  String? _activeCounterHeldId;
  int _counterHeldSeq = 1;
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
  CollectionReference get _subDevicesCol =>
      FirebaseFirestore.instance.collection('sub_devices');

  Future<void> _logAction(String action, String target, String detail) async {
    try {
      await _logsCol.add({
        'action': action,
        'actor': widget.actorName,
        'role': widget.isOwner ? 'MÁY CHỦ' : 'MÁY CON',
        'target': target,
        'detail': detail,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {}
  }

  Map<String, dynamic>? _asMap(Object? raw) {
    if (raw is Map<String, dynamic>) return raw;
    if (raw is Map) return Map<String, dynamic>.from(raw);
    return null;
  }

  List> _parseItems(Object? raw) {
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

  Future<void> _pickDishPhoto({
    required ImageSource source,
    required ValueChanged<String> onPicked,
  }) async {
    try {
      final picker = ImagePicker();
      final file = await picker.pickImage(
        source: source,
        maxWidth: 720,
        maxHeight: 720,
        imageQuality: 65,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      final dataUri = 'data:image/jpeg;base64,${base64Encode(bytes)}';
      onPicked(dataUri);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Lỗi chọn/chụp ảnh: $e')),
      );
    }
  }

  void _openSubDeviceDialog({String? docId, Map? existing}) {
    final nameCtrl =
        TextEditingController(text: existing?['name']?.toString() ?? '');
    final pinCtrl =
        TextEditingController(text: existing?['pin']?.toString() ?? '');
    final isEdit = docId != null && existing != null;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isEdit ? 'Sửa máy con' : 'Mở máy con đồng bộ'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Tên máy con',
                hintText: 'VD: TRONG MANH 2',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: pinCtrl,
              keyboardType: TextInputType.number,
              maxLength: 4,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'Mã PIN (4 số)',
                hintText: 'Nhập 4 số bất kỳ',
                counterText: '',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Hủy')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFF9800),
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              final n = nameCtrl.text.trim();
              final p = pinCtrl.text.trim();
              if (n.isEmpty || p.length != 4) return;
              final newDocId = '${n.toUpperCase()}_$p';

              await _subDevicesCol.doc(newDocId).set({
                'name': n,
                'pin': p,
                'shopCode': widget.shopCode,
                'createdBy': widget.actorName,
                'updatedAt': FieldValue.serverTimestamp(),
              }, SetOptions(merge: true));

              if (isEdit && docId != newDocId) {
                await _subDevicesCol.doc(docId).delete();
              }

              await _logAction(
                isEdit ? 'SỬA_MÁY_CON' : 'MỞ_MÁY_CON',
                n,
                isEdit
                    ? 'Đổi từ ${existing['name']} (PIN ${existing['pin']}) -> $n (PIN $p)'
                    : 'Tạo máy con "$n" (PIN: $p)',
              );
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: Text(isEdit ? 'Cập nhật' : 'Lưu & Mở'),
          ),
        ],
      ),
    );
  }

  Future<void> _importProductsFromExcel(
      List currentMenu, List currentGroups) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['xlsx'],
        withData: true,
      );
      if (result == null || result.files.isEmpty) return;

      final picked = result.files.single;
      final bytes = picked.bytes ??
          (picked.path != null ? await File(picked.path!).readAsBytes() : null);
      if (bytes == null) return;

      final excel = xls.Excel.decodeBytes(bytes);
      final sheetName = excel.tables.keys.first;
      final sheet = excel.tables[sheetName];
      if (sheet == null || sheet.rows.length < 2) {
        if (!mounted) return;
        messenger.showSnackBar(
          const SnackBar(content: Text('File Excel trống hoặc thiếu dữ liệu.')),
        );
        return;
      }

      final nextMenu = List>.from(
        currentMenu.map((e) => Map<String, dynamic>.from(e as Map)),
      );
      final nextGroups = List<String>.from(
        currentGroups.map((e) => e.toString()),
      );

      int added = 0;
      int updated = 0;

      for (int r = 1; r < sheet.rows.length; r++) {
        final row = sheet.rows[r];
        String cellStr(int idx) {
          if (idx >= row.length || row[idx]?.value == null) return '';
          return row[idx]!.value.toString().trim();
        }

        int cellInt(int idx) {
          final raw = cellStr(idx).replaceAll(RegExp(r'[^0-9]'), '');
          return int.tryParse(raw) ?? 0;
        }

        final name = cellStr(0);
        if (name.isEmpty) continue;

        final groupRaw = cellStr(1);
        final group = groupRaw.isEmpty ? 'COFFEE' : groupRaw.toUpperCase();
        final price = cellInt(2);
        final cost = cellInt(3);
        final importPrice = cellInt(4);
        final imageUrl = cellStr(5);
        final note = cellStr(6);

        if (!nextGroups.contains(group)) {
          nextGroups.add(group);
        }

        final existIdx = nextMenu.indexWhere(
          (e) =>
              (e['name'] ?? '').toString().toLowerCase() == name.toLowerCase(),
        );

        if (existIdx >= 0) {
          final old = nextMenu[existIdx];
          nextMenu[existIdx] = {
            ...old,
            'name': name,
            'group': group,
            'price': price > 0 ? price : (old['price'] ?? 0),
            'cost': cost > 0 ? cost : (old['cost'] ?? 0),
            'importPrice':
                importPrice > 0 ? importPrice : (old['importPrice'] ?? 0),
            'imageUrl': imageUrl.isNotEmpty ? imageUrl : (old['imageUrl'] ?? ''),
            'note': note.isNotEmpty ? note : (old['note'] ?? ''),
          };
          updated++;
        } else {
          nextMenu.add({
            'id': 'm_${DateTime.now().millisecondsSinceEpoch}_$r',
            'name': name,
            'group': group,
            'price': price,
            'cost': cost,
            'importPrice': importPrice,
            'imageUrl': imageUrl,
            'note': note,
          });
          added++;
        }
      }

      await _shopRef.set(
        {'menu': nextMenu, 'groups': nextGroups},
        SetOptions(merge: true),
      );
      await _logAction(
        'NHẬP_EXCEL',
        picked.name,
        'Thêm mới $added món, cập nhật $updated món',
      );

      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          content: Text('Đã nhập xong: thêm $added món, cập nhật $updated món.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text('Lỗi đọc file Excel: $e')),
      );
    }
  }

  Future<void> _exportAccountingExcel(
      List orders, List purchases, Map shopData) async {
    final messenger = ScaffoldMessenger.of(context);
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

        for (final it in items) {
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

      await _logAction('XUẤT_EXCEL', fileName, 'Xuất báo cáo $fileName');

      if (!mounted) return;
      await Share.shareXFiles(
        [XFile(file.path)],
        text: 'Báo cáo bán hàng $shopName ($dateStr)',
      );
    } catch (e) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(content: Text('Lỗi xuất Excel: $e')),
      );
    }
  }

  void _addItemToTable(String zoneId, int idx, Map item) async {
    final ref = _tablesCol.doc('${zoneId}_$idx');
    await FirebaseFirestore.instance.runTransaction((tx) async {
      final snap = await tx.get(ref);
      final data = _asMap(snap.data()) ?? {};
      final items = List>.from(_parseItems(data['items']));
      final i = items.indexWhere((e) => e['id'] == item['id']);
      if (i >= 0) {
        final cur = Map<String, dynamic>.from(items[i]);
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
    await _logAction('THÊM_MÓN', '${_unitTitle(zoneId)} $idx',
        'Thêm ${item['name']} vào ${_zoneTitle(zoneId)}');
  }

  void _removeOneFromTable(String zoneId, int idx, String id) async {
    final ref = _tablesCol.doc('${zoneId}_$idx');
    await FirebaseFirestore.instance.runTransaction((tx) async {
      final snap = await tx.get(ref);
      final items = List>.from(
          _parseItems(_asMap(snap.data())?['items']));
      final i = items.indexWhere((e) => e['id'] == id);
      if (i < 0) return;
      final cur = Map<String, dynamic>.from(items[i]);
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
    await _logAction('GIẢM_MÓN', '${_unitTitle(zoneId)} $idx', 'Giảm/xóa 1 món');
  }

  void _addCounterItem(Map item) {
    setState(() {
      final id = (item['id'] ?? '').toString();
      final idx = _counterCart.indexWhere((e) => (e['id'] ?? '').toString() == id);
      if (idx >= 0) {
        final cur = Map<String, dynamic>.from(_counterCart[idx]);
        cur['qty'] = ((cur['qty'] as int?) ?? 1) + 1;
        _counterCart[idx] = cur;
      } else {
        _counterCart.add({
          'id': item['id'],
          'name': item['name'],
          'group': item['group'] ?? 'COFFEE',
          'price': item['price'],
          'cost': item['cost'] ?? item['importPrice'] ?? 0,
          'qty': 1,
        });
      }
    });
    _logAction('THÊM_MÓN', 'Quầy', 'Chọn ${item['name']}');
  }

  void _changeCounterItemQty(String id, int delta) {
    setState(() {
      final idx = _counterCart.indexWhere((e) => (e['id'] ?? '').toString() == id);
      if (idx < 0) return;
      final cur = Map<String, dynamic>.from(_counterCart[idx]);
      final nextQty = ((cur['qty'] as int?) ?? 1) + delta;
      if (nextQty <= 0) {
        _counterCart.removeAt(idx);
      } else {
        cur['qty'] = nextQty;
        _counterCart[idx] = cur;
      }
    });
  }

  void _removeCounterItem(String id) {
    setState(() {
      _counterCart.removeWhere((e) => (e['id'] ?? '').toString() == id);
    });
  }

  Widget _qtyStepper({
    required int qty,
    required VoidCallback onMinus,
    required VoidCallback onPlus,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFF6F6F8),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            onTap: onMinus,
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Icon(Icons.remove, size: 18, color: Color(0xFFE53935)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Text(
              '$qty',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
            ),
          ),
          InkWell(
            onTap: onPlus,
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Icon(Icons.add, size: 18, color: Color(0xFF008A1E)),
            ),
          ),
        ],
      ),
    );
  }
  
  void _checkoutTable({
    required String zoneId,
    required int idx,
    required List> items,
    required Map shopData,
  }) async {
    if (items.isEmpty) return;
    _billSeq += 1;
    final code = 'BH${_billSeq.toString().padLeft(5, '0')}';
    int total = 0;
    int totalCost = 0;
    for (final m in items) {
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
    });
    await _logAction('THANH_TOÁN', '${_unitTitle(zoneId)} $idx',
        '$code - ${_vnd(total)} ($_paymentMethod)');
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
    required List> items,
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
    required List> items,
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
    final parsed = >[];
    for (final raw in items) {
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
                                  child: Text('${row['name']}',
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
                          _logAction('IN_LẠI', cleanCode,
                              'In lại hóa đơn $cleanCode (${_vnd(total)})');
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
            for (final m in items) {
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
                      tableDoc.set(
                          {'guests': nextGuests}, SetOptions(merge: true));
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
                              final m = items[i];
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
                                _logAction('IN_TẠM_TÍNH', tableLabel,
                                    'In tạm tính $billCode (${_vnd(subtotal)})');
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
                                      'updatedAt': FieldValue.serverTimestamp(),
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

SingleChildScrollView(
  scrollDirection: Axis.horizontal,
  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
  child: Row(
    children: [
      for (final item in const [
        ['day', 'Ngày'],
        ['week', 'Tuần'],
        ['month', 'Tháng'],
        ['year', 'Năm'],
      ])
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: ChoiceChip(
            label: Text(item[1]),
            selected: _reportFilter == item[0],
            onSelected: (_) => setState(() => _reportFilter = item[0]),
          ),
        ),
    ],
  ),
),
Widget _buildAreaFilterBar(
      List<String> areas, String selected, ValueChanged<String> onPick) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: Row(
        children: areas.map((area) {
          final active = area == selected;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(area),
              selected: active,
              onSelected: (_) => onPick(area),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildCounterBottomBar() {
    return SafeArea(
      top: false,
      bottom: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _openCounterOrderSummaryScreen,
                icon: const Icon(Icons.receipt_long, size: 18),
                label: const Text('Xem đơn',
                    maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: ElevatedButton.icon(
                onPressed: _saveCounterHeldOrder,
                icon: const Icon(Icons.save_alt, size: 18),
                label: const Text('Lưu',
                    maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
            ),
          ],
        ),
      ),
    );
  }

Future<void> _editBankConfigDialog() async {
  final bankCtrl = TextEditingController(text: _bankName);
  final binCtrl = TextEditingController(text: _bankBin);
  final accCtrl = TextEditingController(text: _bankAccount);
  final ownerCtrl = TextEditingController(text: _bankOwner);

  final saved = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Cấu hình VietQR'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: bankCtrl, decoration: const InputDecoration(labelText: 'Tên ngân hàng')),
            TextField(controller: binCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Mã BIN')),
            TextField(controller: accCtrl, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Số tài khoản (STK)')),
            TextField(
              controller: ownerCtrl,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(labelText: 'Tên chủ tài khoản'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
        ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Lưu')),
      ],
    ),
  );

  if (saved != true) return;
  setState(() {
    _bankName = bankCtrl.text.trim();
    _bankBin = binCtrl.text.trim().isEmpty ? '970407' : binCtrl.text.trim();
    _bankAccount = accCtrl.text.trim();
    _bankOwner = ownerCtrl.text.trim().toUpperCase();
  });
  await _saveShopBankConfigToCloud(
    bankBin: _bankBin,
    bankName: _bankName,
    bankAccount: _bankAccount,
    bankOwner: _bankOwner,
  );
}

Future<void> _openVietQrDialog({required String orderCode, required int amount}) async {
  if (_bankAccount.isEmpty || _bankOwner.isEmpty) {
    final ok = await _editBankConfigDialog();
    if (!ok && (_bankAccount.isEmpty || _bankOwner.isEmpty)) return;
  }
  final content = 'Thanh toán Hđ $orderCode';
  final qrUrl =
      'https://img.vietqr.io/image/$_bankBin-$_bankAccount-compact2.png'
      '?amount=$amount&addInfo=${Uri.encodeComponent(content)}'
      '&accountName=${Uri.encodeComponent(_bankOwner)}';

  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('VietQR • $orderCode'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.network(qrUrl, height: 220, fit: BoxFit.contain),
            const SizedBox(height: 8),
            Text('Số tiền: ${_formatMoney(amount)}đ'),
            Text('Nội dung: $content'),
            Text('Ngân hàng: $_bankName'),
            Text('STK: $_bankAccount'),
            Text('Chủ TK: $_bankOwner'),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () async {
            Navigator.pop(ctx);
            await _editBankConfigDialog();
          },
          child: const Text('Sửa STK'),
        ),
        ElevatedButton(onPressed: () => Navigator.pop(ctx), child: const Text('Xong')),
      ],
    ),
  );
}

Future<void> _printReceiptManual({
  required String orderCode,
  required String paymentLabel,
  required List> items,
  required int totalAmount,
}) async {
  final id = _printerId.trim();
  if (id.isEmpty) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Chưa nhập ID máy in trong Thiết lập > In hóa đơn.')),
    );
    return;
  }
  final lines = <String>[
    _shopName,
    if (_shopAddress.isNotEmpty) _shopAddress,
    'HD: $orderCode | K$_printerPaperMm | $paymentLabel',
    '--------------------------------',
    for (final it in items)
      '${it['name']} x${it['qty'] ?? 1} = ${_formatMoney(((it['price'] as num?)?.toInt() ?? 0) * ((it['qty'] as num?)?.toInt() ?? 1))}d',
    '--------------------------------',
    'TONG: ${_formatMoney(totalAmount)}d',
  ];
  final isTcp = RegExp(r'^\d{1,3}(\.\d{1,3}){3}:\d+$').hasMatch(id);
  if (isTcp) {
    final parts = id.split(':');
    final socket = await Socket.connect(parts[0], int.parse(parts[1]), timeout: const Duration(seconds: 4));
    socket.write('${lines.join('\n')}\n\n\n');
    await socket.flush();
    await socket.close();
  } else {
    await _dispatchNativePrinter(mode: 'id', printerId: id, lines: lines);
  }
  if (!mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text('Đã in hóa đơn $orderCode qua máy in $id.')),
  );
}
  
Future<void> _editPrintConfigDialog() async {
  final nameCtrl = TextEditingController(text: _shopName);
  final addrCtrl = TextEditingController(text: _shopAddress);
  final printerCtrl = TextEditingController(text: _printerId);
  int paperMm = _printerPaperMm;

  final saved = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setLocal) => AlertDialog(
        title: const Text('Thiết lập in hóa đơn'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Tên cửa hàng')),
              TextField(controller: addrCtrl, decoration: const InputDecoration(labelText: 'Địa chỉ quán')),
              TextField(
                controller: printerCtrl,
                decoration: const InputDecoration(
                  labelText: 'ID máy in (MAC / IP:Port / ID)',
                  hintText: 'VD: 192.168.1.200:9100',
                ),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<int>(
                value: paperMm,
                decoration: const InputDecoration(labelText: 'Khổ giấy'),
                items: const [
                  DropdownMenuItem(value: 58, child: Text('K58 (58mm)')),
                  DropdownMenuItem(value: 80, child: Text('K80 (80mm)')),
                ],
                onChanged: (v) => setLocal(() => paperMm = v ?? 58),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Lưu')),
        ],
      ),
    ),
  );

  if (saved != true) return;
  setState(() {
    _shopName = nameCtrl.text.trim().isEmpty ? 'VIP COFFEE' : nameCtrl.text.trim();
    _shopAddress = addrCtrl.text.trim();
    _printerId = printerCtrl.text.trim();
    _printerPaperMm = paperMm;
  });
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString('print_shop_name', _shopName);
  await prefs.setString('print_shop_address', _shopAddress);
  await prefs.setString('print_printer_id', _printerId);
  await prefs.setInt('print_printer_paper_mm', _printerPaperMm);
  await _saveShopPrintConfigToCloud(
    shopName: _shopName,
    shopAddress: _shopAddress,
    printerId: _printerId,
    printerPaperMm: _printerPaperMm,
    autoPrintReceipt: false,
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
              final qtyMap = <Object?, int>{};
              for (final m in items) {
                final k = (m['qty'] as int?) ?? 1;
                final p = (m['price'] as int?) ?? 0;
                totalQty += k;
                subtotal += p * k;
                qtyMap[m['id']] = (qtyMap[m['id']] ?? 0) + k;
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
                                  SnackBar(
                                      content: Text('Chính sách: $policy')),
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
                                final qty = qtyMap[id] ?? 0;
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
                                              _buildDishImage(img),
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
                                  _logAction('IN_TẠM_TÍNH', tableLabel,
                                      'In tạm tính $billCode (${_vnd(subtotal)})');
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
    String imgVal = existing?['imageUrl']?.toString() ?? '';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => Padding(
          padding: EdgeInsets.fromLTRB(
              16, 16, 16, MediaQuery.of(ctx).viewInsets.bottom + 20),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(existing == null ? 'Thêm sản phẩm' : 'Sửa sản phẩm',
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.w900)),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: SizedBox(
                    height: 120,
                    width: double.infinity,
                    child: _buildDishImage(imgVal, iconSize: 44),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.camera_alt),
                        label: const Text('Chụp trực tiếp'),
                        onPressed: () => _pickDishPhoto(
                          source: ImageSource.camera,
                          onPicked: (uri) => setLocal(() => imgVal = uri),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        icon: const Icon(Icons.photo_library),
                        label: const Text('Chọn ảnh / File'),
                        onPressed: () => _pickDishPhoto(
                          source: ImageSource.gallery,
                          onPicked: (uri) => setLocal(() => imgVal = uri),
                        ),
                      ),
                    ),
                  ],
                ),
                if (imgVal.isNotEmpty)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      icon: const Icon(Icons.delete_outline,
                          color: Colors.red, size: 18),
                      label: const Text('Xóa ảnh',
                          style: TextStyle(color: Colors.red)),
                      onPressed: () => setLocal(() => imgVal = ''),
                    ),
                  ),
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
                    onPressed: () async {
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
                        'imageUrl': imgVal.trim(),
                      };
                      final next = List>.from(menu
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
                      await _shopRef.set({'menu': next, 'groups': nextG},
                          SetOptions(merge: true));
                      await _logAction(existing == null ? 'THÊM_SP' : 'SỬA_SP',
                          name, 'Giá bán: ${_vnd(rec['price'] as int)}');
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                    child: const Text('CẬP NHẬT'),
                  ),
                ),
              ],
            ),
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
            onPressed: () async {
              _poSeq += 1;
              final po = 'PN${_poSeq.toString().padLeft(5, '0')}';
              final total = int.tryParse(amtCtrl.text.trim()) ?? 0;
              await _purchasesCol.add({
                'poCode': po,
                'supplier': supCtrl.text.trim(),
                'itemName': itemCtrl.text.trim(),
                'total': total,
                'status': 'Đã nhập',
                'createdBy': widget.actorName,
                'createdAt': FieldValue.serverTimestamp(),
              });
              await _logAction('NHẬP_KHO', po,
                  '${supCtrl.text.trim()} - ${itemCtrl.text.trim()} (${_vnd(total)})');
              if (ctx.mounted) Navigator.pop(ctx);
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
            final dayOrders = >[];
            int netSales = 0;
            final revMap = <String, int>{};
            final costMap = <String, int>{};
            final qtyMap = <String, int>{};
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
                  revMap[name] = (revMap[name] ?? 0) + p * q;
                  costMap[name] = (costMap[name] ?? 0) + c * q;
                  qtyMap[name] = (qtyMap[name] ?? 0) + q;
                }
              }
            }
            final itemStats = [
              for (final e in revMap.entries)
                {
                  'name': e.key,
                  'qty': qtyMap[e.key] ?? 0,
                  'revenue': e.value,
                  'cost': costMap[e.key] ?? 0,
                }
            ]..sort((a, b) => ((b['revenue'] as int?) ?? 0)
                .compareTo((a['revenue'] as int?) ?? 0));

            return StreamBuilder<QuerySnapshot>(
              stream: _purchasesCol
                  .orderBy('createdAt', descending: true)
                  .limit(200)
                  .snapshots(),
              builder: (context, purSnap) {
                final dayPurchases = >[];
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
                    body = _hubView(dayOrders, dayPurchases, shopData);
                  } else if (_homeMode == 1) {
                    body = _greenTablesView(counts, menu, groups, shopData);
                  } else {
                    body = _counterView(menu, groups, shopData);
                  }
                } else if (_bottomTab == 1) {
                  body = _reportPieView(
                      netSales, totalImport, itemStats, dayPurchases);
                } else if (_bottomTab == 2) {
                  body = _historyView();
                } else if (_bottomTab == 3) {
                  body = _guideImageView();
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
                        Text(
                            _bottomTab == 3
                                ? 'LIÊN HỆ QC: 0819914199'
                                : 'Bán Hàng • UỐNG',
                            style: const TextStyle(
                                fontWeight: FontWeight.w900, fontSize: 16)),
                        Text(
                            '${widget.actorName} (${widget.isOwner ? 'MÁY CHỦ' : 'MÁY CON'})',
                            style: const TextStyle(fontSize: 12)),
                      ],
                    ),
                    actions: [
                      PopupMenuButton<String>(
                        tooltip: 'Tài khoản',
                        icon: const CircleAvatar(
                          radius: 15,
                          backgroundColor: Colors.white24,
                          child: Icon(
                            Icons.person,
                            color: Color(0xFFEEEEEE),
                            size: 20,
                          ),
                        ),
                        onSelected: (value) async {
                          if (value == 'sub_device') {
                            if (!widget.isOwner) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Chỉ MÁY CHỦ mới có quyền mở máy con.',
                                  ),
                                ),
                              );
                              return;
                            }
                            _openSubDeviceDialog();
                          } else if (value == 'logout') {
                            final p = await SharedPreferences.getInstance();
                            await p.remove('actor_pin');
                            await p.remove('shop_code');
                            if (!mounted) return;
                            Navigator.pushReplacement(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const GateScreen(),
                              ),
                            );
                          }
                        },
                        itemBuilder: (ctx) => const [
                          PopupMenuItem(
                            value: 'sub_device',
                            child: Row(
                              children: [
                                Icon(Icons.devices, color: Color(0xFF1E88E5)),
                                SizedBox(width: 10),
                                Text('Mở máy con'),
                              ],
                            ),
                          ),
                          PopupMenuItem(
                            value: 'logout',
                            child: Row(
                              children: [
                                Icon(Icons.logout, color: Colors.red),
                                SizedBox(width: 10),
                                Text('Đăng xuất'),
                              ],
                            ),
                          ),
                        ],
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
  type: BottomNavigationBarType.fixed,
  currentIndex: _tabIndex,
  onTap: (i) => setState(() => _tabIndex = i),
  items: const [
    BottomNavigationBarItem(icon: Icon(Icons.home), label: 'Trang chủ'),
    BottomNavigationBarItem(icon: Icon(Icons.bar_chart), label: 'Báo cáo'),
    BottomNavigationBarItem(icon: Icon(Icons.menu_book), label: 'Hướng dẫn'),
    BottomNavigationBarItem(icon: Icon(Icons.settings), label: 'Thiết lập'),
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

  Widget _buildCurrentTab() {
  switch (_tabIndex) {
    case 0:
      return _homeView();      // Trang chủ (giữ nguyên tên hàm hiện có của anh)
    case 1:
      return _reportView();    // Báo cáo
    case 2:
      return _guideView();     // Hướng dẫn
    case 3:
      return _settingsView();  // Thiết lập
    default:
      return _homeView();
  }
}

  Widget _guideImageView() {
    final steps = [
      {
        'num': '1',
        'title': 'Đăng nhập & Menu tài khoản (Góc phải trên)',
        'icon': Icons.person_outline,
        'color': const Color(0xFFFF9800),
        'diagram': ['Bấm biểu tượng người xám', '→', 'Mở máy con / Đăng xuất'],
      },
      {
        'num': '2',
        'title': 'Gọi món & Xem đơn trực tiếp (+/-)',
        'icon': Icons.local_cafe,
        'color': const Color(0xFF008A1E),
        'diagram': ['Tại bàn / Tại quầy', '→', 'Xem đơn', '→', 'Bấm + / - sửa món'],
      },
      {
        'num': '3',
        'title': 'Thẻ chờ & Lưu đơn tại quầy',
        'icon': Icons.receipt_long,
        'color': const Color(0xFF1E88E5),
        'diagram': ['Lưu tạm đơn quầy', '→', 'Mở lại đơn chờ', '→', 'Thanh toán'],
      },
      {
        'num': '4',
        'title': 'Xuất Báo cáo Excel & Kiểm tra Lịch sử',
        'icon': Icons.table_view,
        'color': const Color(0xFF8E24AA),
        'diagram': ['Xuất Excel', '→', 'Gửi / Lưu file', '→', 'Xem Lịch sử'],
      },
    ];

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFFFF3E0),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFFF9800)),
          ),
          child: const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.phone_in_talk, color: Color(0xFFE65100)),
              SizedBox(width: 8),
              Text('LIÊN HỆ QC: 0819914199',
                  style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                      color: Color(0xFFE65100))),
            ],
          ),
        ),
        const SizedBox(height: 12),
        for (final st in steps) ...[
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  color: st['color'] as Color,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 14,
                        backgroundColor: Colors.white,
                        child: Text('${st['num']}',
                            style: TextStyle(
                                color: st['color'] as Color,
                                fontWeight: FontWeight.w900)),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text('${st['title']}',
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                fontWeight: FontWeight.w800)),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    children: [
                      Icon(st['icon'] as IconData,
                          size: 64, color: st['color'] as Color),
                      const SizedBox(height: 12),
                      Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final part in (st['diagram'] as List<String>))
                            part == '→'
                                ? const Icon(Icons.arrow_forward,
                                    size: 18, color: Colors.black45)
                                : Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: Colors.grey.shade100,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                          color: Colors.grey.shade300),
                                    ),
                                    child: Text(part,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w700)),
                                  ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }

  Widget _hubView(List orders, List purchases, Map shopData) {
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
          _hubBtn(Icons.history, 'Lịch sử', const Color(0xFF757575),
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
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    ActionChip(
                      avatar: const Icon(Icons.confirmation_number_outlined, size: 16),
                      label: Text(
                        'Thẻ chờ (${_counterHeldOrders.length})',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      onPressed: _openCounterHeldOrdersSheet,
                    ),
                    const SizedBox(width: 10),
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
                          ((e['price'] as int?) ?? 0) *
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
            s + ((e['price'] as int?) ?? 0) * ((e['qty'] as int?) ?? 1));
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
                      onTap: () {
                        setState(() => _counterCart.add({
                              'id': m['id'],
                              'name': m['name'],
                              'price': m['price'],
                              'cost': m['cost'] ?? m['importPrice'] ?? 0,
                              'qty': 1,
                            }));
                        _logAction('THÊM_MÓN', 'Quầy', 'Chọn ${m['name']}');
                      },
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
                            Expanded(child: _buildDishImage(img)),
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
                        final items =
                            List>.from(_counterCart);
                        int totalCost = 0;
                        for (final it in items) {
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
                        await _logAction(
                            'THANH_TOÁN', 'Quầy', '$code - ${_vnd(sum)}');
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

  Widget _settingsView(
      List menu, List groups, Map shopData, Map<String, int> counts) {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        StreamBuilder<QuerySnapshot>(
          stream: _subDevicesCol
              .where('shopCode', isEqualTo: widget.shopCode)
              .snapshots(),
          builder: (_, snap) {
            final docs = snap.data?.docs ?? const [];
            return Column(
              children: [
                for (final d in docs)
                  Builder(builder: (_) {
                    final m = _asMap(d.data()) ?? {};
                    return Card(
                      child: ListTile(
                        dense: true,
                        leading: const Icon(Icons.phone_android,
                            color: Color(0xFF008A1E)),
                        title: Text('${m['name']}'),
                        subtitle: Text('PIN: ${m['pin']}'),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.edit,
                                  color: Color(0xFF1E88E5)),
                              onPressed: () => _openSubDeviceDialog(
                                docId: d.id,
                                existing: m,
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline,
                                  color: Colors.red),
                              onPressed: () async {
                                await d.reference.delete();
                                await _logAction(
                                  'XÓA_MÁY_CON',
                                  '${m['name']}',
                                  'Đã xóa máy con ${m['name']}',
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
              ],
            );
          },
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.add_circle, color: Color(0xFFFF9800)),
            title: const Text('Thêm sản phẩm (chụp/chọn ảnh, giá, ghi chú)'),
            onTap: () => _openProductSheet(menu, groups, null),
          ),
        ),
        Card(
          color: const Color(0xFFE8F5E9),
          child: ListTile(
            leading: const Icon(Icons.upload_file, color: Color(0xFF2E7D32)),
            title: const Text(
              'Nhập sản phẩm / nhóm từ Excel (.xlsx)',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
            subtitle: const Text(
                'Cột: Tên món | Nhóm | Giá bán | Giá vốn | Giá nhập | Link ảnh | Ghi chú'),
            onTap: () => _importProductsFromExcel(menu, groups),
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
        Card(
          child: ListTile(
            leading: const Icon(Icons.logout, color: Colors.red),
            title: const Text('Đăng xuất / Đổi máy'),
            onTap: () async {
              final p = await SharedPreferences.getInstance();
              await p.remove('actor_pin');
              await p.remove('shop_code');
              if (!mounted) return;
              Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (_) => const GateScreen()),
              );
            },
          ),
        ),
        for (final raw in menu) ...[
          Builder(builder: (_) {
            final m = raw as Map;
            final img = (m['imageUrl'] ?? '').toString();
            return Card(
              child: ListTile(
                leading: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: SizedBox(
                    width: 44,
                    height: 44,
                    child: _buildDishImage(img, iconSize: 24),
                  ),
                ),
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
// Hàm gom nhóm Tháng / Quý / Năm để ghi lên đầu sheet Excel
Map<String, Map<String, num>> _buildSummaryByPeriod(
  List> orders,
  String mode, // 'month' | 'quarter' | 'year'
) {
  final map = <String, Map<String, num>>{};
  for (final o in orders) {
    final raw = o['createdAt'];
    final dt = raw is DateTime
        ? raw
        : (raw is Timestamp ? raw.toDate() : DateTime.tryParse('$raw') ?? DateTime.now());
    final key = mode == 'year'
        ? 'Năm ${dt.year}'
        : mode == 'quarter'
            ? 'Q${((dt.month - 1) ~/ 3) + 1}/${dt.year}'
            : 'T${dt.month.toString().padLeft(2, '0')}/${dt.year}';
    final rev = (o['total'] as num?) ?? 0;
    final cost = (o['cost'] as num?) ?? 0;
    final entry = map.putIfAbsent(key, () => {'count': 0, 'rev': 0, 'cost': 0, 'profit': 0});
    entry['count'] = entry['count']! + 1;
    entry['rev'] = entry['rev']! + rev;
    entry['cost'] = entry['cost']! + cost;
    entry['profit'] = entry['profit']! + (rev - cost);
  }
  return map;
}

// Chèn ngay trước vòng lặp ghi từng đơn chi tiết vào sheet:
void _appendSummaryRows(Sheet sheet, List> orders) {
  sheet.appendRow(['BẢNG TÓM TẮT THÁNG / QUÝ / NĂM']);
  sheet.appendRow(['Kỳ', 'Số đơn', 'Doanh thu', 'Giá vốn', 'Lợi nhuận']);
  for (final mode in const ['month', 'quarter', 'year']) {
    final summary = _buildSummaryByPeriod(orders, mode);
    summary.forEach((k, v) {
      sheet.appendRow([k, v['count'], v['rev'], v['cost'], v['profit']]);
    });
  }
  sheet.appendRow([]); // Dòng trống ngăn cách
  sheet.appendRow(['CHI TIẾT HÓA ĐƠN']);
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
