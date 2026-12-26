import 'package:material_ui/material_ui.dart';
import 'data.dart';
import 'ui.dart';
import 'handover.dart';

Map<String, String> recOptions() => {for (final r in db.myRecipients) r.id: r.name};
String defaultRec() => db.selected.isNotEmpty ? db.selected : db.myRecipients.firstOrNull?.id ?? '';

// ---------- Tasks ----------
void editTask(BuildContext c, {CareTask? t, String? rid}) {
  final now = DateTime.now();
  final start = t?.when ?? DateTime(now.year, now.month, now.day, now.hour + 1);
  go(
      c,
      FormPage(t == null ? 'New task' : 'Edit task', [
        const F('title', 'Task title', req: true),
        const F('desc', 'Description', lines: 2),
        F('rec', 'Care recipient', type: FT.pick, req: true, options: recOptions()),
        F('cat', 'Category', type: FT.pick, req: true, options: {for (final x in db.categories.where((x) => x.enabled || x.id == t?.categoryId)) x.id: x.name}),
        const F('date', 'Scheduled date', type: FT.date),
        const F('time', 'Scheduled time', type: FT.time),
        F('who', 'Assigned caregiver', type: FT.pick, options: {'': 'Unassigned', for (final m in db.activeMembers) m.id: m.name}),
        F('pri', 'Priority', type: FT.pick, options: {for (final p in Priority.values) p.name: priorityLabel(p)}),
        if (t == null) const F('rep', 'Repeat', type: FT.pick, options: {'None': 'Does not repeat', 'Daily': 'Daily', 'Weekly': 'Weekly', 'Custom': 'Custom days'}),
        F('days', 'Repeat on', type: FT.multi, options: {for (var i = 0; i < 7; i++) '${i + 1}': wdays[i]}, showIf: (v) => t == null && v['rep'] == 'Custom'),
        const F('ins', 'Additional instructions', lines: 2),
      ], {
        'title': t?.title,
        'desc': t?.desc,
        'rec': t?.recipientId ?? rid ?? defaultRec(),
        'cat': t?.categoryId,
        'date': start,
        'time': start,
        'who': t?.assigneeId ?? db.me!.id,
        'pri': (t?.priority ?? Priority.normal).name,
        'rep': 'None',
        'days': <String>{},
        'ins': t?.instructions,
      }, (v) {
        final d = v['date'] as DateTime, h = v['time'] as DateTime;
        final when = DateTime(d.year, d.month, d.day, h.hour, h.minute);
        final who = v['who'] as String? ?? '';
        if (who.isNotEmpty && !db.team(v['rec']).any((m) => m.id == who)) return '${db.nameOf(who)} is not assigned to ${db.rec(v['rec']).name}';
        void fill(CareTask x) {
          x.title = v['title'];
          x.desc = v['desc'] ?? '';
          x.recipientId = v['rec'];
          x.categoryId = v['cat'];
          x.assigneeId = who;
          x.priority = Priority.values.byName(v['pri']);
          x.instructions = v['ins'] ?? '';
        }

        if (t != null) {
          fill(t);
          t.when = when;
          t.history.insert(0, Activity(db.me!.name, 'Edited task', DateTime.now()));
        } else {
          final rep = v['rep'] as String, days = v['days'] as Set<String>;
          if (rep == 'Custom' && days.isEmpty) return 'Choose at least one day to repeat on';
          final offsets = switch (rep) {
            'Daily' => [for (var i = 0; i < 14; i++) i],
            'Weekly' => [0, 7, 14, 21],
            'Custom' => [
                for (var i = 0; i < 28; i++)
                  if (days.contains('${addDays(when, i).weekday}')) i
              ],
            _ => [0]
          };
          for (final o in offsets) {
            final x = CareTask(db.newId(), '', '', '', '', addDays(when, o), recurrence: rep);
            fill(x);
            x.history.add(Activity(db.me!.name, 'Created task', DateTime.now()));
            db.tasks.add(x);
          }
          if (who.isNotEmpty) db.notifs.add(Notif('task', 'New task assigned', '${v['title']} – ${fDT(when)}', DateTime.now(), recipientId: v['rec'], refId: db.tasks.last.id, forUser: who));
        }
        db.log('Task "${v['title']}" saved');
        db.changed();
        toast(c, 'Task saved');
        return null;
      }));
}

Future<void> completeTask(BuildContext c, CareTask t) async {
  final n = await askText(c, 'Complete "${t.title}"', 'Notes or observations (optional)', 'Mark completed');
  if (n == null) return;
  db.setStatus(t, TaskStatus.completed, note: n);
  if (c.mounted) toast(c, 'Task completed');
}

Future<void> skipTask(BuildContext c, CareTask t) async {
  final n = await askText(c, 'Skip "${t.title}"', 'Reason *', 'Skip task', req: true, info: 'The reason is included in the shift handover.');
  if (n == null) return;
  db.setStatus(t, TaskStatus.skipped, reason: n);
  if (c.mounted) toast(c, 'Task skipped');
}

class TaskCard extends StatelessWidget {
  final CareTask t;
  const TaskCard(this.t, {super.key});
  @override
  Widget build(BuildContext context) {
    final k = db.cat(t.categoryId);
    return Panel(
        onTap: () => go(context, TaskPage(t)),
        border: t.open && t.priority == Priority.urgent ? red.withValues(alpha: .4) : null,
        padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
        child: Row(children: [
          Container(padding: const EdgeInsets.all(9), decoration: BoxDecoration(color: k.color.withValues(alpha: .1), borderRadius: BorderRadius.circular(12)), child: Icon(k.icon, color: k.color, size: 22)),
          const SizedBox(width: 12),
          Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t.title, style: title),
            const SizedBox(height: 2),
            Text('${fTime(t.when)} · ${db.rec(t.recipientId).name}', style: sub),
            Text(db.nameOf(t.assigneeId), style: sub),
            const SizedBox(height: 6),
            Wrap(spacing: 6, runSpacing: 4, children: [statusBadge(t.status), if (t.overdue) const Tag('Overdue', red, icon: Icons.alarm), if (t.priority != Priority.normal) priorityBadge(t.priority)]),
          ])),
          if (t.open)
            IconButton(
                tooltip: 'Complete',
                iconSize: 32,
                constraints: const BoxConstraints(minWidth: 52, minHeight: 52),
                onPressed: () => completeTask(context, t),
                icon: const Icon(Icons.radio_button_unchecked, color: teal))
          else
            SizedBox(width: 52, child: Icon(statusIcon(t.status), color: statusColor(t.status), size: 30)),
        ]));
  }
}

class TasksView extends StatefulWidget {
  const TasksView({super.key});
  @override
  State<TasksView> createState() => _TasksViewState();
}

class _TasksViewState extends State<TasksView> {
  DateTime day = dayOf(DateTime.now());
  String q = '', cat = '';
  TaskStatus? st;
  @override
  Widget build(BuildContext context) => Live((c) {
        final all = db.tasksOn(day);
        final list = all.where((t) => (st == null || t.status == st) && (cat.isEmpty || t.categoryId == cat) && t.title.toLowerCase().contains(q)).toList();
        final monday = addDays(day, 1 - day.weekday);
        return ListView(padding: pad.copyWith(top: 0), children: [
          Row(children: [
            IconButton(tooltip: 'Previous week', onPressed: () => setState(() => day = addDays(day, -7)), icon: const Icon(Icons.chevron_left)),
            Expanded(
                child: TextButton(
                    onPressed: () async {
                      final p = await showDatePicker(context: c, initialDate: day, firstDate: DateTime(2020), lastDate: DateTime(2100));
                      if (p != null) setState(() => day = dayOf(p));
                    },
                    child: Text('${fDay(day)} · ${fDate(day)}'))),
            IconButton(tooltip: 'Next week', onPressed: () => setState(() => day = addDays(day, 7)), icon: const Icon(Icons.chevron_right)),
          ]),
          Row(children: [for (var i = 0; i < 7; i++) Expanded(child: dayCell(addDays(monday, i)))]),
          const SizedBox(height: 12),
          SearchBox('Search tasks', (v) => setState(() => q = v)),
          Chips<TaskStatus?>({null: 'All (${all.length})', for (final s in TaskStatus.values) s: '${statusLabel(s)} (${all.where((t) => t.status == s).length})'}, st, (v) => setState(() => st = v)),
          Chips<String>({'': 'All categories', for (final k in db.categories.where((k) => k.enabled)) k.id: k.name}, cat, (v) => setState(() => cat = v)),
          if (list.isEmpty) const Empty(Icons.task_alt, 'No tasks match this view'),
          for (final t in list) TaskCard(t),
        ]);
      });

  Widget dayCell(DateTime d) {
    final on = sameDay(d, day);
    return InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => setState(() => day = d),
        child: Container(
            margin: const EdgeInsets.all(2),
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(color: on ? blue : Colors.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: line)),
            child: Column(children: [
              Text(wdays[d.weekday - 1], style: TextStyle(fontSize: 11, color: on ? Colors.white : muted)),
              Text('${d.day}', style: TextStyle(fontWeight: FontWeight.w700, color: on ? Colors.white : ink)),
            ])));
  }
}

class TaskPage extends StatelessWidget {
  final CareTask t;
  const TaskPage(this.t, {super.key});
  @override
  Widget build(BuildContext context) => LivePage('Task', (c) {
        final k = db.cat(t.categoryId);
        return ListView(padding: pad, children: [
          Panel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t.title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 6, children: [
              statusBadge(t.status),
              Tag(k.name, k.color, icon: k.icon),
              if (t.overdue) const Tag('Overdue', red, icon: Icons.alarm),
              if (t.priority != Priority.normal) priorityBadge(t.priority),
            ]),
            const SizedBox(height: 10),
            KV('Care recipient', db.rec(t.recipientId).name),
            KV('Scheduled', fDT(t.when)),
            KV('Assigned to', db.nameOf(t.assigneeId)),
            KV('Repeats', t.recurrence == 'None' ? 'Does not repeat' : t.recurrence),
            KV('Description', t.desc),
            KV('Instructions', t.instructions),
            if (t.doneBy != null) KV(t.status == TaskStatus.skipped ? 'Skipped by' : 'Completed by', '${t.doneBy} · ${fDT(t.doneAt!)}'),
            if ((t.note ?? '').isNotEmpty) KV('Notes', t.note!),
            if ((t.reason ?? '').isNotEmpty) KV('Reason', t.reason!),
          ])),
          if (t.open) ...[
            FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: teal, minimumSize: const Size.fromHeight(54)), onPressed: () => completeTask(c, t), icon: const Icon(Icons.check), label: const Text('Complete')),
            const SizedBox(height: 8),
            Row(children: [
              if (t.status == TaskStatus.pending) ...[Expanded(child: OutlinedButton(onPressed: () => db.setStatus(t, TaskStatus.inProgress), child: const Text('Start'))), const SizedBox(width: 8)],
              Expanded(child: OutlinedButton(onPressed: () => skipTask(c, t), child: const Text('Skip'))),
            ]),
          ] else
            OutlinedButton(onPressed: () => db.setStatus(t, TaskStatus.pending), child: const Text('Reopen task')),
          const Heading('Activity history'),
          Panel(child: Timeline([for (final a in t.history) (a.what, '${a.who} · ${fDT(a.at)}')])),
        ]);
      },
          actions: (c) => [
                IconButton(tooltip: 'Edit', onPressed: () => editTask(c, t: t), icon: const Icon(Icons.edit_outlined)),
                IconButton(
                    tooltip: 'Delete',
                    onPressed: () async {
                      if (!await confirm(c, 'Delete task?', '"${t.title}" will be removed. Submitted handovers keep their copy.', 'Delete')) return;
                      db.tasks.remove(t);
                      db.log('Task "${t.title}" deleted');
                      if (c.mounted) {
                        toast(c, 'Task deleted');
                        Navigator.pop(c);
                      }
                      db.changed();
                    },
                    icon: const Icon(Icons.delete_outline)),
              ]);
}

class Timeline extends StatelessWidget {
  final List<(String, String)> items;
  const Timeline(this.items, {super.key});
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (items.isEmpty) const Text('Nothing yet', style: sub),
        for (final (a, b) in items)
          Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Padding(padding: EdgeInsets.only(top: 5, right: 10), child: Icon(Icons.circle, size: 9, color: teal)),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(a, style: const TextStyle(color: ink)), Text(b, style: sub)]))
              ]))
      ]);
}

// ---------- Observations ----------
void newObservation(BuildContext c, {String? rid}) {
  final now = DateTime.now();
  go(
      c,
      FormPage('New observation', [
        const F('title', 'Title', req: true),
        const F('desc', 'What did you notice?', lines: 3),
        F('rec', 'Care recipient', type: FT.pick, req: true, options: recOptions()),
        F('cat', 'Category', type: FT.pick, options: {for (final x in obsCategories) x: x}),
        F('pri', 'Priority', type: FT.pick, options: {for (final p in Priority.values) p.name: priorityLabel(p)}),
        const F('date', 'Date', type: FT.date),
        const F('time', 'Time', type: FT.time),
        const F('att', 'Attach sample photo', type: FT.toggle),
      ], {'rec': rid ?? defaultRec(), 'cat': 'General', 'pri': 'normal', 'date': now, 'time': now, 'att': false}, (v) {
        final d = v['date'] as DateTime, h = v['time'] as DateTime;
        final at = DateTime(d.year, d.month, d.day, h.hour, h.minute);
        if (at.isAfter(DateTime.now())) return 'An observation cannot be in the future';
        db.addObservation(Observation(db.newId(), v['title'], v['desc'] ?? '', v['cat'], v['rec'], db.me!.name, at, Priority.values.byName(v['pri']), attachment: v['att']));
        toast(c, 'Observation recorded');
        return null;
      }, action: 'Save observation'));
}

class ObsCard extends StatelessWidget {
  final Observation o;
  const ObsCard(this.o, {super.key});
  @override
  Widget build(BuildContext context) => Panel(
      onTap: () => go(context, ObsPage(o)),
      border: o.priority == Priority.urgent ? red.withValues(alpha: .4) : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(o.title, style: title),
        if (o.desc.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(o.desc, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: ink))),
        const SizedBox(height: 6),
        Text('${db.rec(o.recipientId).name} · ${o.by} · ${fDT(o.at)}', style: sub),
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 4, children: [
          Tag(o.category, teal),
          if (o.priority != Priority.normal) priorityBadge(o.priority),
          if (o.attachment) const Tag('Photo', slate, icon: Icons.attach_file),
          if (o.followUps.isNotEmpty) Tag('${o.followUps.length} follow-up', blue, icon: Icons.reply),
        ]),
      ]));
}

class ObservationsView extends StatefulWidget {
  const ObservationsView({super.key});
  @override
  State<ObservationsView> createState() => _ObservationsViewState();
}

class _ObservationsViewState extends State<ObservationsView> {
  String q = '';
  Priority? p;
  @override
  Widget build(BuildContext context) => Live((c) {
        final l = db.myObservations.where((o) => (p == null || o.priority == p) && '${o.title} ${o.desc} ${o.category}'.toLowerCase().contains(q)).toList();
        return ListView(padding: pad.copyWith(top: 4), children: [
          SearchBox('Search observations', (v) => setState(() => q = v)),
          Chips<Priority?>({null: 'All', for (final x in Priority.values) x: priorityLabel(x)}, p, (v) => setState(() => p = v)),
          if (l.isEmpty) const Empty(Icons.visibility_outlined, 'No observations found'),
          for (var i = 0; i < l.length; i++) ...[
            if (i == 0 || !sameDay(l[i].at, l[i - 1].at)) Heading(fDay(l[i].at)),
            ObsCard(l[i]),
          ]
        ]);
      });
}

class ObsPage extends StatelessWidget {
  final Observation o;
  const ObsPage(this.o, {super.key});
  @override
  Widget build(BuildContext context) => LivePage(
      'Observation',
      (c) => ListView(padding: pad, children: [
            Panel(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(o.title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Wrap(spacing: 6, children: [Tag(o.category, teal), if (o.priority != Priority.normal) priorityBadge(o.priority)]),
              const SizedBox(height: 10),
              Text(o.desc.isEmpty ? 'No description' : o.desc),
              const SizedBox(height: 10),
              KV('Care recipient', db.rec(o.recipientId).name),
              KV('Recorded by', o.by),
              KV('Date and time', fDT(o.at)),
              if (o.attachment)
                Container(
                    margin: const EdgeInsets.only(top: 8),
                    height: 140,
                    width: double.infinity,
                    decoration: BoxDecoration(color: const Color(0xFFE6F4F1), borderRadius: BorderRadius.circular(12)),
                    child: const Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(Icons.image_outlined, size: 40, color: teal), Text('Sample photo', style: sub)])),
            ])),
            const Heading('Follow-up notes'),
            Panel(child: Timeline([for (final n in o.followUps) (n.text, '${n.who} · ${fDT(n.at)}')])),
            OutlinedButton.icon(
                onPressed: () async {
                  final t = await askText(c, 'Add follow-up', 'Follow-up note *', 'Add note', req: true);
                  if (t == null) return;
                  o.followUps.add(Note(db.me!.name, t, DateTime.now()));
                  db.changed();
                },
                icon: const Icon(Icons.add_comment_outlined),
                label: const Text('Add follow-up note')),
          ]));
}

// ---------- Recipients ----------
void editRecipient(BuildContext c, [Recipient? r]) => go(
    c,
    FormPage(r == null ? 'New care recipient' : 'Edit recipient', const [
      F('name', 'Full name', req: true),
      F('dob', 'Date of birth', type: FT.date),
      F('gender', 'Gender (optional)', type: FT.pick, options: {'': 'Not specified', 'Female': 'Female', 'Male': 'Male', 'Other': 'Other'}),
      F('photo', 'Use sample profile photo', type: FT.toggle),
      F('info', 'General care information', lines: 3),
      F('contact', 'Emergency contact name', req: true),
      F('phone', 'Emergency contact phone', req: true, kb: TextInputType.phone, check: phoneCheck),
      F('ins', 'Important care instructions', lines: 3),
      F('all', 'Allergies or precautions (optional)'),
    ], {
      'name': r?.name,
      'dob': r?.dob ?? DateTime(1945),
      'gender': r?.gender ?? '',
      'photo': r?.photo ?? false,
      'info': r?.info,
      'contact': r?.contact,
      'phone': r?.phone,
      'ins': r?.instructions,
      'all': r?.allergies
    }, (v) {
      if ((v['dob'] as DateTime).isAfter(DateTime.now())) return 'Date of birth cannot be in the future';
      final x = r ?? Recipient(db.newId(), '', DateTime(1945), '', '', '', '', '', '');
      x
        ..name = v['name']
        ..dob = v['dob']
        ..gender = v['gender'] ?? ''
        ..photo = v['photo']
        ..info = v['info'] ?? ''
        ..contact = v['contact']
        ..phone = v['phone']
        ..instructions = v['ins'] ?? ''
        ..allergies = v['all'] ?? '';
      if (r == null) db.recipients.add(x);
      db.log('Recipient "${x.name}" saved');
      db.changed();
      toast(c, 'Recipient saved');
      return null;
    }));

class RecipientsView extends StatefulWidget {
  const RecipientsView({super.key});
  @override
  State<RecipientsView> createState() => _RecipientsViewState();
}

class _RecipientsViewState extends State<RecipientsView> {
  String q = '';
  bool arch = false;
  @override
  Widget build(BuildContext context) => Live((c) {
        final l = db.recipients.where((r) => db.canSee(r.id) && r.archived == arch && r.name.toLowerCase().contains(q)).toList();
        return ListView(padding: pad, children: [
          SearchBox('Search recipients', (v) => setState(() => q = v)),
          Chips<bool>(const {false: 'Active', true: 'Archived'}, arch, (v) => setState(() => arch = v)),
          if (l.isEmpty) const Empty(Icons.elderly, 'No care recipients found'),
          for (final r in l)
            Panel(
                onTap: () => go(c, RecipientPage(r)),
                child: Row(children: [
                  Avatar(r.name, size: 52, photo: r.photo),
                  const SizedBox(width: 12),
                  Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(r.name, style: title),
                    Text('${r.age} years${r.gender.isEmpty ? '' : ' · ${r.gender}'} · ${db.team(r.id).length} caregivers', style: sub),
                    if (r.allergies.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Tag('Allergy: ${r.allergies}', red, icon: Icons.warning_amber)),
                  ])),
                  const Icon(Icons.chevron_right, color: muted)
                ])),
        ]);
      });
}

class RecipientPage extends StatelessWidget {
  final Recipient r;
  const RecipientPage(this.r, {super.key});
  @override
  Widget build(BuildContext context) => DefaultTabController(
      length: 4,
      child: LivePage(
          'Recipient profile',
          (c) {
            final now = DateTime.now();
            final ts = db.tasks.where((t) => t.recipientId == r.id && sameDay(t.when, now)).toList()..sort((a, b) => a.when.compareTo(b.when));
            final os = db.observations.where((o) => o.recipientId == r.id).toList()..sort((a, b) => b.at.compareTo(a.at));
            final hs = db.handovers.where((h) => h.recipientId == r.id && h.status != HandoverStatus.draft).toList()..sort((a, b) => b.end.compareTo(a.end));
            return Column(children: [
              Container(
                  color: Colors.white,
                  padding: const EdgeInsets.all(16),
                  child: Row(children: [
                    Avatar(r.name, size: 60, photo: r.photo),
                    const SizedBox(width: 14),
                    Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(r.name, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
                      Text('${r.age} years${r.archived ? ' · Archived' : ''}', style: sub),
                    ])),
                  ])),
              const Material(color: Colors.white, child: TabBar(isScrollable: true, tabAlignment: TabAlignment.start, tabs: [Tab(text: 'Profile'), Tab(text: 'Today'), Tab(text: 'Observations'), Tab(text: 'Handovers')])),
              Expanded(
                  child: TabBarView(children: [
                ListView(padding: pad, children: [
                  if (r.allergies.isNotEmpty)
                    Panel(border: red.withValues(alpha: .4), child: Row(children: [const Icon(Icons.warning_amber, color: red), const SizedBox(width: 10), Expanded(child: Text('Allergies or precautions: ${r.allergies}'))])),
                  Panel(
                      child: Column(children: [
                    KV('Date of birth', fDate(r.dob)),
                    KV('Gender', r.gender),
                    KV('General care', r.info),
                    KV('Instructions', r.instructions),
                    KV('Emergency', '${r.contact}\n${r.phone}'),
                  ])),
                  const Heading('Assigned caregivers'),
                  for (final m in db.team(r.id)) MemberCard(m),
                ]),
                ListView(padding: pad, children: [
                  if (!r.archived) OutlinedButton.icon(onPressed: () => editTask(c, rid: r.id), icon: const Icon(Icons.add), label: const Text('Add task')),
                  const SizedBox(height: 10),
                  if (ts.isEmpty) const Empty(Icons.task_alt, 'No tasks today'),
                  for (final t in ts) TaskCard(t),
                ]),
                ListView(padding: pad, children: [
                  if (!r.archived) OutlinedButton.icon(onPressed: () => newObservation(c, rid: r.id), icon: const Icon(Icons.add), label: const Text('Add observation')),
                  const SizedBox(height: 10),
                  if (os.isEmpty) const Empty(Icons.visibility_outlined, 'No observations yet'),
                  for (final o in os) ObsCard(o),
                ]),
                ListView(padding: pad, children: [if (hs.isEmpty) const Empty(Icons.swap_horiz, 'No handovers yet'), for (final h in hs) HandoverCard(h)]),
              ])),
            ]);
          },
          actions: (c) => [
                if (db.isAdmin) IconButton(tooltip: 'Edit', onPressed: () => editRecipient(c, r), icon: const Icon(Icons.edit_outlined)),
                if (db.isAdmin)
                  IconButton(
                      tooltip: r.archived ? 'Restore' : 'Archive',
                      onPressed: () async {
                        if (!r.archived && !await confirm(c, 'Archive ${r.name}?', 'They will be hidden from daily views. You can restore them later.', 'Archive')) return;
                        r.archived = !r.archived;
                        if (db.selected == r.id) db.selected = '';
                        db.log('${r.name} ${r.archived ? 'archived' : 'restored'}');
                        db.changed();
                        if (c.mounted) toast(c, r.archived ? 'Archived' : 'Restored');
                      },
                      icon: Icon(r.archived ? Icons.unarchive_outlined : Icons.archive_outlined)),
              ]));
}

// ---------- Caregivers ----------
void editMember(BuildContext c, [Member? m]) => go(
    c,
    FormPage(m == null ? 'Invite caregiver' : 'Edit caregiver', [
      const F('name', 'Name', req: true),
      const F('email', 'Email', req: true, kb: TextInputType.emailAddress, check: emailCheck),
      const F('phone', 'Phone number', kb: TextInputType.phone, check: phoneCheck),
      const F('role', 'Role', type: FT.pick, options: {'c': 'Caregiver', 'a': 'Household administrator'}),
      F('rec', 'Assigned care recipients', type: FT.multi, options: recOptions()),
    ], {
      'name': m?.name,
      'email': m?.email,
      'phone': m?.phone,
      'role': (m?.admin ?? false) ? 'a' : 'c',
      'rec': <String>{...?m?.assigned}
    }, (v) {
      if (db.members.any((x) => x != m && x.status != 'Removed' && x.email.toLowerCase() == (v['email'] as String).toLowerCase())) return 'This email is already in the household';
      if (m != null && m == db.me && v['role'] == 'c') return 'You cannot remove your own administrator role';
      final x = m ?? Member(db.newId(), '', '', '', false, 'Invited', {});
      x
        ..name = v['name']
        ..email = v['email']
        ..phone = v['phone'] ?? ''
        ..admin = v['role'] == 'a'
        ..assigned = v['rec'];
      if (m == null) {
        db.members.add(x);
        db.notifs.add(Notif('invite', 'Invitation sent', '${x.name} was invited to join', DateTime.now(), forUser: db.me!.id));
      }
      db.log(m == null ? 'Invited ${x.name}' : 'Updated ${x.name}');
      db.changed();
      toast(c, m == null ? 'Invitation added (mockup: no email is sent)' : 'Caregiver updated');
      return null;
    }, action: m == null ? 'Send invitation' : 'Save'));

Widget memberStatus(Member m) => Tag(m.status == 'Invited' ? 'Invitation pending' : m.status, m.status == 'Active' ? green : m.status == 'Invited' ? amber : slate);

class MemberCard extends StatelessWidget {
  final Member m;
  const MemberCard(this.m, {super.key});
  @override
  Widget build(BuildContext context) => Panel(
      onTap: () => go(context, MemberPage(m)),
      child: Row(children: [
        Avatar(m.name),
        const SizedBox(width: 12),
        Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(m.name, style: title),
          Text(m.email, style: sub, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 6),
          Wrap(spacing: 6, runSpacing: 4, children: [Tag(m.admin ? 'Administrator' : 'Caregiver', m.admin ? blue : teal), memberStatus(m)]),
        ])),
        const Icon(Icons.chevron_right, color: muted)
      ]));
}

class CaregiversView extends StatefulWidget {
  const CaregiversView({super.key});
  @override
  State<CaregiversView> createState() => _CaregiversViewState();
}

class _CaregiversViewState extends State<CaregiversView> {
  String q = '', f = '';
  @override
  Widget build(BuildContext context) => Live((c) {
        final l = db.members.where((m) => (f.isEmpty ? m.status != 'Removed' : m.status == f) && '${m.name} ${m.email}'.toLowerCase().contains(q)).toList();
        return ListView(padding: pad, children: [
          SearchBox('Search caregivers', (v) => setState(() => q = v)),
          Chips<String>(const {'': 'All', 'Active': 'Active', 'Invited': 'Invited', 'Removed': 'Removed'}, f, (v) => setState(() => f = v)),
          if (l.isEmpty) const Empty(Icons.group_outlined, 'No caregivers found'),
          for (final m in l) MemberCard(m),
        ]);
      });
}

class MemberPage extends StatelessWidget {
  final Member m;
  const MemberPage(this.m, {super.key});
  @override
  Widget build(BuildContext context) => LivePage(
      'Caregiver profile',
      (c) => ListView(padding: pad, children: [
            Panel(
                child: Column(children: [
              Avatar(m.name, size: 72),
              const SizedBox(height: 10),
              Text(m.name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              memberStatus(m),
              const SizedBox(height: 10),
              KV('Role', m.admin ? 'Household administrator' : 'Caregiver'),
              KV('Email', m.email),
              KV('Phone', m.phone),
              KV('Assigned to', db.recipients.where((r) => m.assigned.contains(r.id)).map((r) => r.name).join(', ')),
              KV('Tasks completed', '${db.tasks.where((t) => t.status == TaskStatus.completed && t.doneBy == m.name).length}'),
            ])),
            if (db.isAdmin && m.status == 'Invited') ...[
              FilledButton(
                  onPressed: () {
                    m.status = 'Active';
                    db.log('${m.name} accepted the invitation');
                    db.changed();
                    toast(c, '${m.name} is now active');
                  },
                  child: const Text('Simulate accepting invitation')),
              const SizedBox(height: 8),
            ],
            if (db.isAdmin && m != db.me)
              m.status == 'Removed'
                  ? OutlinedButton(
                      onPressed: () {
                        m.status = 'Invited';
                        db.changed();
                        toast(c, 'Invited again');
                      },
                      child: const Text('Invite again'))
                  : OutlinedButton(
                      style: OutlinedButton.styleFrom(foregroundColor: red),
                      onPressed: () async {
                        if (!await confirm(c, 'Remove access?', '${m.name} will no longer see any care records. Their open tasks become unassigned.', 'Remove')) return;
                        m.status = 'Removed';
                        for (final t in db.tasks.where((t) => t.open && t.assigneeId == m.id)) {
                          t.assigneeId = '';
                        }
                        db.log('Removed access for ${m.name}');
                        db.changed();
                        if (c.mounted) toast(c, 'Access removed');
                      },
                      child: const Text('Remove access')),
          ]),
      actions: (c) => [if (db.isAdmin && m.status != 'Removed') IconButton(tooltip: 'Edit', onPressed: () => editMember(c, m), icon: const Icon(Icons.edit_outlined))]);
}

// ---------- Categories ----------
const _icons = {
  'Medicine': Icons.medication_outlined,
  'Food': Icons.restaurant_outlined,
  'Wash': Icons.shower_outlined,
  'Walk': Icons.directions_walk,
  'Calendar': Icons.event_outlined,
  'Heart': Icons.monitor_heart_outlined,
  'Home': Icons.home_outlined,
  'Music': Icons.music_note,
  'Book': Icons.menu_book,
  'Other': Icons.more_horiz
};
const _colors = {
  'Blue': Color(0xFF2563EB),
  'Teal': Color(0xFF0D9488),
  'Green': Color(0xFF15803D),
  'Orange': Color(0xFFC2570C),
  'Purple': Color(0xFF7C3AED),
  'Pink': Color(0xFFBE185D),
  'Cyan': Color(0xFF0E7490),
  'Brown': Color(0xFF854D0E),
  'Grey': Color(0xFF475569)
};

void editCategory(BuildContext c, [Category? k]) => go(
    c,
    FormPage(k == null ? 'New category' : 'Edit category', [
      const F('name', 'Category name', req: true),
      F('icon', 'Icon', type: FT.pick, options: {for (final x in _icons.keys) x: x}),
      F('color', 'Color', type: FT.pick, options: {for (final x in _colors.keys) x: x}),
    ], {
      'name': k?.name,
      'icon': _icons.entries.where((e) => e.value == k?.icon).firstOrNull?.key ?? 'Other',
      'color': _colors.entries.where((e) => e.value == k?.color).firstOrNull?.key ?? 'Blue',
    }, (v) {
      if (db.categories.any((x) => x != k && x.name.toLowerCase() == (v['name'] as String).toLowerCase())) return 'That category already exists';
      final x = k ?? Category(db.newId(), '', Icons.more_horiz, blue);
      x
        ..name = v['name']
        ..icon = _icons[v['icon']]!
        ..color = _colors[v['color']]!;
      if (k == null) db.categories.add(x);
      db.changed();
      toast(c, 'Category saved');
      return null;
    }));

class CategoriesPage extends StatelessWidget {
  const CategoriesPage({super.key});
  @override
  Widget build(BuildContext context) => LivePage(
      'Care categories',
      (c) => ListView(padding: pad, children: [
            for (final k in db.categories)
              Panel(
                  onTap: db.isAdmin ? () => editCategory(c, k) : null,
                  child: Row(children: [
                    Icon(k.icon, color: k.enabled ? k.color : slate),
                    const SizedBox(width: 12),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(k.name, style: title), if (!k.enabled) const Text('Disabled', style: sub)])),
                    if (db.isAdmin)
                      Switch(
                          value: k.enabled,
                          onChanged: (x) {
                            k.enabled = x;
                            db.changed();
                          })
                  ])),
          ]),
      actions: (c) => [if (db.isAdmin) IconButton(tooltip: 'Add category', onPressed: () => editCategory(c), icon: const Icon(Icons.add))]);
}
