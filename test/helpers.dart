import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f.first);
  await t.pumpAndSettle();
  await t.tap(f.first);
  await t.pumpAndSettle();
}

Future<void> show(WidgetTester t, Finder f) async {
  await t.scrollUntilVisible(f, 250, scrollable: find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).last, maxScrolls: 60);
  await t.pumpAndSettle();
}

Future<void> nav(WidgetTester t, String s) async {
  await tap(t, find.text('More'));
  await tap(t, find.descendant(of: find.byType(Drawer), matching: find.text(s)));
}

Future<void> user(WidgetTester t) async {
  await tap(t, find.byTooltip('Account'));
  await tap(t, find.text('Switch demo user'));
}

Finder field(String l) => find.ancestor(of: find.text(l), matching: find.byType(TextFormField));

