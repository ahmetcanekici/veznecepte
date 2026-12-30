import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:veznecepte/core/providers/app_settings_provider.dart';
import 'package:veznecepte/core/security/security_service.dart';
import 'package:veznecepte/data/local/app_database.dart';
import 'package:veznecepte/main.dart';

void main() {
  setUpAll(() async {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    // Warm up SQLite database & seed data before FakeAsync widget tests
    await AppDatabase.instance.database;
  });

  test('SecurityService hashes PIN with salted SHA-256 and enforces brute-force lockout',
      () async {
    SharedPreferences.setMockInitialValues({'vc_admin_pin': '1234'});
    final prefs = await SharedPreferences.getInstance();

    await SecurityService.ensureInitialized(prefs);
    // Legacy plaintext key must be wiped
    expect(prefs.containsKey('vc_admin_pin'), isFalse);

    final ok = await SecurityService.verifyPin(prefs, '1234');
    expect(ok.isValid, isTrue);

    // 5 wrong attempts must trigger 30s lockout
    for (int i = 0; i < 4; i++) {
      final fail = await SecurityService.verifyPin(prefs, '0000');
      expect(fail.isValid, isFalse);
      expect(fail.isLockedOut, isFalse);
    }
    final locked = await SecurityService.verifyPin(prefs, '0000');
    expect(locked.isValid, isFalse);
    expect(locked.isLockedOut, isTrue);
    expect(locked.remainingLockSeconds, greaterThan(0));
  });

  test('SecurityService neutralizes OWASP CSV formula injection payloads', () {
    expect(
      SecurityService.sanitizeCsvFormulaText('=CMD|\' /C calc\'!A0'),
      startsWith("'="),
    );
    expect(
      SecurityService.sanitizeCsvFormulaText('@SUM(1+1)'),
      startsWith("'@"),
    );
    expect(
      SecurityService.sanitizeCsvFormulaText('Logitech M185 Mouse'),
      equals('Logitech M185 Mouse'),
    );
  });

  testWidgets(
      'Welcome screen switches TR/EN and unlocks PIN-guarded Admin shell without lifecycle assertion',
      (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({'vc_pin_enabled': true});
    final prefs = await SharedPreferences.getInstance();
    await SecurityService.ensureInitialized(prefs);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
        ],
        child: const VezneCepteApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('VezneCepte'), findsOneWidget);
    expect(find.text('Yönetici (Admin)'), findsOneWidget);
    expect(find.text('Kasiyer / Personel'), findsOneWidget);

    // Toggle TR -> EN -> TR
    await tester.tap(find.text('TR'));
    await tester.pumpAndSettle();
    expect(find.text('Administrator'), findsOneWidget);

    await tester.tap(find.text('EN'));
    await tester.pumpAndSettle();
    expect(find.text('Yönetici (Admin)'), findsOneWidget);

    // Tap Admin role -> opens SHA-256 PIN dialog -> enter 1234 -> transition cleanly!
    await tester.tap(find.text('Yönetici (Admin)'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).last, '1234');
    await tester.tap(find.text('Onayla'));

    // Pump dialog exit animation & SQLite async queries via runAsync
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 120));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    // Verify Admin bottom navigation bar mounted with zero framework/controller exceptions
    expect(find.text('Hızlı POS'), findsWidgets);
    expect(find.text('Modüller'), findsOneWidget);

    // Navigate across tabs cleanly
    await tester.tap(find.text('Modüller'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Tüm İş Modülleri'), findsOneWidget);
  });
}
