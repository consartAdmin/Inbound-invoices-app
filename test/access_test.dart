import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:consart_entradas/access_gate.dart';
import 'package:consart_entradas/access_page.dart';
import 'package:consart_entradas/access_service.dart';
import 'package:consart_entradas/api_service.dart';

void main() {
  test('accepts only keys in the Consart format', () {
    expect(AccessService.keyPattern.hasMatch('app_12345678000190_${'a' * 40}'), isTrue);
    expect(AccessService.keyPattern.hasMatch('qualquer coisa'), isFalse);
  });

  testWidgets('without a key the app opens on the key screen, with no ERP address', (tester) async {
    SharedPreferences.setMockInitialValues({'token': 'abc'});
    await ApiService.instance.load();
    await AccessService.instance.load();
    await tester.pumpWidget(MaterialApp(home: startPage()));
    expect(find.byType(AccessPage), findsOneWidget);
    expect(find.text('Chave do aplicativo'), findsOneWidget);
    expect(find.textContaining('http'), findsNothing);
    expect(find.byType(BackButton), findsNothing);
  });

  test('not released when the Consart says so; released when it does not know the app', () {
    final a = AccessService.instance;
    a.key = 'app_12345678000190_${'a' * 40}';
    a.apps = {AccessService.appId: {'enabled': false, 'modules': {}}};
    expect(a.released, isFalse);
    a.apps = {AccessService.appId: {'enabled': true, 'modules': {}}};
    expect(a.released, isTrue);
    a.key = null;
    a.apps = null;
  });
}
