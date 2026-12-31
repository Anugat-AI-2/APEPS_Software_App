import 'package:apeps/mobile/components.dart';
import 'package:apeps/mobile/roles.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const phones = [
  ('a usual phone', Size(412, 892), 1.0),
  ('a small phone', Size(320, 640), 1.0),
  ('large text', Size(360, 740), 1.6),
];

/// Without the real font every letter is a wide square and nothing fits.
Future<void> loadFont() async {
  for (final name in const ['Figtree', 'Gabarito']) {
    final font = FontLoader(name)..addFont(rootBundle.load('assets/fonts/$name.ttf'));
    await font.load();
  }
}

void phone(WidgetTester tester, Size size, double textScale) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

Future<void> tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder.first);
  await tester.pumpAndSettle();
  await tester.tap(finder.first);
  await tester.pumpAndSettle();
}

Future<void> tab(WidgetTester tester, String name) => tap(
    tester,
    find.descendant(
        of: find.byType(FloatingBar), matching: find.text(name)));

Future<void> viewAs(WidgetTester tester, AppRole role) async {
  await tab(tester, 'Home');
  await tap(tester, find.text('View as'));
  await tap(tester, find.text(role.about));
}
