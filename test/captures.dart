// Captures d'écran de la fiche App Store. Lancer : flutter test test/captures.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:emv/screens/assistant.dart';
import 'package:emv/data.dart';
import 'package:emv/expenses/expense.dart';
import 'package:emv/expenses/expense_store.dart';
import 'package:emv/expenses/expenses_screen.dart';
import 'package:emv/lights/light_assets.dart';
import 'package:emv/lights/lights_screen.dart';
import 'package:emv/main.dart';
import 'package:emv/maintenance/maintenance_entry.dart';
import 'package:emv/maintenance/maintenance_screen.dart';
import 'package:emv/precheck/precheck_assets.dart';
import 'package:emv/precheck/precheck_screen.dart';
import 'package:emv/screens/faults.dart';
import 'package:emv/screens/views.dart';
import 'package:emv/state.dart';
import 'package:emv/widgets/part_sheet.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _cadre = GlobalKey();

Future<void> chargerPolices() async {
  final dir = '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
  Future<ByteData> f(String n) async =>
      ByteData.sublistView(await File('$dir/$n').readAsBytes());
  for (final famille in [
    'Roboto', '.SF UI Text', '.SF UI Display', 'CupertinoSystemText', 'CupertinoSystemDisplay', 'FlutterTest', 'Ahem',
  ]) {
    final l = FontLoader(famille);
    for (final n in ['Roboto-Regular.ttf', 'Roboto-Medium.ttf', 'Roboto-Bold.ttf', 'Roboto-Black.ttf']) {
      l.addFont(f(n));
    }
    await l.load();
  }
  await (FontLoader('MaterialIcons')..addFont(f('MaterialIcons-Regular.otf'))).load();
}

Future<void> photo(WidgetTester tester, String nom) async {
  await tester.runAsync(() async {
    final b = _cadre.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: 3);
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    final out = File('sortie/$nom.png')..createSync(recursive: true);
    out.writeAsBytesSync(png!.buffer.asUint8List());
  });
}

void main() {
  late AppData data;
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await chargerPolices();
    data = await AppData.load(rootBundle);
    await sharedChatbotEngine();
    await loadLights();
    await loadPrecheck();
  });

  void scene(String nom, Future<void> Function(WidgetTester, AppState) agir) {
    testWidgets(nom, (tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      debugDisableShadows = false;
      tester.view.physicalSize = const Size(1290, 2796);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({'disclaimer.accepted': true});
      final s = AppState(data, await SharedPreferences.getInstance());
      final clios = data.searchVehicles('clio', limit: 400).toList();
      final v = clios.firstWhere(
          (v) => v.title.endsWith('Clio IV') && v.subtitle.contains('Essence'),
          orElse: () => clios.first);
      await s.setVehicle(v);
      await s.setOdometer(v.id, 86400);
      final now = DateTime.now();
      DateTime j(int n) => DateTime(now.year, now.month, now.day - n);
      for (final e in [
        MaintenanceEntry(id: 'a', vehicleKey: v.id, date: j(24), title: 'Vidange et filtre à huile', km: 85200, cost: 89, reminderKm: 100200),
        MaintenanceEntry(id: 'b', vehicleKey: v.id, date: j(130), title: 'Plaquettes avant', km: 78900, cost: 145),
        MaintenanceEntry(id: 'c', vehicleKey: v.id, date: j(210), title: 'Batterie', km: 74100, cost: 119),
        MaintenanceEntry(id: 'd', vehicleKey: v.id, date: j(330), title: 'Deux pneus avant', km: 69500, cost: 168),
      ]) {
        await s.saveMaintenance(e);
      }
      final store = ExpenseStore.of(s.prefs);
      for (final (i, c, cents, n, km) in [
        (0, ExpenseCategory.fuel, 6240, 6, 86100), (1, ExpenseCategory.fuel, 5890, 31, 84800),
        (2, ExpenseCategory.parts, 14500, 130, 78900), (3, ExpenseCategory.labor, 8900, 24, 85200),
        (4, ExpenseCategory.insurance, 4150, 12, 85900), (5, ExpenseCategory.inspection, 7800, 95, 80600),
        (6, ExpenseCategory.fuel, 6015, 58, 83400),
      ]) {
        await store.save(Expense(id: 'x$i', vehicleId: v.id, date: j(n), category: c, cents: cents, km: km));
      }
      await tester.pumpWidget(RepaintBoundary(key: _cadre, child: EmvApp(state: s)));
      await tester.pumpAndSettle();
      await agir(tester, s);
      await tester.pumpAndSettle();
      await photo(tester, nom);
      debugDefaultTargetPlatformOverride = null;
      debugDisableShadows = true;
    });
  }

  Future<void> ouvrir(WidgetTester t, Widget w) async {
    t.state<NavigatorState>(find.byType(Navigator).first)
        .push(MaterialPageRoute<void>(builder: (_) => w));
    await t.pumpAndSettle();
  }

  scene('1-accueil', (t, s) async {});
  scene('2-voyants', (t, s) => ouvrir(t, const LightsScreen()));
  scene('3-code', (t, s) => ouvrir(t, DtcScreen(dtc: data.dtcs.firstWhere((d) => d.code == 'P0301'))));
  scene('4-vue', (t, s) async {
    s.selectTab(AppTab.views);
    final views = s.availableViews;
    s.openView(views.firstWhere((v) => v.id.contains('brakes'), orElse: () => views.first).id);
  });
  scene('4b-vue', (t, s) async {
    s.selectTab(AppTab.views);
    s.openView(s.availableViews.first.id);
  });
  scene('4c-plein', (t, s) async => ouvrir(t, FullScreenView(view: s.availableViews.first)));
  scene('4d-reference', (t, s) async {
    await s.setPartReference('oil-filter', 'EXEMPLE 123');
    await ouvrir(t, const Scaffold(body: PartSheet(slug: 'oil-filter')));
  });
  scene('5-diagnostic', (t, s) async => s.selectTab(AppTab.faults));
  scene('6-carnet', (t, s) => ouvrir(t, MaintenanceScreen(vehicle: s.current!)));
  scene('7-depenses', (t, s) => ouvrir(t, ExpensesScreen(vehicle: s.current!)));
  scene('8-controle', (t, s) => ouvrir(t, PrecheckScreen(vehicle: s.saved.first)));
  scene('9-assistant', (t, s) async => s.selectTab(AppTab.assistant));
}
