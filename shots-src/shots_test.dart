import 'dart:io';
import 'package:automotive_inventory/app/app.dart';
import 'package:automotive_inventory/app/router.dart';
import 'package:automotive_inventory/core/database/app_database.dart';
import 'package:automotive_inventory/core/database/providers.dart';
import 'package:automotive_inventory/core/utils/money.dart';
import 'package:automotive_inventory/features/inventory/inventory_service.dart';
import 'package:automotive_inventory/features/inventory/stock_documents_service.dart';
import 'package:automotive_inventory/features/products/product_repository.dart';
import 'package:automotive_inventory/features/purchasing/purchasing_service.dart';
import 'package:automotive_inventory/features/sales/invoice_draft.dart';
import 'package:automotive_inventory/features/sales/sales_service.dart';
import 'package:automotive_inventory/features/settings/settings_repository.dart';
import 'package:drift/drift.dart' hide isNull, isNotNull, Column;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

int u(num n) => Qty.units(n).milli;
int egp(num n) => Money.fromMajor(n).minor;

Future<void> seed(AppDatabase db) async {
  final products = ProductRepository(db);
  final inv = InventoryService(db);
  final docs = StockDocumentsService(db, inv);
  final sales = SalesService(db, inv);
  final buy = PurchasingService(db, inv);
  await SettingsRepository(db).completeSetup(businessName: 'مخزن تجريبي', currency: 'ج.م');
  final types = await products.watchTypes().first;
  final units = await products.watchUnits().first;
  final brand = await products.addBrand('ماركة أ', 'Brand A');
  final rows = [
    ['شنبر هيونداي إلنترا', 'Piston ring Hyundai Elantra', 'ring', 78.0, 250, 300, 350, 20, 5],
    ['بستم تويوتا كورولا', 'Piston Toyota Corolla', 'piston', 80.5, 620, 720, 800, 12, 4],
    ['شنبر كيا سيراتو', 'Piston ring Kia Cerato', 'ring', 77.0, 240, 290, 340, 3, 5],
    ['بستم نيسان صني', 'Piston Nissan Sunny', 'piston', 76.0, 540, 640, 710, 8, 3],
    ['شنبر ميتسوبيشي لانسر', 'Piston ring Mitsubishi Lancer', 'ring', 75.5, 230, 280, 330, 15, 5],
    ['بستم شيفروليه أفيو', 'Piston Chevrolet Aveo', 'piston', 77.9, 500, 590, 660, 2, 4],
  ];
  final ids = <int>[];
  for (final r in rows) {
    final p = ProductInput()
      ..nameAr = r[0] as String
      ..nameEn = r[1] as String
      ..productTypeId = types.firstWhere((t) => t.kind == r[2], orElse: () => types.first).id
      ..baseUnitId = units.first.id
      ..brandId = brand
      ..diameterMm = r[3] as double
      ..purchasePrice = egp(r[4] as int)
      ..wholesalePrice = egp(r[5] as int)
      ..retailPrice = egp(r[6] as int)
      ..minimumStock = u(r[8] as int);
    final id = await products.saveProduct(p);
    ids.add(id);
    await docs.post(kind: StockDocKind.opening, lines: [StockDocLine(id, u(r[7] as int), unitCost: egp(r[4] as int))], reason: 'رصيد افتتاحي');
  }
  final c1 = await db.into(db.customers).insert(CustomersCompanion.insert(name: 'عميل جملة تجريبي', customerType: const Value('wholesale')));
  Future<void> sell(List<List<int>> lines, {int? cust, required num paid}) async {
    final d = InvoiceDraft(customerId: cust, customerName: cust == null ? null : 'عميل جملة تجريبي', customerType: cust == null ? null : 'wholesale');
    for (final l in lines) {
      final p = (await products.item(ids[l[0]]))!;
      d.addProduct(productId: p.id, name: p.nameAr, sku: p.sku, wholesalePrice: p.wholesalePrice, retailPrice: p.retailPrice, available: p.quantity, quantity: u(l[1]));
    }
    await sales.post(d, initialPayment: (d.grandTotal * paid).round());
  }
  await sell([[0, 4], [1, 2]], cust: c1, paid: 0.5);
  await sell([[4, 1]], paid: 1);
  await sell([[3, 2], [0, 1]], paid: 1);
  await sell([[1, 3]], cust: c1, paid: 0);
  final sup = await buy.saveSupplier(SupplierInput()..name = 'مورد تجريبي');
  await buy.savePurchaseOrder(supplierId: sup, orderDate: DateTime.now(), markOrdered: true, lines: [
    PoLineInput(productId: ids[2], productName: rows[2][0] as String, orderedQuantity: u(10), unitCost: egp(240)),
  ]);
}

void main() {
  testWidgets('shots', (tester) async {
    debugDisableShadows = false;
    tester.view.physicalSize = const Size(1170, 2280);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'), (_) async => Directory.systemTemp.path);
    late AppDatabase db;
    await tester.runAsync(() async {
      for (final f in ['Roboto', 'CupertinoSystemText']) {
        final l = FontLoader(f)..addFont(Future.value(ByteData.sublistView(File('shots_font.ttf').readAsBytesSync())));
        await l.load();
      }
      final icons = Directory(Platform.environment['FLUTTER_ROOT'] ?? '').path;
      final mi = File('$icons/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
      final il = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(mi.readAsBytesSync())));
      await il.load();
      await initializeDateFormatting('ar');
      await initializeDateFormatting('en');
      db = AppDatabase(NativeDatabase.memory());
      await seed(db);
    });
    final container = ProviderContainer(overrides: [
      databaseProvider.overrideWithValue(db),
      initialSetupDoneProvider.overrideWithValue(true),
      startLockedProvider.overrideWithValue(false),
    ]);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const AutoPartsApp()));
    Future<void> settle() async {
      for (var i = 0; i < 25; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
        await tester.pump(const Duration(milliseconds: 60));
      }
    }
    for (final s in {'dashboard': '/', 'products': '/products', 'sales': '/sales', 'inventory': '/inventory', 'reports': '/more/reports'}.entries) {
      container.read(routerProvider).go(s.value);
      await settle();
      await expectLater(find.byType(AutoPartsApp), matchesGoldenFile('out/${s.key}.png'));
    }
    debugDisableShadows = true;
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  }, timeout: const Timeout(Duration(minutes: 3)));
}
