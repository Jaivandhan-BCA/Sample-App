import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'data.dart';
import 'ui.dart';
import 'care.dart';
import 'handover.dart';
import 'reports.dart';

void main() => runApp(const CareSync());

class CareSync extends StatelessWidget {
  const CareSync({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(title: 'CareSync', debugShowCheckedModeBanner: false, theme: appTheme(), home: const LoginPage());
}

void enter(BuildContext c, Member m) {
  db.login(m);
  Navigator.of(c).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const Shell()), (_) => false);
}

void logout(BuildContext c) => Navigator.of(c).pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const LoginPage()), (_) => false);

String? passCheck(String v) => v.length < 6 ? 'Use at least 6 characters' : null;

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final key = GlobalKey<FormState>();
  final email = TextEditingController(text: 'admin@caresync.app'), pass = TextEditingController(text: 'password');
  bool hide = true;
  @override
  void dispose() {
    email.dispose();
    pass.dispose();
    super.dispose();
  }

  Future<void> forgot() async {
    final ok = await go<bool>(context, FormPage('Forgot password', const [F('email', 'Email', req: true, kb: TextInputType.emailAddress, check: emailCheck)], {'email': email.text}, (_) => null, action: 'Continue'));
    if (ok != true || !mounted) return;
    final done = await go<bool>(
        context,
        FormPage('Reset password', const [F('a', 'New password', req: true, secret: true, check: passCheck), F('b', 'Confirm password', req: true, secret: true, check: passCheck)], const {},
            (v) => v['a'] == v['b'] ? null : 'Passwords do not match',
            action: 'Reset password'));
    if (done == true && mounted) toast(context, 'Password reset (mockup). Please log in.');
  }

  Future<void> register() async {
    Member? made;
    await go<bool>(
        context,
        FormPage('Create account', const [
          F('name', 'Full name', req: true),
          F('house', 'Household name', req: true),
          F('email', 'Email', req: true, kb: TextInputType.emailAddress, check: emailCheck),
          F('pass', 'Password', req: true, secret: true, check: passCheck),
        ], const {}, (v) {
          if (db.members.any((m) => m.email.toLowerCase() == (v['email'] as String).toLowerCase())) return 'An account with this email exists';
          made = Member(db.newId(), v['name'], v['email'], '', true, 'Active', {for (final r in db.recipients) r.id});
          db.members.add(made!);
          db.household = v['house'];
          return null;
        }, action: 'Create account'));
    if (made != null && mounted) enter(context, made!);
  }

  void submit() {
    if (!key.currentState!.validate()) return;
    final m = db.activeMembers.where((m) => m.email.toLowerCase() == email.text.trim().toLowerCase()).firstOrNull;
    if (m == null) return toast(context, 'No active account with that email');
    enter(context, m);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      body: SafeArea(
          child: Center(
              child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 420),
                      child: Form(
                          key: key,
                          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                            const Icon(Icons.volunteer_activism, size: 56, color: teal),
                            const SizedBox(height: 10),
                            const Text('CareSync', textAlign: TextAlign.center, style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, color: ink)),
                            const Text('Care task handover for families', textAlign: TextAlign.center, style: sub),
                            const SizedBox(height: 28),
                            TextFormField(controller: email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email'), validator: (v) => emailCheck(v ?? '')),
                            const SizedBox(height: 12),
                            TextFormField(
                                controller: pass,
                                obscureText: hide,
                                decoration: InputDecoration(
                                    labelText: 'Password', suffixIcon: IconButton(tooltip: 'Show password', onPressed: () => setState(() => hide = !hide), icon: Icon(hide ? Icons.visibility_outlined : Icons.visibility_off_outlined))),
                                validator: (v) => passCheck(v ?? '')),
                            Align(alignment: Alignment.centerRight, child: TextButton(onPressed: forgot, child: const Text('Forgot password?'))),
                            FilledButton(onPressed: submit, child: const Text('Log in')),
                            const SizedBox(height: 10),
                            OutlinedButton(onPressed: register, child: const Text('Create account')),
                            const SizedBox(height: 24),
                            const Text('Try the demo as', textAlign: TextAlign.center, style: sub),
                            const SizedBox(height: 8),
                            Row(children: [
                              Expanded(child: OutlinedButton(onPressed: () => enter(context, db.members[0]), child: const Text('Administrator'))),
                              const SizedBox(width: 10),
                              Expanded(child: OutlinedButton(onPressed: () => enter(context, db.members[1]), child: const Text('Caregiver'))),
                            ]),
                          ])))))));
}

const nav = [
  ('Dashboard', Icons.space_dashboard_outlined),
  ('Care Recipients', Icons.elderly),
  ('Daily Tasks', Icons.checklist),
  ('Shift Handovers', Icons.swap_horiz),
  ('Observations', Icons.visibility_outlined),
  ('History', Icons.history),
  ('Caregivers', Icons.group_outlined),
  ('Settings', Icons.settings_outlined),
];

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int i = 0;
  final sk = GlobalKey<ScaffoldState>();
  void to(int x) => setState(() => i = x);

  Widget menu(bool wide) => SafeArea(
          child: ListView(padding: const EdgeInsets.all(12), children: [
        ListTile(leading: const Icon(Icons.volunteer_activism, color: teal), title: const Text('CareSync', style: TextStyle(fontWeight: FontWeight.w800)), subtitle: Text(db.household)),
        const Divider(),
        for (var x = 0; x < nav.length; x++)
          ListTile(
              leading: Icon(nav[x].$2),
              title: Text(nav[x].$1),
              selected: x == i,
              selectedTileColor: const Color(0xFFEFF6FF),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              onTap: () {
                if (!wide) Navigator.pop(context);
                to(x);
              }),
        const Divider(),
        ListTile(
            leading: const Icon(Icons.bar_chart),
            title: const Text('Reports'),
            onTap: () {
              if (!wide) Navigator.pop(context);
              go(context, const ReportsPage());
            }),
      ]));

  void addMenu(BuildContext c) => showModalBottomSheet<void>(
      context: c,
      backgroundColor: Colors.white,
      builder: (x) => SafeArea(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
            const SizedBox(height: 8),
            for (final (icon, label, f) in [(Icons.swap_horiz, 'Create handover', () => newHandover(c)), (Icons.schedule, 'Schedule shift', () => editShift(c))])
              ListTile(
                  leading: Icon(icon),
                  title: Text(label),
                  onTap: () {
                    Navigator.pop(x);
                    f();
                  }),
          ])));

  @override
  Widget build(BuildContext context) => Live((c) {
        final wide = MediaQuery.sizeOf(c).width >= 900;
        final page = switch (i) {
          0 => DashboardView(to),
          1 => const RecipientsView(),
          2 => const TasksView(),
          3 => const HandoversView(),
          4 => const ObservationsView(),
          5 => const HistoryView(),
          6 => const CaregiversView(),
          _ => const SettingsView(),
        };
        final (String, VoidCallback)? fab = switch (i) {
          0 || 4 => ('Observation', () => newObservation(c)),
          1 when db.isAdmin => ('Recipient', () => editRecipient(c)),
          2 => ('Task', () => editTask(c)),
          3 => ('New', () => addMenu(c)),
          6 when db.isAdmin => ('Invite', () => editMember(c)),
          _ => null
        };
        const bottom = [0, 2, 3, 4];
        return PopScope(
            canPop: i == 0,
            onPopInvokedWithResult: (did, _) {
              if (!did) to(0);
            },
            child: Scaffold(
                key: sk,
                drawer: wide ? null : Drawer(backgroundColor: Colors.white, child: menu(false)),
                appBar: AppBar(titleSpacing: wide ? 16 : 0, title: Text(nav[i].$1), actions: [
                  IconButton(
                      tooltip: 'Notifications',
                      onPressed: () => go(c, const NotificationsPage()),
                      icon: Badge(isLabelVisible: db.unread > 0, label: Text('${db.unread}'), child: const Icon(Icons.notifications_outlined))),
                  PopupMenuButton<int>(
                      tooltip: 'Account',
                      icon: Avatar(db.me!.name, size: 34),
                      onSelected: (x) {
                        if (x == 0) editProfile(c);
                        if (x == 1) enter(c, db.me == db.members[0] ? db.members[1] : db.members[0]);
                        if (x == 2) logout(c);
                      },
                      itemBuilder: (_) => [
                            PopupMenuItem(enabled: false, child: Text('${db.me!.name}\n${db.isAdmin ? 'Administrator' : 'Caregiver'}', style: const TextStyle(color: ink))),
                            const PopupMenuItem(value: 0, child: Text('Edit profile')),
                            const PopupMenuItem(value: 1, child: Text('Switch demo user')),
                            const PopupMenuItem(value: 2, child: Text('Log out')),
                          ]),
                  const SizedBox(width: 6),
                ]),
                floatingActionButton: fab == null ? null : FloatingActionButton.extended(backgroundColor: blue, foregroundColor: Colors.white, onPressed: fab.$2, icon: const Icon(Icons.add), label: Text(fab.$1)),
                bottomNavigationBar: wide
                    ? null
                    : NavigationBar(
                        backgroundColor: Colors.white,
                        selectedIndex: bottom.contains(i) ? bottom.indexOf(i) : 4,
                        onDestinationSelected: (x) => x == 4 ? sk.currentState!.openDrawer() : to(bottom[x]),
                        destinations: const [
                            NavigationDestination(icon: Icon(Icons.space_dashboard_outlined), label: 'Home'),
                            NavigationDestination(icon: Icon(Icons.checklist), label: 'Tasks'),
                            NavigationDestination(icon: Icon(Icons.swap_horiz), label: 'Handover'),
                            NavigationDestination(icon: Icon(Icons.visibility_outlined), label: 'Observe'),
                            NavigationDestination(icon: Icon(Icons.menu), label: 'More'),
                          ]),
                body: Row(children: [
                  if (wide) Material(color: Colors.white, child: SizedBox(width: 250, child: menu(true))),
                  Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    if (i != 1 && i != 6 && i != 7)
                      Padding(
                          padding: const EdgeInsets.fromLTRB(16, 8, 0, 0),
                          child: Chips<String>({'': 'All recipients', for (final r in db.myRecipients) r.id: r.name}, db.selected, (v) {
                            db.selected = v;
                            db.changed();
                          })),
                    Expanded(child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 960), child: page)))
                  ])),
                ])));
      });
}

void editProfile(BuildContext c) => go(
    c,
    FormPage('My profile', const [F('name', 'Name', req: true), F('email', 'Email', req: true, kb: TextInputType.emailAddress, check: emailCheck), F('phone', 'Phone number', kb: TextInputType.phone, check: phoneCheck)],
        {'name': db.me!.name, 'email': db.me!.email, 'phone': db.me!.phone}, (v) {
      db.me!
        ..name = v['name']
        ..email = v['email']
        ..phone = v['phone'] ?? '';
      db.changed();
      toast(c, 'Profile updated');
      return null;
    }));

// ---------- Dashboard ----------
class Clock extends StatefulWidget {
  const Clock({super.key});
  @override
  State<Clock> createState() => _ClockState();
}

class _ClockState extends State<Clock> {
  Timer? t;
  @override
  void initState() {
    super.initState();
    t = Timer.periodic(const Duration(seconds: 15), (_) => setState(() {}));
  }

  @override
  void dispose() {
    t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final n = DateTime.now();
    return Text('${wdays[n.weekday - 1]}, ${fDate(n)} · ${fTime(n)}', style: const TextStyle(color: Colors.white));
  }
}

class DashboardView extends StatefulWidget {
  final ValueChanged<int> to;
  const DashboardView(this.to, {super.key});
  @override
  State<DashboardView> createState() => _DashboardViewState();
}

class _DashboardViewState extends State<DashboardView> {
  DateTime day = dayOf(DateTime.now());
  Widget tile(String label, int v, IconData i, Color c, VoidCallback f) => Panel(
      onTap: f,
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [Icon(i, color: c, size: 20), const SizedBox(width: 8), Text('$v', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700))]),
        const SizedBox(height: 2),
        Text(label, style: sub, maxLines: 1, overflow: TextOverflow.ellipsis),
      ]));

  Widget urgentRow(IconData i, String t, bool overdue, Widget page) => Panel(
      border: red.withValues(alpha: .4),
      onTap: () => go(context, page),
      child: Row(children: [Icon(i, color: red), const SizedBox(width: 10), Expanded(child: Text(t, style: title)), if (overdue) const Tag('Overdue', red)]));

  @override
  Widget build(BuildContext context) => Live((c) {
        final to = widget.to;
        final ts = db.tasksOn(day);
        int n(TaskStatus s) => ts.where((t) => t.status == s).length;
        final open = ts.where((t) => t.open).toList();
        final urgentT = open.where((t) => t.priority == Priority.urgent).toList();
        final urgentO = db.myObservations.where((o) => o.priority == Priority.urgent && sameDay(o.at, day)).toList();
        final shifts = db.myShifts;
        final wait = db.myHandovers.where((h) => h.status == HandoverStatus.awaiting || h.status == HandoverStatus.submitted).length;
        final done = n(TaskStatus.completed);
        final tiles = [
          tile('Recipients', db.myRecipients.length, Icons.elderly, blue, () => to(1)),
          tile('Caregivers', db.activeMembers.length, Icons.group_outlined, blue, () => to(6)),
          tile('Scheduled tasks', ts.length, Icons.event_note, blue, () => to(2)),
          tile('Completed', done, Icons.check_circle, green, () => to(2)),
          tile('Still open', open.length, Icons.schedule, amber, () => to(2)),
          tile('Skipped', n(TaskStatus.skipped), Icons.do_not_disturb_on_outlined, slate, () => to(2)),
          tile('Active shifts', shifts.where((s) => s.status == 'Active').length, Icons.badge_outlined, teal, () => to(3)),
          tile('To acknowledge', wait, Icons.hourglass_top, amber, () => to(3)),
        ];
        return ListView(padding: pad.copyWith(top: 4), children: [
          Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), gradient: const LinearGradient(colors: [blue, Color(0xFF0F766E)])),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Hello, ${db.me!.name.split(' ').first}', style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                const Clock(),
                const SizedBox(height: 14),
                ClipRRect(borderRadius: BorderRadius.circular(8), child: LinearProgressIndicator(value: ts.isEmpty ? 0 : done / ts.length, minHeight: 8, color: Colors.white, backgroundColor: Colors.white30)),
                const SizedBox(height: 6),
                Text('$done of ${ts.length} tasks completed ${sameDay(day, DateTime.now()) ? 'today' : 'on ${fDate(day)}'}', style: const TextStyle(color: Colors.white)),
              ])),
          Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                  onPressed: () async {
                    final p = await showDatePicker(context: c, initialDate: day, firstDate: DateTime(2020), lastDate: DateTime(2100));
                    if (p != null) setState(() => day = dayOf(p));
                  },
                  icon: const Icon(Icons.calendar_today, size: 18),
                  label: Text('Showing ${fDay(day)}'))),
          if (urgentT.isNotEmpty || urgentO.isNotEmpty) const Heading('Urgent reminders'),
          for (final t in urgentT) urgentRow(Icons.warning_amber, '${t.title} · ${fTime(t.when)}', t.overdue, TaskPage(t)),
          for (final o in urgentO) urgentRow(Icons.visibility_outlined, o.title, false, ObsPage(o)),
          const SizedBox(height: 4),
          LayoutBuilder(builder: (c, b) {
            final k = b.maxWidth > 640 ? 4 : 2;
            return Wrap(spacing: 10, children: [for (final t in tiles) SizedBox(width: (b.maxWidth - 10 * (k - 1)) / k - .01, child: t)]);
          }),
          Heading('Shifts', action: 'View all', onAction: () => to(3)),
          for (final st in ['Active', 'Upcoming'])
            if (shifts.any((s) => s.status == st)) ShiftCard(shifts.firstWhere((s) => s.status == st)),
          if (!shifts.any((s) => s.status != 'Ended')) const Empty(Icons.schedule, 'No current or upcoming shifts'),
          const Heading('Tasks completed per day'),
          Panel(child: WeekChart(day)),
          Heading('Upcoming tasks', action: 'View all', onAction: () => to(2)),
          if (open.isEmpty) const Empty(Icons.task_alt, 'Nothing left to do'),
          for (final t in open.take(3)) TaskCard(t),
          Heading('Recent observations', action: 'View all', onAction: () => to(4)),
          for (final o in db.myObservations.take(2)) ObsCard(o),
          Heading('Recent handovers', action: 'View all', onAction: () => to(5)),
          for (final h in db.myHandovers.where((h) => h.status != HandoverStatus.draft).take(2)) HandoverCard(h),
        ]);
      });
}

/// Percent of scheduled tasks completed per day. Tap or hover a bar for counts.
class WeekChart extends StatelessWidget {
  final DateTime end;
  const WeekChart(this.end, {super.key});
  @override
  Widget build(BuildContext context) => SizedBox(height: 160, child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [for (var i = -6; i <= 0; i++) Expanded(child: bar(addDays(end, i), i == 0))]));

  Widget bar(DateTime d, bool last) {
    final ts = db.tasksOn(d);
    final k = ts.where((t) => t.status == TaskStatus.completed).length;
    final p = ts.isEmpty ? 0.0 : k / ts.length;
    return Tooltip(
        triggerMode: TooltipTriggerMode.tap,
        message: '${fDay(d)}: $k of ${ts.length} completed',
        child: ColoredBox(
            color: Colors.transparent,
            child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
              Text('${(p * 100).round()}%', style: const TextStyle(fontSize: 11, color: muted)),
              const SizedBox(height: 4),
              Container(width: 22, height: 100 * p, decoration: const BoxDecoration(color: blue, borderRadius: BorderRadius.vertical(top: Radius.circular(4)))),
              Container(height: 1, color: line),
              const SizedBox(height: 6),
              Text(wdays[d.weekday - 1], style: TextStyle(fontSize: 12, color: last ? ink : muted, fontWeight: last ? FontWeight.w700 : FontWeight.w400)),
            ])));
  }
}

// ---------- Notifications ----------
class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});
  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  bool un = false;

  void open(BuildContext c, Notif n) {
    n.read = true;
    db.changed();
    final h = db.handovers.where((h) => h.id == n.refId).firstOrNull;
    final o = db.observations.where((o) => o.id == n.refId).firstOrNull;
    final t = db.tasks.where((t) => t.id == n.refId).firstOrNull;
    if (h != null) openHandover(c, h);
    if (o != null) go(c, ObsPage(o));
    if (t != null) go(c, TaskPage(t));
  }

  @override
  Widget build(BuildContext context) => LivePage(
      'Notifications',
      (c) {
        final l = db.myNotifs.where((n) => !un || !n.read).toList();
        return ListView(padding: pad, children: [
          Chips<bool>({false: 'All', true: 'Unread (${db.unread})'}, un, (v) => setState(() => un = v)),
          if (l.isEmpty) const Empty(Icons.notifications_none, 'No notifications'),
          for (final n in l)
            Panel(
                onTap: () => open(c, n),
                border: n.read ? null : const Color(0xFF93C5FD),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(switch (n.kind) { 'handover' => Icons.swap_horiz, 'obs' => Icons.visibility_outlined, 'task' => Icons.checklist, _ => Icons.mail_outline }, color: blue),
                  const SizedBox(width: 12),
                  Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start, children: [Text(n.title, style: title.copyWith(fontWeight: n.read ? FontWeight.w500 : FontWeight.w700)), Text(n.body), Text(fDT(n.at), style: sub)])),
                  if (!n.read) const Icon(Icons.circle, size: 10, color: blue),
                ])),
        ]);
      },
      actions: (c) => [
            TextButton(
                onPressed: () {
                  for (final n in db.myNotifs) {
                    n.read = true;
                  }
                  db.changed();
                },
                child: const Text('Mark all read'))
          ]);
}

// ---------- Settings ----------
class SettingsView extends StatelessWidget {
  const SettingsView({super.key});
  Widget row(IconData i, String t, String s, VoidCallback f) => Panel(
      onTap: f,
      child: Row(children: [
        Icon(i, color: blue),
        const SizedBox(width: 14),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t, style: title), Text(s, style: sub)])),
        const Icon(Icons.chevron_right, color: muted)
      ]));

  @override
  Widget build(BuildContext context) => Live((c) => ListView(padding: pad, children: [
        row(Icons.person_outline, 'My profile', db.me!.email, () => editProfile(c)),
        if (db.isAdmin)
          row(Icons.home_outlined, 'Household', db.household, () async {
            final t = await askText(c, 'Household name', 'Name *', 'Save', req: true, init: db.household);
            if (t == null) return;
            db.household = t;
            db.changed();
          }),
        row(Icons.category_outlined, 'Care categories', '${db.categories.where((k) => k.enabled).length} enabled', () => go(c, const CategoriesPage())),
        row(Icons.bar_chart, 'Reports', 'Care summaries and export preview', () => go(c, const ReportsPage())),
        if (db.isAdmin)
          row(Icons.fact_check_outlined, 'Audit log', '${db.audit.length} entries',
              () => go(c, LivePage('Audit log', (_) => ListView(padding: pad, children: [Panel(child: Timeline([for (final a in db.audit) (a.what, '${a.who} · ${fDT(a.at)}')]))])))),
        row(Icons.logout, 'Log out', 'Return to the login screen', () => logout(c)),
        const Padding(padding: EdgeInsets.all(12), child: Text('CareSync mockup. Sample data only; changes reset when the app closes.', textAlign: TextAlign.center, style: sub)),
      ]));
}
