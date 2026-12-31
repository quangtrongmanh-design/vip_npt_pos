import 'pos_guards.dart';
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
    final clean =
        name.trim().toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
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
          'shopName': 'VIP COFFEE',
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
  // 0: Trang chủ, 1: Báo cáo, 2: Hướng dẫn, 3: Thiết lập
  int _bottomTab = 0;
  int _homeMode = 0; // 0: Hub, 1: Tại bàn, 2: Tại quầy
  String _zoneId = 'via_he';
  String _selectedGroup = 'TẤT CẢ';
  String _policy = 'Tại cửa hàng';
  String _paymentMethod = 'Tiền mặt';
  final DateTime _day = DateTime.now();
  int _billSeq = 21;
  int _poSeq = 3;

  final List<int> _tabHistory = <int>[0];

  int _counterQtyOf(String itemId) {
    final idx =
        _counterCart.indexWhere((e) => (e['id'] ?? '').toString() == itemId);
    if (idx < 0) return 0;
    return (_counterCart[idx]['qty'] as int?) ?? 0;
  }

  DeviceRole _deviceRole = DeviceRole.host;
  String _deviceId = 'vip_host_01';
  final List<AuditLogEntry> _auditLogs = [];

  void _selectTab(int index) {
    setState(() {
      if (index == 0) _homeMode = 0;
      if (index != _bottomTab) {
        _bottomTab = index;
        if (_tabHistory.isEmpty || _tabHistory.last != index) {
          _tabHistory.add(index);
        }
      }
    });
  }

  void _recordAudit(String action, String targetId) {
    final roleLabel = _deviceRole == DeviceRole.host ? 'HOST' : 'CLIENT';
    _auditLogs.insert(
      0,
      AuditLogEntry(
        actorRole: roleLabel,
        deviceId: _deviceId,
        action: action,
        targetId: targetId,
        timestamp: DateTime.now(),
      ),
    );
  }

  bool _ensureHostPermission(
    BuildContext context,
    String actionLabel, {
    bool isCatalogAction = false,
  }) {
    final allowed = isCatalogAction
        ? StaffPermission.canManageCatalog(_deviceRole)
        : StaffPermission.canManageClients(_deviceRole);
    if (allowed) return true;

    _recordAudit('BLOCKED_$actionLabel', _deviceId);
    if (context.mounted) {
      final messenger = ScaffoldMessenger.of(context);
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(
          content: Text('Chỉ máy chủ (HOST) mới được $actionLabel.'),
        ),
      );
    }
    return false;
  }

  void _demoClientAction(String actionName, String clientId) {
    if (!_ensureHostPermission(context, actionName)) return;
    _recordAudit('CLIENT_$actionName', clientId);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Đã thực hiện $actionName cho $clientId')),
    );
  }

  bool _deleteCategorySafe({
    required String categoryId,
    required List<dynamic> categories,
    required List<dynamic> products,
    String fallbackCategoryId = 'other',
    bool archiveOnly = false,
  }) {
    if (!_ensureHostPermission(context, 'xóa nhóm', isCatalogAction: true)) {
      return false;
    }

    final hasProducts = products.any(
      (p) => (p['categoryId'] ?? '').toString() == categoryId,
    );

    if (hasProducts && !archiveOnly) {
      for (final p in products) {
        if ((p['categoryId'] ?? '').toString() == categoryId) {
          p['categoryId'] = fallbackCategoryId;
        }
      }
      _recordAudit(
        'REASSIGN_CATEGORY_PRODUCTS',
        '$categoryId->$fallbackCategoryId',
      );
    }

    final idx = categories.indexWhere(
      (c) => (c['id'] ?? '').toString() == categoryId,
    );
    if (idx >= 0) {
      if (archiveOnly) {
        categories[idx]['isArchived'] = true;
        categories[idx]['isActive'] = false;
        _recordAudit('ARCHIVE_CATEGORY', categoryId);
      } else {
        categories.removeAt(idx);
        _recordAudit('DELETE_CATEGORY', categoryId);
      }
    }
    return true;
  }

  bool _deactivateOrDeleteProductSafe({
    required String productId,
    required List<dynamic> products,
    required bool hasTransactions,
    bool forceHardDelete = false,
  }) {
    if (!_ensureHostPermission(
      context,
      'xóa sản phẩm',
      isCatalogAction: true,
    )) {
      return false;
    }

    final idx = products.indexWhere(
      (p) => (p['id'] ?? '').toString() == productId,
    );
    if (idx < 0) return false;

    final canHardDelete =
        forceHardDelete && StaffPermission.canDeleteHardProduct(hasTransactions);

    if (canHardDelete) {
      products.removeAt(idx);
      _recordAudit('DELETE_PRODUCT_HARD', productId);
    } else {
      products[idx]['isActive'] = false;
      _recordAudit('DEACTIVATE_PRODUCT', productId);
    }
    return true;
  }

  void _handleBackAction(BuildContext context) {
    final nav = Navigator.of(context);
    if (nav.canPop()) {
      nav.pop();
      return;
    }
    if (_tabHistory.length > 1) {
      _tabHistory.removeLast();
      final prevTab = _tabHistory.last;
      setState(() {
        _bottomTab = prevTab;
        if (prevTab == 0) _homeMode = 0;
      });
      return;
    }
    if (_bottomTab != 0) {
      setState(() {
        _bottomTab = 0;
        _homeMode = 0;
        _tabHistory
          ..clear()
          ..add(0);
      });
    }
  }

  String _fmtShortDate(DateTime d) {
    final dd = d.day.toString().padLeft(2, '0');
    final mm = d.month.toString().padLeft(2, '0');
    return '$dd/$mm/${d.year}';
  }

  Widget? _buildHeaderBackButton(BuildContext context,
    {bool isSubRoute = false}) {
  final canPopRoute = isSubRoute || Navigator.of(context).canPop();
  final hasTabHistory = _tabHistory.length > 1 || _bottomTab != 0;
  if (!canPopRoute && !hasTabHistory) return null;

  return IconButton(
    icon: const Icon(Icons.arrow_back, color: Colors.white),
    tooltip: 'Quay lại',
    onPressed: () => _handleBackAction(context),
  );
}
  final _counterCart = >[];
  final _counterHeldOrders = >[];
  String? _activeCounterHeldId;
  int _counterHeldSeq = 1;

  String _reportFilter = 'day'; // 'day' | 'week' | 'month' | 'year'

  // Cấu hình VietQR
  String _bankBin = '970407';
  String _bankName = 'Ngân hàng TMCP Kỹ thương Việt Nam';
  String _bankAccount = '';
  String _bankOwner = '';

  // Cấu hình in hóa đơn (chỉ in khi bấm biểu tượng máy in)
  String _shopName = 'VIP COFFEE';
  String _shopAddress = 'Ấp Thắng Lợi, xã Vĩnh Tuy, An Giang';
  String _shopPhone = '081 9914199';
  String _printerId = '';
  int _printerPaperMm = 58; // 58 hoặc 80

  BannerAd? _bannerAd;
  bool _bannerLoaded = false;

  final List<String> _defaultGroups = [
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

  final List<dynamic> _defaultMenu = [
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
    _loadLocalConfigs();
    _loadBanner();
  }

  Future<void> _loadLocalConfigs() async {
    final p = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _bankBin = p.getString('bank_bin') ?? _bankBin;
      _bankName = p.getString('bank_name') ?? _bankName;
      _bankAccount = p.getString('bank_account') ?? _bankAccount;
      _bankOwner = p.getString('bank_owner') ?? _bankOwner;
      _shopName = p.getString('print_shop_name') ?? _shopName;
      _shopAddress = p.getString('print_shop_address') ?? _shopAddress;
      _printerId = p.getString('print_printer_id') ?? _printerId;
      final paper = p.getInt('print_printer_paper_mm');
      if (paper == 58 || paper == 80) _printerPaperMm = paper!;
    });
  }

  void _syncShopConfigs(Map<String, dynamic> shopData) {
    if (shopData.isEmpty) return;
    _bankBin = (shopData['bankBin'] ?? _bankBin).toString().trim();
    _bankName = (shopData['bankName'] ?? _bankName).toString().trim();
    _bankAccount = (shopData['bankAccount'] ?? _bankAccount).toString().trim();
    _bankOwner = (shopData['bankOwner'] ?? _bankOwner).toString().trim();
    _shopName = (shopData['shopName'] ?? _shopName).toString().trim();
    _shopAddress = (shopData['shopAddress'] ?? _shopAddress).toString().trim();
    _shopPhone = (shopData['shopPhone'] ?? _shopPhone).toString().trim();
    _printerId = (shopData['printerId'] ?? _printerId).toString().trim();
    final paper = shopData['printerPaperMm'];
    if (paper is int && (paper == 58 || paper == 80)) {
      _printerPaperMm = paper;
    }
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

  List<Map<String, dynamic>>_parseItems(Object? raw) {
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

  String _safeBillCode(Map<String, dynamic> o) {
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

  List<dynamic> _filterOrdersByPeriod(
      List<dynamic> orders) {
    final now = DateTime.now();
    return orders.where((o) {
      final raw = o['createdAt'];
      final dt = raw is DateTime
          ? raw
          : (raw is Timestamp
              ? raw.toDate()
              : DateTime.tryParse('$raw') ?? now);
      if (_reportFilter == 'day') {
        return dt.year == now.year && dt.month == now.month && dt.day == now.day;
      } else if (_reportFilter == 'week') {
        final startOfWeek = DateTime(now.year, now.month, now.day)
            .subtract(Duration(days: now.weekday - 1));
        return dt.isAfter(startOfWeek.subtract(const Duration(seconds: 1)));
      } else if (_reportFilter == 'month') {
        return dt.year == now.year && dt.month == now.month;
      } else {
        return dt.year == now.year;
      }
    }).toList();
  }

  Map<String, Map<String, num>> _buildSummaryByPeriod(
    List<dynamic> orders,
    String mode,
  ) {
    final map = <String, Map<String, num>>{};
    for (final o in orders) {
      final raw = o['createdAt'];
      final dt = raw is DateTime
          ? raw
          : (raw is Timestamp
              ? raw.toDate()
              : DateTime.tryParse('$raw') ?? DateTime.now());
      final key = mode == 'year'
          ? 'Năm ${dt.year}'
          : mode == 'quarter'
              ? 'Q${((dt.month - 1) ~/ 3) + 1}/${dt.year}'
              : 'T${dt.month.toString().padLeft(2, '0')}/${dt.year}';
      final rev = (o['total'] as num?) ?? 0;
      final cost = (o['totalCost'] as num?) ?? (o['cost'] as num?) ?? 0;
      final entry = map.putIfAbsent(
          key, () => {'count': 0, 'rev': 0, 'cost': 0, 'profit': 0});
      entry['count'] = entry['count']! + 1;
      entry['rev'] = entry['rev']! + rev;
      entry['cost'] = entry['cost']! + cost;
      entry['profit'] = entry['profit']! + (rev - cost);
    }
    return map;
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

  void _openSubDeviceDialog({String? docId, Map<String, dynamic>? existing}) {
    final isEdit = docId != null && existing != null;
    if (!_ensureHostPermission(
      context,
      isEdit ? 'sửa máy con' : 'mở máy con',
    )) {
      return;
    }

    final nameCtrl =
        TextEditingController(text: existing?['name']?.toString() ?? '');
    final pinCtrl =
        TextEditingController(text: existing?['pin']?.toString() ?? '');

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
              TextField(
                  controller: bankCtrl,
                  decoration:
                      const InputDecoration(labelText: 'Tên ngân hàng')),
              TextField(
                  controller: binCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Mã BIN')),
              TextField(
                  controller: accCtrl,
                  keyboardType: TextInputType.number,
                  decoration:
                      const InputDecoration(labelText: 'Số tài khoản (STK)')),
              TextField(
                controller: ownerCtrl,
                textCapitalization: TextCapitalization.characters,
                decoration:
                    const InputDecoration(labelText: 'Tên chủ tài khoản'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Hủy')),
          ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Lưu')),
        ],
      ),
    );

    if (saved != true) return;
    final nextBin = binCtrl.text.trim().isEmpty ? '970407' : binCtrl.text.trim();
    final nextBank = bankCtrl.text.trim();
    final nextAcc = accCtrl.text.trim();
    final nextOwner = ownerCtrl.text.trim().toUpperCase();

    setState(() {
      _bankBin = nextBin;
      _bankName = nextBank;
      _bankAccount = nextAcc;
      _bankOwner = nextOwner;
    });

    final p = await SharedPreferences.getInstance();
    await p.setString('bank_bin', nextBin);
    await p.setString('bank_name', nextBank);
    await p.setString('bank_account', nextAcc);
    await p.setString('bank_owner', nextOwner);

    try {
      await _shopRef.set({
        'bankBin': nextBin,
        'bankName': nextBank,
        'bankAccount': nextAcc,
        'bankOwner': nextOwner,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (_) {}
  }

  Future<void> _openVietQrDialog(
      {required String orderCode, required int amount}) async {
    if (_bankAccount.isEmpty || _bankOwner.isEmpty) {
      await _editBankConfigDialog();
      if (_bankAccount.isEmpty || _bankOwner.isEmpty) return;
    }
    final content = 'Thanh toan HD $orderCode';
    final qrUrl =
        'https://img.vietqr.io/image/$_bankBin-$_bankAccount-compact2.png'
        '?amount=$amount&addInfo=${Uri.encodeComponent(content)}'
        '&accountName=${Uri.encodeComponent(_bankOwner)}';

    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('VietQR • $orderCode'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.network(
                qrUrl,
                height: 220,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const Text(
                    'Không tải được ảnh VietQR, kiểm tra kết nối mạng.'),
              ),
              const SizedBox(height: 8),
              Text('Số tiền: ${_vnd(amount)}'),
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
          ElevatedButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Xong')),
        ],
      ),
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
                TextField(
                    controller: nameCtrl,
                    decoration:
                        const InputDecoration(labelText: 'Tên cửa hàng')),
                TextField(
                    controller: addrCtrl,
                    decoration: const InputDecoration(labelText: 'Địa chỉ quán')),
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
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Hủy')),
            ElevatedButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Lưu')),
          ],
        ),
      ),
    );

    if (saved != true) return;
    final nextName =
        nameCtrl.text.trim().isEmpty ? 'VIP COFFEE' : nameCtrl.text.trim();
    final nextAddr = addrCtrl.text.trim();
    final nextId = printerCtrl.text.trim();

    setState(() {
      _shopName = nextName;
      _shopAddress = nextAddr;
      _printerId = nextId;
      _printerPaperMm = paperMm;
    });

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('print_shop_name', nextName);
    await prefs.setString('print_shop_address', nextAddr);
    await prefs.setString('print_printer_id', nextId);
    await prefs.setInt('print_printer_paper_mm', paperMm);

    try {
      await _shopRef.set({
        'shopName': nextName,
        'shopAddress': nextAddr,
        'printerId': nextId,
        'printerPaperMm': paperMm,
        'autoPrintReceipt': false,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (_) {}
  }

  Future<void> _printReceiptManual({
  String orderCode = 'HD-COUNTER',
  String paymentLabel = 'Tiền mặt',
  List<dynamic> items = const [],
  int totalAmount = 0,
}) async {
    final id = _printerId.trim();
    if (id.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Chưa nhập ID máy in trong Thiết lập > In hóa đơn.')),
      );
      return;
    }    
    final lines = <String>[
      _shopName,
      if (_shopAddress.isNotEmpty) _shopAddress,
      'HD: $orderCode | K$_printerPaperMm | $paymentLabel',
      '--------------------------------',
      for (final it in items)
        '${it['name']} x${it['qty'] ?? 1} = ${_vnd(((it['price'] as num?)?.toInt() ?? 0) * ((it['qty'] as num?)?.toInt() ?? 1))}',
      '--------------------------------',
      'TONG: ${_vnd(totalAmount)}',
    ];

    try {
      final isTcp = RegExp(r'^\d{1,3}(\.\d{1,3}){3}:\d+$').hasMatch(id);
      if (isTcp) {
        final parts = id.split(':');
        final socket = await Socket.connect(
          parts[0],
          int.parse(parts[1]),
          timeout: const Duration(seconds: 4),
        );
        socket.write('${lines.join('\n')}\n\n\n');
        await socket.flush();
        await socket.close();
      } else {
        await Clipboard.setData(ClipboardData(text: lines.join('\n')));
      }
      await _logAction('IN_HÓA_ĐƠN', orderCode, 'Máy in: $id');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(isTcp
              ? 'Đã gửi lệnh in $orderCode tới $id.'
              : 'Đã sao chép mẫu in cho ID $id (dán/in qua app máy in).'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Lỗi gửi lệnh in: $e')),
      );
    }
  }

  Future<void> _importProductsFromExcel(
      List<dynamic> currentMenu, List<dynamic> currentGroups) async {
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

      final nextMenu = List<Map<String, dynamic>>.from(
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
    List<Map<String, dynamic>> orders,
    List<Map<String, dynamic>> purchases,
    Map<String, dynamic> shopData,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final excel = xls.Excel.createExcel();
      const sheetName = 'Bao_Cao_Ban_Hang';
      final sheet = excel[sheetName];
      excel.setDefaultSheet(sheetName);
      if (excel.tables.containsKey('Sheet1')) {
        excel.delete('Sheet1');
      }

      final shopName = (shopData['shopName'] ?? _shopName).toString();
      final shopAddr = (shopData['shopAddress'] ?? _shopAddress).toString();
      final now = DateTime.now();
      final dateStr =
          '${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/${now.year}';

      sheet.appendRow([xls.TextCellValue('ĐƠN VỊ: $shopName ($shopAddr)')]);
      sheet.appendRow([xls.TextCellValue('BÁO CÁO BÁN HÀNG')]);
      sheet.appendRow([
        xls.TextCellValue(
            'Ngày lập: $dateStr  |  Mã đơn vị: ${widget.shopCode}  |  Đơn vị tính: VNĐ')
      ]);
      sheet.appendRow([xls.TextCellValue('')]);

      // Bảng tóm tắt Tháng / Quý / Năm ở đầu sheet
      sheet.appendRow([xls.TextCellValue('BẢNG TÓM TẮT THÁNG / QUÝ / NĂM')]);
      sheet.appendRow([
        xls.TextCellValue('Kỳ'),
        xls.TextCellValue('Số đơn'),
        xls.TextCellValue('Doanh thu'),
        xls.TextCellValue('Giá vốn'),
        xls.TextCellValue('Lợi nhuận'),
      ]);
      for (final mode in const ['month', 'quarter', 'year']) {
        final summary = _buildSummaryByPeriod(orders, mode);
        summary.forEach((k, v) {
          sheet.appendRow([
            xls.TextCellValue(k),
            xls.IntCellValue((v['count'] ?? 0).toInt()),
            xls.IntCellValue((v['rev'] ?? 0).toInt()),
            xls.IntCellValue((v['cost'] ?? 0).toInt()),
            xls.IntCellValue((v['profit'] ?? 0).toInt()),
          ]);
        });
      }
      sheet.appendRow([xls.TextCellValue('')]);
      sheet.appendRow([xls.TextCellValue('CHI TIẾT HÓA ĐƠN')]);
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

      for (final o in orders) {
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
        sheet.appendRow([xls.TextCellValue('BẢNG KÊ NHẬP KHO')]);
        for (final p in purchases) {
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

  void _addItemToTable(String zoneId, int idx, Map<String, dynamic> item) async {
    final ref = _tablesCol.doc('${zoneId}_$idx');
    await FirebaseFirestore.instance.runTransaction((tx) async {
      final snap = await tx.get(ref);
      final data = _asMap(snap.data()) ?? {};
      final items = List<Map<String, dynamic>>.from(_parseItems(data['items']));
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
      final items = List<Map<String, dynamic>>.from(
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

  void _addCounterItem(Map<String, dynamic> item) {
    setState(() {
      final id = (item['id'] ?? '').toString();
      final idx =
          _counterCart.indexWhere((e) => (e['id'] ?? '').toString() == id);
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
      final idx =
          _counterCart.indexWhere((e) => (e['id'] ?? '').toString() == id);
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

  void _saveCounterHeldOrder() {
    if (_counterCart.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Giỏ tại quầy đang trống.')),
      );
      return;
    }
    setState(() {
      final snapshotItems = _counterCart
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      if (_activeCounterHeldId != null) {
        final idx = _counterHeldOrders
            .indexWhere((e) => e['id'] == _activeCounterHeldId);
        if (idx >= 0) {
          _counterHeldOrders[idx] = {
            ..._counterHeldOrders[idx],
            'items': snapshotItems,
          };
        }
      } else {
        final id = 'held_${DateTime.now().millisecondsSinceEpoch}';
        final label = 'Thẻ #$_counterHeldSeq';
        _counterHeldSeq++;
        _counterHeldOrders.add({
          'id': id,
          'label': label,
          'items': snapshotItems,
        });
      }
      _counterCart.clear();
      _activeCounterHeldId = null;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Đã lưu đơn vào Thẻ chờ.')),
    );
  }

  void _openCounterHeldOrdersSheet() {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            const Text('Danh sách Thẻ chờ tại quầy',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            if (_counterHeldOrders.isEmpty)
              const Padding(
                padding: EdgeInsets.all(20),
                child: Center(child: Text('Chưa có thẻ chờ nào.')),
              ),
            for (final h in _counterHeldOrders)
              Card(
                child: ListTile(
                  leading: const Icon(Icons.confirmation_number,
                      color: Color(0xFFFF9800)),
                  title: Text('${h['label']}'),
                  subtitle: Text(
                      '${_parseItems(h['items']).fold<int>(0, (s, e) => s + ((e['qty'] as int?) ?? 1))} món'),
                  onTap: () {
                    setState(() {
                      _counterCart
                        ..clear()
                        ..addAll(_parseItems(h['items'])
                            .map((e) => Map<String, dynamic>.from(e)));
                      _activeCounterHeldId = h['id']?.toString();
                      _homeMode = 2;
                      _bottomTab = 0;
                    });
                    Navigator.pop(ctx);
                  },
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline, color: Colors.red),
                    onPressed: () {
                      setState(() {
                        _counterHeldOrders
                            .removeWhere((e) => e['id'] == h['id']);
                      });
                      Navigator.pop(ctx);
                    },
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _openCounterOrderSummaryScreen(Map<String, dynamic> shopData) {
    final billCode = 'BH${(_billSeq + 1).toString().padLeft(5, '0')}';
    String method = _paymentMethod;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setLocal) {
            int subtotal = 0;
            for (final m in _counterCart) {
              subtotal +=
                  ((m['price'] as int?) ?? 0) * ((m['qty'] as int?) ?? 1);
            }
            return Scaffold(
              appBar: AppBar(
                backgroundColor: const Color(0xFFFF9800),
                foregroundColor: Colors.white,
                title: Text('Xem đơn Quầy • $billCode'),
                actions: [
                  IconButton(
                    icon: const Icon(Icons.print),
                    tooltip: 'In hóa đơn',
                    onPressed: _counterCart.isEmpty
                        ? null
                        : () => _printReceiptManual(
                              orderCode: billCode,
                              paymentLabel: method,
                              items: _counterCart,
                              totalAmount: subtotal,
                            ),
                  ),
                ],
              ),
              body: Column(
                children: [
                  Expanded(
                    child: ListView.separated(
                      itemCount: _counterCart.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (_, i) {
                        final m = _counterCart[i];
                        final id = (m['id'] ?? '').toString();
                        final qty = (m['qty'] as int?) ?? 1;
                        final price = (m['price'] as int?) ?? 0;
                        return ListTile(
                          title: Text('${m['name']}'),
                          subtitle: Text(_vnd(price)),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.remove_circle_outline),
                                onPressed: () {
                                  _changeCounterItemQty(id, -1);
                                  setLocal(() {});
                                },
                              ),
                              Text('$qty',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w800)),
                              IconButton(
                                icon: const Icon(Icons.add_circle_outline),
                                onPressed: () {
                                  _changeCounterItemQty(id, 1);
                                  setLocal(() {});
                                },
                              ),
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
                          children: [
                            ChoiceChip(
                              label: const Text('Tiền mặt'),
                              selected: method == 'Tiền mặt',
                              onSelected: (_) =>
                                  setLocal(() => method = 'Tiền mặt'),
                            ),
                            const SizedBox(width: 8),
                            ChoiceChip(
                              label: const Text('Chuyển khoản'),
                              selected: method == 'Chuyển khoản',
                              onSelected: (_) async {
                                setLocal(() => method = 'Chuyển khoản');
                                await _openVietQrDialog(
                                    orderCode: billCode, amount: subtotal);
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Tổng cộng',
                                style: TextStyle(
                                    fontSize: 16, fontWeight: FontWeight.w700)),
                            Text(_vnd(subtotal),
                                style: const TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w900,
                                    color: Color(0xFF1E88E5))),
                          ],
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          height: 48,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFFF9800),
                              foregroundColor: Colors.white,
                            ),
                            onPressed: _counterCart.isEmpty
                                ? null
                                : () async {
                                    _billSeq += 1;
                                    final code =
                                        'BH${_billSeq.toString().padLeft(5, '0')}';
                                    final items = _counterCart
                                        .map((e) => Map<String, dynamic>.from(e))
                                        .toList();
                                    int totalCost = 0;
                                    for (final it in items) {
                                      totalCost += ((it['cost'] as int?) ?? 0) *
                                          ((it['qty'] as int?) ?? 1);
                                    }
                                    await _ordersCol.add({
                                      'billCode': code,
                                      'tableName': 'Quầy / Mang đi',
                                      'items': items,
                                      'total': subtotal,
                                      'cashGiven': subtotal,
                                      'totalCost': totalCost,
                                      'profit': subtotal - totalCost,
                                      'paymentMethod': method,
                                      'paidBy': widget.actorName,
                                      'createdAt': FieldValue.serverTimestamp(),
                                    });
                                    setState(() {
                                      _paymentMethod = method;
                                      _counterCart.clear();
                                      if (_activeCounterHeldId != null) {
                                        _counterHeldOrders.removeWhere((e) =>
                                            e['id'] == _activeCounterHeldId);
                                        _activeCounterHeldId = null;
                                      }
                                    });
                                    if (!ctx.mounted) return;
                                    Navigator.pop(ctx);
                                    _openReceiptSheet(
                                      billCode: code,
                                      tableName: 'Quầy',
                                      items: items,
                                      total: subtotal,
                                      method: method,
                                      shopData: shopData,
                                      cashier: widget.actorName,
                                      cashGiven: subtotal,
                                    );
                                  },
                            child: const Text('Thanh toán'),
                          ),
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

  void _checkoutTable({
    required String zoneId,
    required int idx,
    required List<Map<String, dynamic>> items,
    required Map<String, dynamic> shopData,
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
    required List<Map<String, dynamic>> items,
    required int total,
    required int cashGiven,
    required String method,
    required Map<String, dynamic> shopData,
  }) {
    final name = (shopData['shopName'] ?? _shopName).toString();
    final addr = (shopData['shopAddress'] ?? _shopAddress).toString();
    final phone = (shopData['shopPhone'] ?? _shopPhone).toString();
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
    required List<Map<String, dynamic>> items,
    required int total,
    required String method,
    required Map<String, dynamic> shopData,
    Object? createdAt,
    String? cashier,
    int? cashGiven,
  }) {
    final cleanCode =
        (billCode.isEmpty || billCode == 'null') ? 'BH00000' : billCode;
    final cleanTable =
        (tableName.isEmpty || tableName == 'null') ? 'Tại cửa hàng' : tableName;
    final cleanCashier =
        (cashier == null || cashier.isEmpty || cashier == 'null')
            ? widget.actorName
            : cashier;
    final dateText = _fmtDateTime(createdAt);
    final given = cashGiven ?? total;
    final shopName = (shopData['shopName'] ?? _shopName).toString();
    final shopAddr = (shopData['shopAddress'] ?? _shopAddress).toString();
    final shopPhone = (shopData['shopPhone'] ?? _shopPhone).toString();

    int totalQty = 0;
    final parsed = <Map<String, dynamic>>[];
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
            leading: _buildHeaderBackButton(ctx, isSubRoute: true),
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
                          const Text('Ngày tạo', style: TextStyle(fontSize: 16)),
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
                      for (final row in parsed)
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
                        tooltip: 'In hóa đơn',
                        onPressed: () => _printReceiptManual(
                          orderCode: cleanCode,
                          paymentLabel: method,
                          items: items,
                          totalAmount: total,
                        ),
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

void _openOrderHistoryScreen({
    required List<dynamic> menu,
    required List<dynamic> groups,
    required Map<String, dynamic> shopData,
  }) {
    DateTime startDate = DateTime.now();
    DateTime endDate = DateTime.now();
    String rangeLabel = 'Hôm nay';
    String statusFilter = 'ALL';
    String searchQuery = '';
    String sortBy = 'createdAt';
    bool showSearch = false;

    DateTime orderDate(Map<String, dynamic> o) {
      final raw = o['createdAt'];
      if (raw is DateTime) return raw;
      if (raw is Timestamp) return raw.toDate();
      return DateTime.tryParse('$raw') ?? DateTime.now();
    }

    String orderStatus(Map<String, dynamic> o) {
      final s = (o['status'] ?? 'Hoàn thành').toString().trim();
      return s.isEmpty ? 'Hoàn thành' : s;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setStateView) {
            Future<void> pickTimeRange() async {
              final now = DateTime.now();
              final picked = await showModalBottomSheet(
                context: ctx,
                isScrollControlled: true,
                builder: (sheetCtx) {
                  final presets = [
                    ('Hôm nay', 0, 0),
                    ('Hôm qua', -1, -1),
                    ('7 ngày qua', -6, 0),
                    ('14 ngày qua', -13, 0),
                    ('30 ngày qua', -29, 0),
                  ];
                  return SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Khung thời gian',
                              style: TextStyle(
                                  fontSize: 18, fontWeight: FontWeight.w800)),
                          const SizedBox(height: 10),
                          ListTile(
                            leading: const Icon(Icons.calendar_today,
                                color: Color(0xFFFF9800)),
                            title: const Text('Tùy chỉnh'),
                            subtitle: const Text('Chọn khoảng ngày'),
                            trailing: const Icon(Icons.chevron_right),
                            onTap: () async {
                              final range = await showDateRangePicker(
                                context: sheetCtx,
                                firstDate: DateTime(2023, 1, 1),
                                lastDate: DateTime(now.year + 2, 12, 31),
                                initialDateRange: DateTimeRange(
                                  start: startDate,
                                  end: endDate,
                                ),
                              );
                              if (range != null && sheetCtx.mounted) {
                                Navigator.pop(sheetCtx, {
                                  'label': 'Tùy chỉnh',
                                  'start': range.start,
                                  'end': range.end,
                                });
                              }
                            },
                          ),
                          const Divider(),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: presets.map((p) {
                              final s = DateTime(now.year, now.month, now.day)
                                  .add(Duration(days: p.$2));
                              final e = DateTime(now.year, now.month, now.day)
                                  .add(Duration(days: p.$3));
                              return OutlinedButton(
                                onPressed: () => Navigator.pop(sheetCtx, {
                                  'label': p.$1,
                                  'start': s,
                                  'end': e,
                                }),
                                child: Text(p.$1),
                              );
                            }).toList(),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
              if (picked != null) {
                setStateView(() {
                  rangeLabel = (picked['label'] ?? 'Tùy chỉnh').toString();
                  startDate = picked['start'] as DateTime;
                  endDate = picked['end'] as DateTime;
                });
              }
            }

            return Scaffold(
              appBar: AppBar(
                backgroundColor: const Color(0xFFFF9800),
                foregroundColor: Colors.white,
                leading: IconButton(
                  icon: const Icon(Icons.arrow_back, color: Colors.white),
                  onPressed: () => Navigator.pop(ctx),
                ),
                title: const Text('Lịch sử đơn'),
                actions: [
                  IconButton(
                    icon: const Icon(Icons.search),
                    onPressed: () =>
                        setStateView(() => showSearch = !showSearch),
                  ),
                  IconButton(
                    icon: const Icon(Icons.filter_alt_outlined),
                    onPressed: pickTimeRange,
                  ),
                ],
              ),
              body: StreamBuilder<QuerySnapshot>(
                stream: _ordersCol
                    .orderBy('createdAt', descending: true)
                    .limit(250)
                    .snapshots(),
                builder: (ctx, snap) {
                  final allDocs = snap.data?.docs ?? const [];
                  final fromDay = DateTime(
                      startDate.year, startDate.month, startDate.day);
                  final toDay = DateTime(
                      endDate.year, endDate.month, endDate.day, 23, 59, 59);

                  final orders = allDocs
                      .map((d) {
                        final m = _asMap(d.data()) ?? {};
                        return {'_id': d.id, ...m};
                      })
                      .where((o) {
                        final dt = orderDate(o);
                        final inRange = !dt.isBefore(fromDay) &&
                            !dt.isAfter(toDay);
                        if (!inRange) return false;

                        final st = orderStatus(o);
                        if (statusFilter != 'ALL' && st != statusFilter) {
                          return false;
                        }
                        if (searchQuery.trim().isNotEmpty) {
                          final q = searchQuery.toLowerCase();
                          final hay =
                              '${_safeBillCode(o)} ${o['tableLabel'] ?? ''} ${o['customerName'] ?? ''} ${o['note'] ?? ''}'
                                  .toLowerCase();
                          if (!hay.contains(q)) return false;
                        }
                        return true;
                      })
                      .toList();

                  if (sortBy == 'total') {
                    orders.sort((a, b) => (((b['total'] as num?) ?? 0) -
                            ((a['total'] as num?) ?? 0))
                        .round());
                  }

                  final tabs = [
                    ('ALL', 'Tất cả'),
                    ('Chờ xác nhận', 'Chờ xác nhận'),
                    ('Đã xác nhận', 'Đã xác nhận'),
                    ('Đang xử lý', 'Đang xử lý'),
                  ];

                  return Column(
                    children: [
                      if (showSearch)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                          child: TextField(
                            decoration: const InputDecoration(
                              hintText: 'Tìm mã BH, bàn, khách, ghi chú...',
                              prefixIcon: Icon(Icons.search),
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                            onChanged: (v) =>
                                setStateView(() => searchQuery = v),
                          ),
                        ),
                      Container(
                        color: Colors.white,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 6),
                        child: Row(
                          children: [
                            IconButton(
                              icon: const Icon(Icons.chevron_left),
                              onPressed: () => setStateView(() {
                                rangeLabel = 'Tùy chỉnh';
                                startDate = startDate
                                    .subtract(const Duration(days: 1));
                                endDate = endDate
                                    .subtract(const Duration(days: 1));
                              }),
                            ),
                            Expanded(
                              child: InkWell(
                                onTap: pickTimeRange,
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(Icons.calendar_today,
                                        size: 16, color: Color(0xFFFF9800)),
                                    const SizedBox(width: 6),
                                    Text(
                                      '$rangeLabel, ${startDate.day.toString().padLeft(2, '0')}/${startDate.month.toString().padLeft(2, '0')}/${startDate.year}',
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w700),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.chevron_right),
                              onPressed: () => setStateView(() {
                                rangeLabel = 'Tùy chỉnh';
                                startDate =
                                    startDate.add(const Duration(days: 1));
                                endDate =
                                    endDate.add(const Duration(days: 1));
                              }),
                            ),
                          ],
                        ),
                      ),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        child: Row(
                          children: tabs.map((t) {
                            final active = statusFilter == t.$1;
                            return Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                label: Text(t.$2),
                                selected: active,
                                selectedColor: const Color(0xFFFF9800),
                                labelStyle: TextStyle(
                                  color: active ? Colors.white : Colors.black87,
                                  fontWeight: FontWeight.w700,
                                ),
                                onSelected: (_) =>
                                    setStateView(() => statusFilter = t.$1),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 6),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('Số đơn: ${orders.length}',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700)),
                            InkWell(
                              onTap: () => setStateView(() {
                                sortBy = sortBy == 'createdAt'
                                    ? 'total'
                                    : 'createdAt';
                              }),
                              child: Text(
                                sortBy == 'createdAt'
                                    ? 'Xem theo: Ngày tạo đơn'
                                    : 'Xem theo: Tổng tiền',
                                style: const TextStyle(
                                    color: Color(0xFF1976D2),
                                    fontWeight: FontWeight.w700),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: orders.isEmpty
                            ? const Center(child: Text('Không có đơn nào'))
                            : ListView.separated(
                                padding: const EdgeInsets.all(10),
                                itemCount: orders.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(height: 8),
                                itemBuilder: (_, i) {
                                  final o = orders[i];
                                  final items = _parseItems(o['items']);
                                  final qtySum = items.fold<int>(
                                      0,
                                      (s, m) =>
                                          s + ((m['qty'] as int?) ?? 1));
                                  final total = ((o['total'] as num?) ??
                                          items.fold<int>(
                                              0,
                                              (s, m) =>
                                                  s +
                                                  ((m['price'] as int?) ?? 0) *
                                                      ((m['qty'] as int?) ??
                                                          1)))
                                      .round();
                                  final tableName = (o['tableLabel'] ??
                                          o['tableName'] ??
                                          'Khách lẻ')
                                      .toString();
                                  final note = (o['note'] ?? '').toString();

                                  return InkWell(
                                    onTap: () => _openOrderDetailScreen(
                                      order: o,
                                      menu: menu,
                                      groups: groups,
                                      shopData: shopData,
                                    ),
                                    child: Card(
                                      child: Padding(
                                        padding: const EdgeInsets.all(12),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment
                                                      .spaceBetween,
                                              children: [
                                                Text(_safeBillCode(o),
                                                    style: const TextStyle(
                                                        fontWeight:
                                                            FontWeight.w800,
                                                        fontSize: 15)),
                                                Text(_vnd(total),
                                                    style: const TextStyle(
                                                        fontWeight:
                                                            FontWeight.w800,
                                                        fontSize: 15)),
                                              ],
                                            ),
                                            const SizedBox(height: 4),
                                            Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment
                                                      .spaceBetween,
                                              children: [
                                                Text(
                                                    '🕒 ${_fmtDateTime(o['createdAt'])}',
                                                    style: TextStyle(
                                                        color: Colors
                                                            .grey.shade700,
                                                        fontSize: 12)),
                                                Container(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                      horizontal: 8,
                                                      vertical: 2),
                                                  decoration: BoxDecoration(
                                                    color: Colors.green.shade50,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            6),
                                                  ),
                                                  child: Text(
                                                    orderStatus(o),
                                                    style: TextStyle(
                                                        color: Colors
                                                            .green.shade800,
                                                        fontSize: 12,
                                                        fontWeight:
                                                            FontWeight.w700),
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 6),
                                            Row(
                                              children: [
                                                Chip(
                                                  label: Text('Bàn: $tableName'),
                                                  visualDensity:
                                                      VisualDensity.compact,
                                                ),
                                                const SizedBox(width: 8),
                                                Text('$qtySum món'),
                                              ],
                                            ),
                                            if (note.isNotEmpty)
                                              Text('Ghi chú: $note',
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                      color: Colors
                                                          .grey.shade700,
                                                      fontSize: 12)),
                                          ],
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                      ),
                    ],
                  );
                },
              ),
            );
          },
        ),
      ),
    );
  }

  void _openOrderDetailScreen({
    required Map<String, dynamic> order,
    required List<dynamic> menu,
    required List<dynamic> groups,
    required Map<String, dynamic> shopData,
  }) {
    final items = _parseItems(order['items']);
    final qtySum = items.fold<int>(0, (s, m) => s + ((m['qty'] as int?) ?? 1));
    final subtotal = items.fold<int>(
        0, (s, m) => s + ((m['price'] as int?) ?? 0) * ((m['qty'] as int?) ?? 1));
    final total = ((order['total'] as num?) ?? subtotal).round();
    final note = (order['note'] ?? '').toString().trim();
    final cashier = (order['actorName'] ?? widget.actorName).toString();
    final tableName =
        (order['tableLabel'] ?? order['tableName'] ?? 'Khách lẻ').toString();
    final docId = (order['_id'] ?? '').toString();

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (ctx) => Scaffold(
          appBar: AppBar(
            backgroundColor: const Color(0xFFFF9800),
            foregroundColor: Colors.white,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back, color: Colors.white),
              onPressed: () => Navigator.pop(ctx),
            ),
            title: const Text('Chi tiết đơn'),
            actions: [
              TextButton(
                onPressed: docId.isEmpty
                    ? null
                    : () async {
                        final ok = await showDialog<bool>(
                          context: ctx,
                          builder: (d) => AlertDialog(
                            title: const Text('Hủy đơn'),
                            content: Text(
                                'Xác nhận hủy phiếu ${_safeBillCode(order)}?'),
                            actions: [
                              TextButton(
                                  onPressed: () => Navigator.pop(d, false),
                                  child: const Text('Không')),
                              ElevatedButton(
                                  onPressed: () => Navigator.pop(d, true),
                                  child: const Text('Hủy đơn')),
                            ],
                          ),
                        );
                        if (ok == true) {
                          await _ordersCol.doc(docId).set({
                            'status': 'Đã hủy',
                            'cancelledAt': FieldValue.serverTimestamp(),
                          }, SetOptions(merge: true));
                          await _logAction('HỦY_ĐƠN', _safeBillCode(order),
                              'Hủy đơn tại $tableName');
                          if (ctx.mounted) Navigator.pop(ctx);
                        }
                      },
                child: const Text('Hủy đơn',
                    style: TextStyle(
                        color: Colors.white, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
          body: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Text(_shopName,
                          style: const TextStyle(
                              fontSize: 22, fontWeight: FontWeight.w800)),
                      Text(_shopAddress, textAlign: TextAlign.center),
                      Text(_shopPhone),
                      const SizedBox(height: 10),
                      const Text('Hoá đơn chi tiết',
                          style: TextStyle(
                              fontSize: 19, fontWeight: FontWeight.w800)),
                      Text('Số phiếu ${_safeBillCode(order)}'),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Ngày tạo'),
                          Text(_fmtDateTime(order['createdAt'])),
                        ],
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('T.Ngân: $cashier'),
                          Text(tableName),
                        ],
                      ),
                      const Divider(height: 24),
                      const Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('SL',
                              style: TextStyle(fontWeight: FontWeight.w700)),
                          Text('Tổng',
                              style: TextStyle(fontWeight: FontWeight.w700)),
                        ],
                      ),
                      const Divider(),
                      ...items.map((m) {
                        final name = (m['name'] ?? '').toString();
                        final qty = (m['qty'] as int?) ?? 1;
                        final line = ((m['price'] as int?) ?? 0) * qty;
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(name,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700)),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text('$qty'),
                                  Text(_vnd(line)),
                                ],
                              ),
                            ],
                          ),
                        );
                      }),
                      if (note.isNotEmpty) ...[
                        const Divider(),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Text('Ghi chú: $note',
                              style: const TextStyle(
                                  fontStyle: FontStyle.italic)),
                        ),
                      ],
                      const Divider(height: 24),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Tổng SL món'),
                          Text('$qtySum'),
                        ],
                      ),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Thành tiền',
                              style: TextStyle(fontWeight: FontWeight.w700)),
                          Text(_vnd(subtotal),
                              style: const TextStyle(fontWeight: FontWeight.w700)),
                        ],
                      ),
                      const Divider(),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Tổng thanh toán',
                              style: TextStyle(
                                  fontWeight: FontWeight.w800, fontSize: 16)),
                          Text(_vnd(total),
                              style: const TextStyle(
                                  fontWeight: FontWeight.w800, fontSize: 16)),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              Container(
                color: Colors.white,
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Column(
                          children: [
                            IconButton(
                              icon: const Icon(Icons.print_outlined),
                              onPressed: () {
                                ScaffoldMessenger.of(ctx).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                        'Đã gửi lệnh in bếp (${_printerPaperMm}mm)'),
                                  ),
                                );
                              },
                            ),
                            const Text('In bếp', style: TextStyle(fontSize: 11)),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () {
                              ScaffoldMessenger.of(ctx).showSnackBar(
                                SnackBar(
                                  content: Text(
                                      'Phiếu ${_safeBillCode(order)} - ${_vnd(total)}'),
                                ),
                              );
                            },
                            child: const Text('Chia sẻ'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFFF9800),
                              foregroundColor: Colors.white,
                            ),
                            onPressed: () {
                              final z = (order['zoneId'] ?? 'via_he').toString();
                              final idx = (order['tableIdx'] as int?) ?? 1;
                              Navigator.pop(ctx);
                              _openTableOrderScreen(
                                zoneId: z,
                                idx: idx,
                                menu: menu,
                                groups: groups,
                                shopData: shopData,
                              );
                            },
                            child: const Text('Chỉnh sửa'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
  
  void _openOrderSummaryScreen({
    required String zoneId,
    required int idx,
    required List<dynamic> menu,
    required List<dynamic> groups,
    required Map<String, dynamic> shopData,
  }) {
    final tableDoc = _tablesCol.doc('${zoneId}_$idx');
    final billCode = 'BH${(_billSeq + 1).toString().padLeft(5, '0')}';
    final tableLabel = '${_zoneTitle(zoneId)} - ${_unitTitle(zoneId)} $idx';
    String method = _paymentMethod;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setLocal) => StreamBuilder<DocumentSnapshot>(
            stream: tableDoc.snapshots(),
            builder: (ctx, snap) {
              final data = _asMap(snap.data?.data()) ?? {};
              final items = _parseItems(data['items']);
              int subtotal = 0;
              for (final m in items) {
                subtotal +=
                    ((m['price'] as int?) ?? 0) * ((m['qty'] as int?) ?? 1);
              }
              return Scaffold(
                appBar: AppBar(
                  backgroundColor: const Color(0xFFFF9800),
                  foregroundColor: Colors.white,
                  title: Text('$billCode • $tableLabel'),
                  actions: [
                    IconButton(
                      icon: const Icon(Icons.print),
                      tooltip: 'In hóa đơn',
                      onPressed: items.isEmpty
                          ? null
                          : () => _printReceiptManual(
                                orderCode: billCode,
                                paymentLabel: method,
                                items: items,
                                totalAmount: subtotal,
                              ),
                    ),
                  ],
                ),
                body: Column(
                  children: [
                    Expanded(
                      child: ListView.separated(
                        itemCount: items.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (_, i) {
                          final m = items[i];
                          final id = (m['id'] ?? '').toString();
                          final qty = (m['qty'] as int?) ?? 1;
                          final price = (m['price'] as int?) ?? 0;
                          return ListTile(
                            title: Text('${m['name']}'),
                            subtitle: Text(_vnd(price)),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: const Icon(Icons.remove_circle_outline),
                                  onPressed: () =>
                                      _removeOneFromTable(zoneId, idx, id),
                                ),
                                Text('$qty',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w800)),
                                IconButton(
                                  icon: const Icon(Icons.add_circle_outline),
                                  onPressed: () =>
                                      _addItemToTable(zoneId, idx, m),
                                ),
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
                            children: [
                              ChoiceChip(
                                label: const Text('Tiền mặt'),
                                selected: method == 'Tiền mặt',
                                onSelected: (_) =>
                                    setLocal(() => method = 'Tiền mặt'),
                              ),
                              const SizedBox(width: 8),
                              ChoiceChip(
                                label: const Text('Chuyển khoản'),
                                selected: method == 'Chuyển khoản',
                                onSelected: (_) async {
                                  setLocal(() => method = 'Chuyển khoản');
                                  await _openVietQrDialog(
                                      orderCode: billCode, amount: subtotal);
                                },
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('Tổng cộng',
                                  style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700)),
                              Text(_vnd(subtotal),
                                  style: const TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.w900,
                                      color: Color(0xFF1E88E5))),
                            ],
                          ),
                          const SizedBox(height: 10),
                          SizedBox(
                            width: double.infinity,
                            height: 48,
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFFFF9800),
                                foregroundColor: Colors.white,
                              ),
                              onPressed: items.isEmpty
                                  ? null
                                  : () {
                                      setState(() => _paymentMethod = method);
                                      Navigator.pop(ctx);
                                      _checkoutTable(
                                        zoneId: zoneId,
                                        idx: idx,
                                        items: items,
                                        shopData: shopData,
                                      );
                                    },
                              child: const Text('Thanh toán'),
                            ),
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

  void _openTableOrderScreen({
    required String zoneId,
    required int idx,
    required List<dynamic> menu,
    required List<dynamic> groups,
    required Map<String, dynamic> shopData,
  }) {
    final tableDoc = _tablesCol.doc('${zoneId}_$idx');
    final tableLabel = '${_zoneTitle(zoneId)} - ${_unitTitle(zoneId)} $idx';
    final billCode = 'BH${(_billSeq + 1).toString().padLeft(5, '0')}';

    final groupList = <String>[
      'TẤT CẢ',
      ...groups.map((g) => g.toString().trim()).where((g) => g.isNotEmpty),
    ];
    String selectedGroup = 'TẤT CẢ';
    bool showMoreActions = false;

    Future<void> saveTableItems(List<dynamic> nextItems) async {
      await tableDoc.set({
        'items': nextItems,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setLocalState) => StreamBuilder<DocumentSnapshot>(
            stream: tableDoc.snapshots(),
            builder: (ctx, snap) {
              final docData = _asMap(snap.data?.data()) ?? {};
              final items = _parseItems(docData['items']);
              final note = (docData['note'] ?? '').toString();

              final filteredMenu = selectedGroup == 'TẤT CẢ'
                  ? menu
                  : menu.where((raw) {
                      if (raw is! Map) return false;
                      final m = Map<String, dynamic>.from(raw);
                      final g = (m['group'] ?? m['category'] ?? '')
                          .toString()
                          .trim();
                      return g.toUpperCase() == selectedGroup.toUpperCase();
                    }).toList();

              int totalQty = 0;
              int subtotal = 0;
              for (final m in items) {
                final k = (m['qty'] as int?) ?? 1;
                final p = (m['price'] as int?) ?? 0;
                totalQty += k;
                subtotal += p * k;
              }

              return Scaffold(
                appBar: AppBar(
                  backgroundColor: const Color(0xFFFF9800),
                  foregroundColor: Colors.white,
                  leading: IconButton(
                    icon: const Icon(Icons.arrow_back, color: Colors.white),
                    tooltip: 'Quay lại',
                    onPressed: () => Navigator.pop(ctx),
                  ),
                  title: Text('$billCode  $tableLabel'),
                ),
                body: Column(
                  children: [
                    // Thanh chọn nhóm
                    Container(
                      color: Colors.white,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 8),
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: groupList.map((g) {
                            final active = g == selectedGroup;
                            return Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                label: Text(g),
                                selected: active,
                                selectedColor: const Color(0xFFFF9800),
                                labelStyle: TextStyle(
                                  color: active ? Colors.white : Colors.black87,
                                  fontWeight: FontWeight.w700,
                                ),
                                onSelected: (_) =>
                                    setLocalState(() => selectedGroup = g),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ),

                    // Lưới món theo nhóm
                    Expanded(
                      flex: 3,
                      child: GridView.builder(
                        padding: const EdgeInsets.all(10),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          childAspectRatio: 0.78,
                          crossAxisSpacing: 10,
                          mainAxisSpacing: 10,
                        ),
                        itemCount: filteredMenu.length,
                        itemBuilder: (_, i) {
                          final m = Map<String, dynamic>.from(
                              filteredMenu[i] as Map);
                          return InkWell(
                            onTap: () => _addItemToTable(zoneId, idx, m),
                            child: Card(
                              clipBehavior: Clip.antiAlias,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Expanded(
                                    child: _buildDishImage(
                                        (m['imageUrl'] ?? '').toString()),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.all(8),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text('${m['name']}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                                fontWeight: FontWeight.w700)),
                                        Text(_vnd((m['price'] as int?) ?? 0),
                                            style: const TextStyle(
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

                    // Danh sách món trên bàn + nút +/-
                    if (items.isNotEmpty)
                      Container(
                        constraints: const BoxConstraints(maxHeight: 165),
                        color: const Color(0xFFFFF8EE),
                        child: ListView.separated(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 6),
                          itemCount: items.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (_, i) {
                            final row =
                                Map<String, dynamic>.from(items[i]);
                            final name = (row['name'] ?? '').toString();
                            final price = (row['price'] as int?) ?? 0;
                            final qty = (row['qty'] as int?) ?? 1;
                            return Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '$name  (${_vnd(price)})',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w600),
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.remove_circle_outline),
                                  onPressed: () async {
                                    final next = items
                                        .map((e) =>
                                            Map<String, dynamic>.from(e))
                                        .toList();
                                    if (qty <= 1) {
                                      next.removeAt(i);
                                    } else {
                                      next[i]['qty'] = qty - 1;
                                    }
                                    await saveTableItems(next);
                                  },
                                ),
                                Text(
                                  '$qty',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 15),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.add_circle_outline),
                                  onPressed: () async {
                                    final next = items
                                        .map((e) =>
                                            Map<String, dynamic>.from(e))
                                        .toList();
                                    next[i]['qty'] = qty + 1;
                                    await saveTableItems(next);
                                  },
                                ),
                              ],
                            );
                          },
                        ),
                      ),

                    // Thanh tổng & Xem đơn
                    if (showMoreActions)
                      Container(
                        color: const Color(0xFFFFF3E0),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 6),
                        child: Wrap(
                          spacing: 8,
                          children: [
                            ActionChip(
                              label: const Text('Ghi chú'),
                              onPressed: () async {
                                final ctrl = TextEditingController(text: note);
                                final saved = await showDialog<bool>(
                                  context: ctx,
                                  builder: (d) => AlertDialog(
                                    title: const Text('Ghi chú đơn'),
                                    content: TextField(
                                      controller: ctrl,
                                      decoration: const InputDecoration(
                                        hintText: 'Không bắt buộc nhập',
                                        border: OutlineInputBorder(),
                                      ),
                                    ),
                                    actions: [
                                      TextButton(
                                          onPressed: () =>
                                              Navigator.pop(d, false),
                                          child: const Text('Hủy')),
                                      ElevatedButton(
                                          onPressed: () =>
                                              Navigator.pop(d, true),
                                          child: const Text('Lưu')),
                                    ],
                                  ),
                                );
                                if (saved == true) {
                                  await tableDoc.set({
                                    'note': ctrl.text.trim(),
                                    'updatedAt': FieldValue.serverTimestamp(),
                                  }, SetOptions(merge: true));
                                }
                              },
                            ),
                            ActionChip(
                              label: const Text('Chuyển bàn'),
                              onPressed: () async {
                                final targetCtrl = TextEditingController(
                                    text: '${zoneId}_$idx');
                                final ok = await showDialog<bool>(
                                  context: ctx,
                                  builder: (d) => AlertDialog(
                                    title: const Text('Chuyển bàn'),
                                    content: TextField(
                                      controller: targetCtrl,
                                      decoration: const InputDecoration(
                                        labelText: 'Mã bàn đích (VD: vong_2)',
                                        border: OutlineInputBorder(),
                                      ),
                                    ),
                                    actions: [
                                      TextButton(
                                          onPressed: () =>
                                              Navigator.pop(d, false),
                                          child: const Text('Hủy')),
                                      ElevatedButton(
                                          onPressed: () =>
                                              Navigator.pop(d, true),
                                          child: const Text('Chuyển')),
                                    ],
                                  ),
                                );
                                final dst = targetCtrl.text.trim();
                                if (ok == true &&
                                    dst.isNotEmpty &&
                                    dst != '${zoneId}_$idx') {
                                  await _tablesCol.doc(dst).set({
                                    'items': items,
                                    'note': note,
                                    'openedBy': widget.actorName,
                                    'updatedAt': FieldValue.serverTimestamp(),
                                  }, SetOptions(merge: true));
                                  await tableDoc.delete();
                                  if (ctx.mounted) Navigator.pop(ctx);
                                }
                              },
                            ),
                            ActionChip(
                              label: const Text('Gộp bàn'),
                              onPressed: () async {
                                final targetCtrl = TextEditingController();
                                final ok = await showDialog<bool>(
                                  context: ctx,
                                  builder: (d) => AlertDialog(
                                    title: const Text('Gộp bàn'),
                                    content: TextField(
                                      controller: targetCtrl,
                                      decoration: const InputDecoration(
                                        labelText:
                                            'Gộp vào bàn (VD: via_he_1)',
                                        border: OutlineInputBorder(),
                                      ),
                                    ),
                                    actions: [
                                      TextButton(
                                          onPressed: () =>
                                              Navigator.pop(d, false),
                                          child: const Text('Hủy')),
                                      ElevatedButton(
                                          onPressed: () =>
                                              Navigator.pop(d, true),
                                          child: const Text('Gộp')),
                                    ],
                                  ),
                                );
                                final dst = targetCtrl.text.trim();
                                if (ok == true && dst.isNotEmpty) {
                                  final dstSnap =
                                      await _tablesCol.doc(dst).get();
                                  final dstData = _asMap(dstSnap.data()) ?? {};
                                  final merged = [
                                    ..._parseItems(dstData['items']),
                                    ...items,
                                  ];
                                  await _tablesCol.doc(dst).set({
                                    'items': merged,
                                    'note': [
                                      (dstData['note'] ?? '').toString(),
                                      note,
                                    ].where((s) => s.isNotEmpty).join(' | '),
                                    'updatedAt': FieldValue.serverTimestamp(),
                                  }, SetOptions(merge: true));
                                  await tableDoc.delete();
                                  if (ctx.mounted) Navigator.pop(ctx);
                                }
                              },
                            ),
                            ActionChip(
                              label: const Text('Tách đơn'),
                              onPressed: () async {
                                if (items.length < 2) return;
                                final moved = items.last;
                                final remain =
                                    items.sublist(0, items.length - 1);
                                await saveTableItems(remain);
                                await _ordersCol.add({
                                  'billCode':
                                      'BH${(_billSeq + 2).toString().padLeft(5, '0')}',
                                  'zoneId': zoneId,
                                  'tableIdx': idx,
                                  'tableLabel': '$tableLabel (Tách)',
                                  'items': [moved],
                                  'total': ((moved['price'] as int?) ?? 0) *
                                      ((moved['qty'] as int?) ?? 1),
                                  'status': 'Chờ xác nhận',
                                  'note': note,
                                  'actorName': widget.actorName,
                                  'createdAt': FieldValue.serverTimestamp(),
                                });
                                if (ctx.mounted) {
                                  ScaffoldMessenger.of(ctx).showSnackBar(
                                    const SnackBar(
                                        content:
                                            Text('Đã tách 1 món sang đơn phụ')),
                                  );
                                }
                              },
                            ),
                          ],
                        ),
                      ),
                    SafeArea(
                      top: false,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (showMoreActions)
                            Container(
                              color: const Color(0xFFFFF3E0),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 6),
                              child: Wrap(
                                spacing: 8,
                                children: [
                                  ActionChip(
                                    label: const Text('Ghi chú'),
                                    onPressed: () async {
                                      final ctrl =
                                          TextEditingController(text: note);
                                      final saved = await showDialog<bool>(
                                        context: ctx,
                                        builder: (d) => AlertDialog(
                                          title: const Text('Ghi chú đơn'),
                                          content: TextField(
                                            controller: ctrl,
                                            decoration: const InputDecoration(
                                              hintText: 'Không bắt buộc nhập',
                                              border: OutlineInputBorder(),
                                            ),
                                          ),
                                          actions: [
                                            TextButton(
                                                onPressed: () =>
                                                    Navigator.pop(d, false),
                                                child: const Text('Hủy')),
                                            ElevatedButton(
                                                onPressed: () =>
                                                    Navigator.pop(d, true),
                                                child: const Text('Lưu')),
                                          ],
                                        ),
                                      );
                                      if (saved == true) {
                                        await tableDoc.set({
                                          'note': ctrl.text.trim(),
                                          'updatedAt':
                                              FieldValue.serverTimestamp(),
                                        }, SetOptions(merge: true));
                                      }
                                    },
                                  ),
                                  ActionChip(
                                    label: const Text('Chuyển bàn'),
                                    onPressed: () async {
                                      final targetCtrl = TextEditingController(
                                          text: '${zoneId}_$idx');
                                      final ok = await showDialog<bool>(
                                        context: ctx,
                                        builder: (d) => AlertDialog(
                                          title: const Text('Chuyển bàn'),
                                          content: TextField(
                                            controller: targetCtrl,
                                            decoration: const InputDecoration(
                                              labelText:
                                                  'Mã bàn đích (VD: vong_2)',
                                              border: OutlineInputBorder(),
                                            ),
                                          ),
                                          actions: [
                                            TextButton(
                                                onPressed: () =>
                                                    Navigator.pop(d, false),
                                                child: const Text('Hủy')),
                                            ElevatedButton(
                                                onPressed: () =>
                                                    Navigator.pop(d, true),
                                                child: const Text('Chuyển')),
                                          ],
                                        ),
                                      );
                                      final dst = targetCtrl.text.trim();
                                      if (ok == true &&
                                          dst.isNotEmpty &&
                                          dst != '${zoneId}_$idx') {
                                        await _tablesCol.doc(dst).set({
                                          'items': items,
                                          'note': note,
                                          'openedBy': widget.actorName,
                                          'updatedAt':
                                              FieldValue.serverTimestamp(),
                                        }, SetOptions(merge: true));
                                        await tableDoc.delete();
                                        if (ctx.mounted) Navigator.pop(ctx);
                                      }
                                    },
                                  ),
                                  ActionChip(
                                    label: const Text('Gộp bàn'),
                                    onPressed: () async {
                                      final targetCtrl = TextEditingController();
                                      final ok = await showDialog<bool>(
                                        context: ctx,
                                        builder: (d) => AlertDialog(
                                          title: const Text('Gộp bàn'),
                                          content: TextField(
                                            controller: targetCtrl,
                                            decoration: const InputDecoration(
                                              labelText:
                                                  'Gộp vào bàn (VD: via_he_1)',
                                              border: OutlineInputBorder(),
                                            ),
                                          ),
                                          actions: [
                                            TextButton(
                                                onPressed: () =>
                                                    Navigator.pop(d, false),
                                                child: const Text('Hủy')),
                                            ElevatedButton(
                                                onPressed: () =>
                                                    Navigator.pop(d, true),
                                                child: const Text('Gộp')),
                                          ],
                                        ),
                                      );
                                      final dst = targetCtrl.text.trim();
                                      if (ok == true && dst.isNotEmpty) {
                                        final dstSnap =
                                            await _tablesCol.doc(dst).get();
                                        final dstData =
                                            _asMap(dstSnap.data()) ?? {};
                                        final merged = [
                                          ..._parseItems(dstData['items']),
                                          ...items,
                                        ];
                                        await _tablesCol.doc(dst).set({
                                          'items': merged,
                                          'note': [
                                            (dstData['note'] ?? '').toString(),
                                            note,
                                          ].where((s) => s.isNotEmpty).join(' | '),
                                          'updatedAt':
                                              FieldValue.serverTimestamp(),
                                        }, SetOptions(merge: true));
                                        await tableDoc.delete();
                                        if (ctx.mounted) Navigator.pop(ctx);
                                      }
                                    },
                                  ),
                                  ActionChip(
                                    label: const Text('Tách đơn'),
                                    onPressed: () async {
                                      if (items.length < 2) return;
                                      final moved = items.last;
                                      final remain =
                                          items.sublist(0, items.length - 1);
                                      await saveTableItems(remain);
                                      await _ordersCol.add({
                                        'billCode':
                                            'BH${(_billSeq + 2).toString().padLeft(5, '0')}',
                                        'zoneId': zoneId,
                                        'tableIdx': idx,
                                        'tableLabel': '$tableLabel (Tách)',
                                        'items': [moved],
                                        'total': ((moved['price'] as int?) ??
                                                0) *
                                            ((moved['qty'] as int?) ?? 1),
                                        'status': 'Chờ xác nhận',
                                        'note': note,
                                        'actorName': widget.actorName,
                                        'createdAt':
                                            FieldValue.serverTimestamp(),
                                      });
                                      if (ctx.mounted) {
                                        ScaffoldMessenger.of(ctx).showSnackBar(
                                          const SnackBar(
                                              content: Text(
                                                  'Đã tách 1 món sang đơn phụ')),
                                        );
                                      }
                                    },
                                  ),
                                ],
                              ),
                            ),
                          Container(
                            color: Colors.white,
                            padding: const EdgeInsets.fromLTRB(10, 8, 10, 12),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text('Tổng ($totalQty): ${_vnd(subtotal)}',
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 16)),
                                    if (note.isNotEmpty)
                                      Flexible(
                                        child: Text('Ghi chú: $note',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                                color: Colors.grey.shade700,
                                                fontSize: 12)),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    IconButton(
                                      icon: Icon(showMoreActions
                                          ? Icons.keyboard_arrow_down
                                          : Icons.keyboard_arrow_up),
                                      onPressed: () => setLocalState(() =>
                                          showMoreActions = !showMoreActions),
                                    ),
                                    Expanded(
                                      child: OutlinedButton(
                                        onPressed: () async {
                                          await tableDoc.set({
                                            'items': items,
                                            'note': note,
                                            'openedBy': widget.actorName,
                                            'createdAt': docData['createdAt'] ??
                                                FieldValue.serverTimestamp(),
                                            'updatedAt':
                                                FieldValue.serverTimestamp(),
                                          }, SetOptions(merge: true));
                                          if (ctx.mounted) {
                                            ScaffoldMessenger.of(ctx)
                                                .showSnackBar(
                                              const SnackBar(
                                                  content:
                                                      Text('Đã lưu đơn')),
                                            );
                                          }
                                        },
                                        child: const Text('Lưu'),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: ElevatedButton(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor:
                                              const Color(0xFFFF9800),
                                          foregroundColor: Colors.white,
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
                                        child: const Text('Xem đơn'),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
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
  void _openProductSheet(List<dynamic> menu, List<dynamic> groups,
      Map<String, dynamic>? existing) {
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
                        label: const Text('Chọn ảnh'),
                        onPressed: () => _pickDishPhoto(
                          source: ImageSource.gallery,
                          onPicked: (uri) => setLocal(() => imgVal = uri),
                        ),
                      ),
                    ),
                  ],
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
                      final rec = <String, dynamic>{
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
                      final next = List<Map<String, dynamic>>.from(menu
                          .map((e) => Map<String, dynamic>.from(e as Map)));
                      if (existing == null) {
                        next.add(rec);
                      } else {
                        final idx =
                            next.indexWhere((e) => e['id'] == existing['id']);
                        if (idx >= 0) next[idx] = rec;
                      }
                      final nextG = List<String>.from(
                          groups.map((e) => e.toString()));
                      if (!nextG.contains(g)) nextG.add(g);
                      await _shopRef.set({'menu': next, 'groups': nextG},
                          SetOptions(merge: true));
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
        final shopData = _asMap(shopSnap.data?.data()) ?? <String, dynamic>{};
        _syncShopConfigs(shopData);

        final rawMenu = shopData['menu'];
        final menu = (rawMenu is List && rawMenu.isNotEmpty)
            ? rawMenu
            : _defaultMenu;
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
            final allOrders = <Map<String, dynamic>>[];
            final dayOrders = <Map<String, dynamic>>[];
            int netSales = 0;
            final revMap = <String, int>{};
            final costMap = <String, int>{};
            final qtyMap = <String, int>{};

            for (final d in ordSnap.data?.docs ?? const []) {
              final m = _asMap(d.data());
              if (m == null) continue;
              final row = <String, dynamic>{'_id': d.id, ...m};
              allOrders.add(row);
              if (_sameDay(m['createdAt'])) {
                dayOrders.add(row);
              }
            }

            final filteredOrders = _filterOrdersByPeriod(allOrders);
            for (final m in filteredOrders) {
              netSales += (m['total'] as int?) ?? 0;
              for (final it in _parseItems(m['items'])) {
                final name = (it['name'] ?? 'Món').toString();
                final q = (it['qty'] as int?) ?? 1;
                final p = (it['price'] as int?) ?? 0;
                final c = (it['cost'] as int?) ?? 0;
                revMap[name] = (revMap[name] ?? 0) + p * q;
                costMap[name] = (costMap[name] ?? 0) + c * q;
                qtyMap[name] = (qtyMap[name] ?? 0) + q;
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
                final dayPurchases = <Map<String, dynamic>>[];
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
                    body = _hubView(allOrders, dayPurchases, shopData);
                  } else if (_homeMode == 1) {
                    body = _greenTablesView(counts, menu, groups, shopData);
                  } else {
                    body = _counterView(menu, groups, shopData);
                  }
                } else if (_bottomTab == 1) {
                  body = _reportPieView(
                      netSales, totalImport, itemStats, dayPurchases);
                } else if (_bottomTab == 2) {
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
                            _bottomTab == 2
                                ? 'LIÊN HỆ QC: $_shopPhone'
                                : 'Bán Hàng • $_shopName',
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
                          if (value == 'toggle_role') {
                            setState(() {
                              _deviceRole = _deviceRole == DeviceRole.host
                                  ? DeviceRole.client
                                  : DeviceRole.host;
                              _deviceId = _deviceRole == DeviceRole.host
                                  ? 'vip_host_01'
                                  : 'vip_client_01';
                            });
                            _recordAudit(
                              'SWITCH_ROLE',
                              _deviceRole.name.toUpperCase(),
                            );
                            return;
                          }
                          if (value == 'sub_device') {
                            if (!widget.isOwner ||
                                !_ensureHostPermission(
                                  context,
                                  'mở máy con',
                                )) {
                              return;
                            }
                            _recordAudit('OPEN_SUB_DEVICE', 'sub_device');
                            _openSubDeviceDialog();
                          } else if (value == 'reset_pin') {
                            _demoClientAction('đổi PIN máy con', 'client_01');
                          } else if (value == 'delete_client') {
                            _demoClientAction('xóa máy con', 'client_01');
                          } else if (value == 'logout') {
                            _recordAudit('LOGOUT', _deviceId);
                            final p = await SharedPreferences.getInstance();
                            await p.remove('actor_pin');
                            await p.remove('shop_code');
                            if (!context.mounted) return;
                            Navigator.pushReplacement(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const GateScreen(),
                              ),
                            );
                          }
                        },
                        itemBuilder: (ctx) => [
                          PopupMenuItem<String>(
                            value: 'toggle_role',
                            child: Text(
                              _deviceRole == DeviceRole.host
                                  ? 'Vai trò: HOST (đổi sang CLIENT)'
                                  : 'Vai trò: CLIENT (đổi sang HOST)',
                            ),
                          ),
                          const PopupMenuDivider(),
                          PopupMenuItem<String>(
                            value: 'sub_device',
                            enabled: widget.isOwner &&
                                StaffPermission.canManageClients(_deviceRole),
                            child: const Row(
                              children: [
                                Icon(Icons.devices, color: Color(0xFF1E88E5)),
                                SizedBox(width: 10),
                                Text('Mở máy con'),
                              ],
                            ),
                          ),
                          PopupMenuItem<String>(
                            value: 'reset_pin',
                            enabled: StaffPermission.canManageClients(
                              _deviceRole,
                            ),
                            child: const Row(
                              children: [
                                Icon(Icons.pin, color: Color(0xFFFB8C00)),
                                SizedBox(width: 10),
                                Text('Đổi PIN máy con'),
                              ],
                            ),
                          ),
                          PopupMenuItem<String>(
                            value: 'delete_client',
                            enabled: StaffPermission.canManageClients(
                              _deviceRole,
                            ),
                            child: const Row(
                              children: [
                                Icon(Icons.delete_outline, color: Colors.red),
                                SizedBox(width: 10),
                                Text('Xóa máy con'),
                              ],
                            ),
                          ),
                          const PopupMenuDivider(),
                          const PopupMenuItem<String>(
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
                    currentIndex: _bottomTab,
                    onTap: (i) => _selectTab(i),
                    items: const [
                      BottomNavigationBarItem(
                          icon: Icon(Icons.home), label: 'Trang chủ'),
                      BottomNavigationBarItem(
                          icon: Icon(Icons.bar_chart), label: 'Báo cáo'),
                      BottomNavigationBarItem(
                          icon: Icon(Icons.menu_book), label: 'Hướng dẫn'),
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
  List<Map<String, dynamic>> orders,
  List<Map<String, dynamic>> purchases,
  Map<String, dynamic> shopData,
) {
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
          _hubBtn(
              Icons.confirmation_number,
              'Thẻ chờ (${_counterHeldOrders.length})',
              const Color(0xFF757575),
              _openCounterHeldOrdersSheet),
        ],
      ),
    );
  }

  Widget _hubBtn(
      IconData icon, String label, Color color, VoidCallback onTap) {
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

  Widget _greenTablesView(Map<String, int> counts, List<dynamic> menu,
      List<dynamic> groups, Map<String, dynamic> shopData) {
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
                      avatar: const Icon(Icons.confirmation_number_outlined,
                          size: 16),
                      label: Text(
                        'Thẻ chờ (${_counterHeldOrders.length})',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      onPressed: _openCounterHeldOrdersSheet,
                    ),
                    const SizedBox(width: 8),
                    ActionChip(
                      avatar: const Icon(Icons.receipt_long_outlined, size: 16),
                      label: const Text(
                        'Lịch sử đơn',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      onPressed: () => _openOrderHistoryScreen(
                        menu: menu,
                        groups: groups,
                        shopData: shopData,
                      ),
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

  Widget _counterView(List<dynamic> menu, List<dynamic> groups,
      Map<String, dynamic> shopData) {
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
                    final m = Map<String, dynamic>.from(filtered[i] as Map);
                    final img = (m['imageUrl'] ?? '').toString();
                    final itemId = (m['id'] ?? m['name'] ?? '').toString();
                    final qty = _counterQtyOf(itemId);

                    return Card(
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => _addCounterItem(m),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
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
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFFF9800),
                                          borderRadius: BorderRadius.circular(12),
                                        ),
                                        child: Text(
                                          '$qty',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w800,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ),
                                    ),
                                  if (qty > 0)
                                    Positioned(
                                      top: 4,
                                      right: 4,
                                      child: Material(
                                        color: Colors.black.withOpacity(0.72),
                                        shape: const CircleBorder(),
                                        child: InkWell(
                                          customBorder: const CircleBorder(),
                                          onTap: () {
                                            final idx = _counterCart.indexWhere(
                                              (e) =>
                                                  (e['id'] ?? '').toString() ==
                                                  itemId,
                                            );
                                            if (idx < 0) return;
                                            setState(() {
                                              final curQty =
                                                  (_counterCart[idx]['qty']
                                                      as int?) ??
                                                  1;
                                              if (curQty <= 1) {
                                                _counterCart.removeAt(idx);
                                              } else {
                                                _counterCart[idx] = {
                                                  ..._counterCart[idx],
                                                  'qty': curQty - 1,
                                                };
                                              }
                                            });
                                          },
                                          child: const SizedBox(
                                            width: 30,
                                            height: 30,
                                            child: Icon(
                                              Icons.remove,
                                              color: Colors.white,
                                              size: 18,
                                            ),
                                          ),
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
                                  Text(
                                    '${m['name']}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    _vnd((m['price'] as int?) ?? 0),
                                    style: const TextStyle(
                                      color: Color(0xFFFF9800),
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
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
        SafeArea(
          top: false,
          child: Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Quầy: ${_counterCart.length} món • ${_vnd(sum)}',
                        style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            color: Color(0xFF1E88E5))),
                    Text('TT: $_paymentMethod',
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _openCounterOrderSummaryScreen(shopData),
                        icon: const Icon(Icons.receipt_long, size: 18),
                        label: const Text('Xem đơn'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFFF9800),
                          foregroundColor: Colors.white,
                        ),
                        onPressed: _saveCounterHeldOrder,
                        icon: const Icon(Icons.save_alt, size: 18),
                        label: const Text('Lưu'),
                      ),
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

  Widget _reportPieView(
  int netSales,
  int totalImport,
  List<Map<String, dynamic>> itemStats,
  List<Map<String, dynamic>> purchases,
) {
    final values = [
      for (int i = 0; i < math.min(6, itemStats.length); i++)
        ((itemStats[i]['revenue'] as int?) ?? 0).toDouble()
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
      sumCost += (raw['cost'] as int?) ?? 0;
    }
    final profit = netSales - sumCost;

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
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
        const SizedBox(height: 8),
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
                for (final m in itemStats)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text('${m['name']} (SL ${m['qty']})',
                        style: const TextStyle(fontWeight: FontWeight.w800)),
                    subtitle: Text(
                        'DT: ${_vnd((m['revenue'] as int?) ?? 0)} • Vốn: ${_vnd((m['cost'] as int?) ?? 0)}'),
                    trailing: Text(
                        'LN: ${_vnd(((m['revenue'] as int?) ?? 0) - ((m['cost'] as int?) ?? 0))}',
                        style: const TextStyle(
                            color: Color(0xFF008A1E),
                            fontWeight: FontWeight.w900)),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _guideImageView() {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Card(
          child: ListTile(
            leading: const Icon(Icons.person, color: Color(0xFFFF9800)),
            title: const Text('1. Tài khoản góc phải trên'),
            subtitle: const Text('Mở máy con hoặc Đăng xuất.'),
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.receipt_long, color: Color(0xFF008A1E)),
            title: const Text('2. Xem đơn & Thanh toán'),
            subtitle: const Text(
                'Tăng giảm +/- từng món; mặc định Tiền mặt, chọn Chuyển khoản mở VietQR.'),
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.print, color: Color(0xFF1E88E5)),
            title: const Text('3. In hóa đơn thủ công'),
            subtitle: const Text(
                'Cài Tên quán, Địa chỉ, ID máy in, K58/K80 trong Thiết lập; chỉ in khi bấm biểu tượng máy in.'),
          ),
        ),
      ],
    );
  }

  Widget _settingsView(List<dynamic> menu, List<dynamic> groups,
      Map<String, dynamic> shopData, Map<String, int> counts) {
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
            leading: const Icon(Icons.qr_code_2, color: Color(0xFF008A1E)),
            title: const Text('Cấu hình VietQR',
                style: TextStyle(fontWeight: FontWeight.w800)),
            subtitle: Text(_bankAccount.isEmpty
                ? 'Chưa nhập STK / Chủ tài khoản'
                : '$_bankName • $_bankAccount • $_bankOwner'),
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
                '$_shopName • K$_printerPaperMm • ${_printerId.isEmpty ? 'Chưa có ID máy in' : _printerId}'),
            trailing: const Icon(Icons.chevron_right),
            onTap: _editPrintConfigDialog,
          ),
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
        for (final raw in menu)
          Builder(builder: (_) {
            final m = Map<String, dynamic>.from(raw as Map);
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
                    'Bán: ${_vnd((m['price'] as int?) ?? 0)} • Vốn: ${_vnd((m['cost'] as int?) ?? 0)}'),
                trailing: IconButton(
                  icon: const Icon(Icons.edit),
                  onPressed: () => _openProductSheet(menu, groups, m),
                ),
              ),
            );
          }),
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
