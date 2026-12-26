import 'package:caresync/data.dart';
import 'package:caresync/main.dart' hide nav;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'helpers.dart';

void main() {
  for (final size in const [Size(320, 640), Size(412, 915), Size(1100, 800)]) {
    testWidgets('every screen renders without overflow at $size', (t) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      db.seed();
      await t.pumpWidget(const CareSync());
      await tap(t, find.text('Log in'));
      final wide = size.width >= 900;
      for (final s in ['Care Recipients', 'Daily Tasks', 'Shift Handovers', 'Observations', 'History', 'Caregivers', 'Settings', 'Reports', 'Dashboard']) {
        wide ? await tap(t, find.text(s)) : await nav(t, s);
        await t.fling(find.byType(ListView).last, const Offset(0, -2500), 4000);
        await t.pumpAndSettle();
        if (s == 'Reports') {
          await show(t, find.text('Copy CSV'));
          await tap(t, find.text('PDF preview'));
          await t.pageBack();
          await t.pumpAndSettle();
          await t.pageBack();
          await t.pumpAndSettle();
        }
      }
      await tap(t, find.byTooltip('Notifications'));
      await tap(t, find.text('Mark all read'));
      expect(db.unread, 0);
    });
  }
}
