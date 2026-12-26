import 'package:caresync/data.dart';
import 'package:caresync/main.dart' hide nav;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'helpers.dart';

void main() {
  testWidgets('full handover workflow', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    db.seed();
    await t.pumpWidget(const CareSync());
    // Admin: recipient validation, create, invite.
    await tap(t, find.text('Administrator'));
    await nav(t, 'Care Recipients');
    await tap(t, find.text('Recipient'));
    await tap(t, find.text('Save'));
    expect(find.text('Full name is required'), findsOneWidget);
    await t.enterText(field('Full name *'), 'Test Person');
    await t.enterText(field('Emergency contact name *'), 'Contact');
    await t.enterText(field('Emergency contact phone *'), '+91 90000 00000');
    await tap(t, find.text('Save'));
    expect(find.text('Test Person'), findsOneWidget);
    await tap(t, find.text('Test Person'));
    for (final x in ['Today', 'Observations', 'Handovers']) {
      await tap(t, find.widgetWithText(Tab, x));
    }
    await t.pageBack();
    await t.pumpAndSettle();
    await nav(t, 'Caregivers');
    await tap(t, find.text('Invite'));
    await t.enterText(field('Name *'), 'New Carer');
    await t.enterText(field('Email *'), 'new@example.com');
    await tap(t, find.text('Send invitation'));
    expect(db.members.last.status, 'Invited');
    await show(t, find.text('New Carer'));
    await tap(t, find.text('New Carer'));
    await tap(t, find.text('Simulate accepting invitation'));
    expect(db.members.last.status, 'Active');
    await t.pageBack();
    await t.pumpAndSettle();

    // Caregiver: task, completion, skip, observation, handover.
    await user(t);
    expect(db.isAdmin, false);
    await tap(t, find.text('Tasks'));
    await tap(t, find.text('Task'));
    await t.enterText(field('Task title *'), 'Foot massage');
    await tap(t, find.ancestor(of: find.text('Category *'), matching: find.byType(DropdownButtonFormField<String>)));
    await t.tap(find.text('Other').last);
    await t.pumpAndSettle();
    await tap(t, find.text('Save'));
    final made = db.tasks.last;
    expect(made.title, 'Foot massage');
    final walk = db.tasks.firstWhere((x) => x.title == 'Short walk in garden' && sameDay(x.when, DateTime.now()));
    await t.pump(const Duration(seconds: 3));
    await t.pumpAndSettle();
    await show(t, find.text('Short walk in garden'));
    await tap(t, find.text('Short walk in garden'));
    await tap(t, find.text('Skip'));
    await tap(t, find.text('Skip task'));
    expect(find.text('This is required'), findsOneWidget);
    await t.enterText(find.byType(TextField).last, 'Raining');
    await tap(t, find.text('Skip task'));
    expect(walk.status, TaskStatus.skipped);
    await tap(t, find.text('Reopen task'));
    await tap(t, find.text('Complete'));
    await tap(t, find.text('Mark completed'));
    expect(walk.status, TaskStatus.completed);
    await t.pageBack();
    await t.pumpAndSettle();
    await tap(t, find.text('Observe'));
    await tap(t, find.text('Observation'));
    await t.enterText(field('Title *'), 'Laughed a lot');
    await tap(t, find.text('Save observation'));
    expect(find.text('Laughed a lot'), findsOneWidget);
    await tap(t, find.text('Handover'));
    await tap(t, find.text('New'));
    await tap(t, find.text('Create handover'));
    await show(t, find.text('Submit handover'));
    await tap(t, find.text('Submit handover'));
    await tap(t, find.text('Submit'));
    final h = db.handovers.last;
    expect(h.status, HandoverStatus.awaiting);
    expect(h.observations.any((o) => o.title == 'Laughed a lot'), true);

    // Snapshot stays frozen when the task changes later.
    final before = h.tasks.firstWhere((x) => x.title == 'Short walk in garden').status;
    db.setStatus(walk, TaskStatus.pending);
    expect(h.tasks.firstWhere((x) => x.title == 'Short walk in garden').status, before);
    await t.pageBack();
    await t.pumpAndSettle();

    // Incoming admin acknowledges.
    await user(t);
    await tap(t, find.byTooltip('Notifications'));
    await tap(t, find.textContaining('Arjun Sharma submitted the Morning'));
    await tap(t, find.text('Acknowledge receipt'));
    await tap(t, find.text('I have reviewed this handover'));
    expect(h.status, HandoverStatus.acknowledged);
    await tap(t, find.byTooltip('Print view'));
    expect(find.text('Shift handover sheet'), findsOneWidget);
  });
}
