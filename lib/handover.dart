import 'package:material_ui/material_ui.dart';
import 'data.dart';
import 'ui.dart';
import 'care.dart';
import 'reports.dart';

// ---------- Shifts ----------
Map<String, String> _people() => {'': 'Not assigned', for (final m in db.activeMembers) m.id: m.name};

void editShift(BuildContext c, [Shift? s]) {
  final n = DateTime.now();
  final st = s?.start ?? DateTime(n.year, n.month, n.day, n.hour + 1), en = s?.end ?? st.add(const Duration(hours: 8));
  go(
      c,
      FormPage(s == null ? 'New shift' : 'Edit shift', [
        F('rec', 'Care recipient', type: FT.pick, req: true, options: recOptions()),
        F('type', 'Shift type', type: FT.pick, options: {for (final x in shiftTypes) x: x}),
        const F('date', 'Start date', type: FT.date),
        const F('from', 'Start time', type: FT.time),
        const F('to', 'End time', type: FT.time),
        F('out', 'Caregiver on shift', type: FT.pick, req: true, options: _people()),
        F('in', 'Incoming caregiver', type: FT.pick, options: _people()),
        const F('notes', 'General notes', lines: 3),
        if (db.isAdmin) const F('over', 'Allow overlap with another shift', type: FT.toggle),
      ], {
        'rec': s?.recipientId ?? defaultRec(),
        'type': s?.type ?? 'Morning',
        'date': st,
        'from': st,
        'to': en,
        'out': s?.outgoingId ?? db.me!.id,
        'in': s?.incomingId ?? '',
        'notes': s?.notes,
        'over': false
      }, (v) {
        final d = v['date'] as DateTime, a = v['from'] as DateTime, b = v['to'] as DateTime;
        final start = DateTime(d.year, d.month, d.day, a.hour, a.minute);
        var end = DateTime(d.year, d.month, d.day, b.hour, b.minute);
        if (!end.isAfter(start)) end = addDays(end, 1); // overnight shift
        final inc = v['in'] as String? ?? '';
        if (v['out'] == inc) return 'Incoming caregiver must be someone else';
        final team = db.team(v['rec']).map((m) => m.id);
        for (final p in [v['out'] as String, inc]) {
          if (p != '' && !team.contains(p)) return '${db.nameOf(p)} is not assigned to ${db.rec(v['rec']).name}';
        }
        final clash = db.shifts.any((x) => x != s && x.status != 'Ended' && x.recipientId == v['rec'] && x.start.isBefore(end) && start.isBefore(x.end));
        if (clash && !(v['over'] as bool)) return db.isAdmin ? 'Overlaps another shift. Turn on "Allow overlap" to continue.' : 'Overlaps another shift for this recipient';
        final x = s ?? Shift(db.newId(), '', '', start, end, '', '', 'Upcoming');
        x
          ..recipientId = v['rec']
          ..type = v['type']
          ..start = start
          ..end = end
          ..outgoingId = v['out']
          ..incomingId = inc
          ..notes = v['notes'] ?? '';
        if (s == null) db.shifts.add(x);
        db.log('${x.type} shift saved');
        db.changed();
        toast(c, 'Shift saved');
        return null;
      }));
}

bool canRun(Shift s) => db.isAdmin || s.outgoingId == db.me!.id;

Future<void> startShift(BuildContext c, Shift s) async {
  final a = db.shifts.where((x) => x != s && x.status == 'Active' && x.recipientId == s.recipientId).firstOrNull;
  if (a != null) {
    if (!db.isAdmin) return toast(c, '${db.nameOf(a.outgoingId)} is still on shift. End that shift first.');
    if (!await confirm(c, 'Allow overlapping shift?', '${db.nameOf(a.outgoingId)} already has an active shift for ${db.rec(s.recipientId).name}.', 'Allow', danger: false)) return;
  }
  s.status = 'Active';
  db.log('${s.type} shift started');
  db.changed();
  if (c.mounted) toast(c, 'Shift started');
}

Future<void> endShift(BuildContext c, Shift s) async {
  final choice = await showModalBottomSheet<int>(
      context: c,
      backgroundColor: Colors.white,
      builder: (x) => SafeArea(
          child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Text('End this shift', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                const SizedBox(height: 14),
                FilledButton(onPressed: () => Navigator.pop(x, 1), child: const Text('Create handover and end')),
                const SizedBox(height: 8),
                OutlinedButton(onPressed: () => Navigator.pop(x, 2), child: const Text('End without handover')),
              ]))));
  if (choice == 1 && c.mounted) go(c, HandoverEditor(shift: s));
  if (choice == 2) {
    s.status = 'Ended';
    db.log('${s.type} shift ended without handover');
    db.changed();
  }
}

class ShiftCard extends StatelessWidget {
  final Shift s;
  const ShiftCard(this.s, {super.key});
  @override
  Widget build(BuildContext context) => Panel(
      onTap: canRun(s) && s.status == 'Upcoming' ? () => editShift(context, s) : null,
      border: s.status == 'Active' ? teal : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text('${s.type} shift · ${db.rec(s.recipientId).name}', style: title)),
          const SizedBox(width: 8),
          Tag(s.status, s.status == 'Active' ? green : s.status == 'Ended' ? slate : blue),
        ]),
        const SizedBox(height: 6),
        Text('${fDT(s.start)} – ${fTime(s.end)}', style: sub),
        Text('On shift: ${db.nameOf(s.outgoingId)}', style: sub),
        Text('Next: ${db.nameOf(s.incomingId)}', style: sub),
        if (s.notes.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(s.notes)),
        if (canRun(s) && s.status != 'Ended')
          Padding(
              padding: const EdgeInsets.only(top: 10),
              child: SizedBox(
                  width: double.infinity,
                  child: s.status == 'Active'
                      ? FilledButton(style: FilledButton.styleFrom(backgroundColor: teal), onPressed: () => endShift(context, s), child: const Text('End shift and hand over'))
                      : OutlinedButton(onPressed: () => startShift(context, s), child: const Text('Start shift')))),
      ]));
}

class HandoversView extends StatefulWidget {
  const HandoversView({super.key});
  @override
  State<HandoversView> createState() => _HandoversViewState();
}

class _HandoversViewState extends State<HandoversView> {
  int tab = 0;
  @override
  Widget build(BuildContext context) => Live((c) {
        final hs = db.myHandovers;
        final waiting = hs.where(db.canAck).toList();
        final other = hs.where((h) => !waiting.contains(h) && h.status != HandoverStatus.acknowledged && (h.status != HandoverStatus.draft || h.outgoingId == db.me!.id || db.isAdmin)).toList();
        final ss = db.myShifts;
        return ListView(padding: pad.copyWith(top: 4), children: [
          SegmentedButton<int>(
              segments: const [ButtonSegment(value: 0, label: Text('Handovers')), ButtonSegment(value: 1, label: Text('Shifts'))], selected: {tab}, onSelectionChanged: (s) => setState(() => tab = s.first)),
          if (tab == 0) ...[
            const Heading('Waiting for you'),
            if (waiting.isEmpty) const Empty(Icons.verified_outlined, 'You are up to date'),
            for (final h in waiting) HandoverCard(h),
            if (other.isNotEmpty) const Heading('In progress'),
            for (final h in other) HandoverCard(h),
            const Heading('Recently acknowledged'),
            for (final h in hs.where((h) => h.status == HandoverStatus.acknowledged).take(3)) HandoverCard(h),
          ] else
            for (final (label, st) in const [('Current', 'Active'), ('Upcoming', 'Upcoming'), ('Ended', 'Ended')]) ...[
              Heading(label),
              if (!ss.any((s) => s.status == st)) Empty(Icons.schedule, 'No ${label.toLowerCase()} shifts'),
              for (final s in ss.where((s) => s.status == st)) ShiftCard(s),
            ]
        ]);
      });
}

class HandoverCard extends StatelessWidget {
  final Handover h;
  const HandoverCard(this.h, {super.key});
  @override
  Widget build(BuildContext context) => Panel(
      onTap: () => openHandover(context, h),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${h.shiftType} · ${db.rec(h.recipientId).name}', style: title),
        const SizedBox(height: 4),
        Text('${fDay(h.start)}, ${fTime(h.start)} – ${fTime(h.end)}', style: sub),
        Text('${db.nameOf(h.outgoingId)} → ${db.nameOf(h.incomingId)}', style: sub),
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 4, children: [handoverBadge(h.status), if (h.corrections.isNotEmpty) const Tag('Corrected', slate)]),
      ]));
}

void openHandover(BuildContext c, Handover h) => go(c, h.status == HandoverStatus.draft ? HandoverEditor(draft: h) : HandoverPage(h));

// ---------- Create ----------
void newHandover(BuildContext c) {
  final s = db.myShifts.where((s) => s.status == 'Active' && canRun(s)).toList();
  if (s.isEmpty) return toast(c, 'Start a shift first, then create its handover');
  if (s.length == 1) {
    go(c, HandoverEditor(shift: s.first));
    return;
  }
  showModalBottomSheet<void>(
      context: c,
      backgroundColor: Colors.white,
      builder: (x) => SafeArea(
              child: ListView(shrinkWrap: true, children: [
            const Padding(padding: EdgeInsets.all(16), child: Text('Which shift?', style: title)),
            for (final a in s)
              ListTile(
                  title: Text('${a.type} · ${db.rec(a.recipientId).name}'),
                  onTap: () {
                    Navigator.pop(x);
                    go(c, HandoverEditor(shift: a));
                  })
          ])));
}

class HandoverEditor extends StatefulWidget {
  final Shift? shift;
  final Handover? draft;
  const HandoverEditor({super.key, this.shift, this.draft});
  @override
  State<HandoverEditor> createState() => _HandoverEditorState();
}

class _HandoverEditorState extends State<HandoverEditor> {
  late final Handover h;
  late final TextEditingController notes, ins;
  late String incoming;
  @override
  void initState() {
    super.initState();
    final s = widget.shift;
    h = widget.draft ??
        db.handovers.where((x) => x.shiftId == s!.id && x.status == HandoverStatus.draft).firstOrNull ??
        Handover(db.newId(), s!.recipientId, s.id, s.type, s.start, s.end, s.outgoingId, s.incomingId, notes: s.notes);
    notes = TextEditingController(text: h.notes);
    ins = TextEditingController(text: h.instructions);
    incoming = h.incomingId;
  }

  @override
  void dispose() {
    notes.dispose();
    ins.dispose();
    super.dispose();
  }

  void apply() {
    h.notes = notes.text.trim();
    h.instructions = ins.text.trim();
    h.incomingId = incoming;
  }

  @override
  Widget build(BuildContext context) => LivePage('Prepare handover', (c) {
        if (h.status == HandoverStatus.draft) db.collect(h);
        final people = {
          '': 'Not assigned',
          for (final m in db.team(h.recipientId))
            if (m.id != h.outgoingId) m.id: m.name
        };
        if (!people.containsKey(incoming)) incoming = '';
        return SingleChildScrollView(
            padding: pad.copyWith(bottom: 24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Panel(
                  child: Column(children: [
                KV('Care recipient', db.rec(h.recipientId).name),
                KV('Shift', '${h.shiftType}, ${fDT(h.start)} – ${fTime(h.end)}'),
                KV('Outgoing', db.nameOf(h.outgoingId)),
              ])),
              const SizedBox(height: 4),
              DropdownButtonFormField<String>(
                  initialValue: incoming,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Incoming caregiver'),
                  items: [for (final e in people.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
                  onChanged: (v) => incoming = v ?? ''),
              const Heading('Your notes'),
              TextField(controller: notes, minLines: 3, maxLines: 6, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(labelText: 'General shift notes', alignLabelWithHint: true)),
              const SizedBox(height: 12),
              TextField(
                  controller: ins, minLines: 3, maxLines: 6, textCapitalization: TextCapitalization.sentences, decoration: const InputDecoration(labelText: 'Instructions for the next caregiver', alignLabelWithHint: true)),
              const Heading('Collected automatically'),
              HandoverSections(h, null, notes: false),
              const SizedBox(height: 8),
              FilledButton.icon(
                  onPressed: () async {
                    if (!await confirm(c, 'Submit handover?', 'This saves a snapshot and ends the shift. Later task changes will not alter it.', 'Submit', danger: false)) return;
                    apply();
                    db.submit(h);
                    if (c.mounted) {
                      toast(c, 'Handover submitted');
                      Navigator.of(c).pushReplacement(MaterialPageRoute(builder: (_) => HandoverPage(h)));
                    }
                  },
                  icon: const Icon(Icons.send),
                  label: const Text('Submit handover')),
              const SizedBox(height: 8),
              OutlinedButton(
                  onPressed: () {
                    apply();
                    if (!db.handovers.contains(h)) db.handovers.add(h);
                    db.changed();
                    toast(c, 'Draft saved');
                    Navigator.pop(c);
                  },
                  child: const Text('Save draft')),
            ]));
      });
}

// ---------- Summary ----------
class HandoverSections extends StatelessWidget {
  final Handover h;
  final String? filter; // null = everything
  final bool notes;
  const HandoverSections(this.h, this.filter, {super.key, this.notes = true});

  Widget section(String name, IconData i, Color color, List<Widget> kids, String none) => Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [Icon(i, color: color, size: 20), const SizedBox(width: 8), Expanded(child: Text(name, style: title))]),
        const SizedBox(height: 6),
        if (kids.isEmpty) Text(none, style: sub),
        ...kids,
      ]));

  Widget item(String t, List<String> lines, Priority p) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t, style: const TextStyle(fontWeight: FontWeight.w600)), for (final l in lines.where((l) => l.isNotEmpty)) Text(l, style: sub)])),
        if (p != Priority.normal) priorityBadge(p),
      ]));

  @override
  Widget build(BuildContext context) {
    final urgent = filter == 'urgent';
    List<Widget> tasks(String key, String name, TaskStatus s) {
      if (filter != null && filter != key && !urgent) return const [];
      final l = h.tasks.where((t) => t.status == s && (!urgent || t.priority != Priority.normal)).toList();
      if (urgent && l.isEmpty) return const [];
      return [
        section('$name (${l.length})', statusIcon(s), statusColor(s), [
          for (final t in l)
            item(t.title, [
              t.doneAt != null ? '${s == TaskStatus.skipped ? 'Skipped' : 'Completed'} ${fTime(t.doneAt!)} by ${t.doneBy}' : 'Due ${fTime(t.when)} · ${t.assignee}',
              if (t.reason.isNotEmpty) 'Reason: ${t.reason}',
              t.note,
            ], t.priority)
        ], 'None')
      ];
    }

    final obs = h.observations.where((o) => !urgent || o.priority != Priority.normal).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ...tasks('done', 'Completed tasks', TaskStatus.completed),
      ...tasks('pending', 'Tasks in progress', TaskStatus.inProgress),
      ...tasks('pending', 'Pending tasks', TaskStatus.pending),
      ...tasks('skipped', 'Skipped tasks', TaskStatus.skipped),
      if (filter == null || filter == 'obs' || urgent)
        section('Observations (${obs.length})', Icons.visibility_outlined, teal, [for (final o in obs) item(o.title, [o.desc, '${o.category} · ${fDT(o.at)} · ${o.by}'], o.priority)], 'None'),
      if (notes && filter == null) section('General notes', Icons.notes, slate, [if (h.notes.isNotEmpty) Text(h.notes)], 'No notes'),
      if (notes && filter == null) section('Instructions for the next caregiver', Icons.assignment_outlined, blue, [if (h.instructions.isNotEmpty) Text(h.instructions)], 'No instructions'),
      if (filter == null) section('Standing care instructions', Icons.info_outline, amber, [if (h.careInstructions.isNotEmpty) Text(h.careInstructions)], 'None'),
    ]);
  }
}

class HandoverPage extends StatefulWidget {
  final Handover h;
  const HandoverPage(this.h, {super.key});
  @override
  State<HandoverPage> createState() => _HandoverPageState();
}

class _HandoverPageState extends State<HandoverPage> {
  String? f;
  Handover get h => widget.h;
  @override
  Widget build(BuildContext context) => LivePage(
      'Handover summary',
      (c) => ListView(padding: pad, children: [
            Panel(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(db.rec(h.recipientId).name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              handoverBadge(h.status),
              const SizedBox(height: 8),
              KV('Shift', '${h.shiftType}, ${fDay(h.start)}'),
              KV('Period', '${fTime(h.start)} – ${fTime(h.end)}'),
              KV('Outgoing', db.nameOf(h.outgoingId)),
              KV('Incoming', db.nameOf(h.incomingId)),
              KV('Submitted', fDT(h.submittedAt!)),
              const SizedBox(height: 6),
              const Row(children: [Icon(Icons.lock_outline, size: 15, color: muted), SizedBox(width: 6), Expanded(child: Text('Shows records exactly as they were when submitted.', style: sub))]),
            ])),
            if (db.canAck(h)) ...[
              FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: teal, minimumSize: const Size.fromHeight(54)), onPressed: () => ack(c), icon: const Icon(Icons.verified_outlined), label: const Text('Acknowledge receipt')),
              const SizedBox(height: 12),
            ],
            Chips<String?>(const {null: 'All', 'urgent': 'Urgent & important', 'done': 'Completed', 'pending': 'Pending', 'skipped': 'Skipped', 'obs': 'Observations'}, f, (v) => setState(() => f = v)),
            HandoverSections(h, f),
            if (h.corrections.isNotEmpty) ...[const Heading('Administrator corrections'), Panel(child: Timeline([for (final n in h.corrections) (n.text, '${n.who} · ${fDT(n.at)}')]))],
            const Heading('Acknowledgement history'),
            Panel(child: Timeline([for (final n in h.acks) ('Received${n.text.isEmpty ? '' : ': ${n.text}'}', '${n.who} · ${fDT(n.at)}')])),
            const Heading('Comments'),
            Panel(child: Timeline([for (final n in h.comments) (n.text, '${n.who} · ${fDT(n.at)}')])),
            OutlinedButton.icon(
                onPressed: () async {
                  final t = await askText(c, 'Comment or clarification', 'Your message *', 'Post', req: true);
                  if (t == null) return;
                  h.comments.add(Note(db.me!.name, t, DateTime.now()));
                  final to = db.me!.id == h.outgoingId ? h.incomingId : h.outgoingId;
                  if (to.isNotEmpty) db.notifs.add(Notif('handover', 'New handover comment', '${db.me!.name}: $t', DateTime.now(), recipientId: h.recipientId, refId: h.id, forUser: to));
                  db.changed();
                },
                icon: const Icon(Icons.chat_bubble_outline),
                label: const Text('Add comment or question')),
          ]),
      actions: (c) => [
            if (db.isAdmin)
              IconButton(
                  tooltip: 'Add correction',
                  onPressed: () async {
                    final t = await askText(c, 'Add a correction', 'Correction *', 'Save correction', req: true, info: 'The original stays unchanged. The correction is shown beside it and recorded in the audit log.');
                    if (t == null) return;
                    h.corrections.add(Note(db.me!.name, t, DateTime.now()));
                    db.log('Corrected handover for ${db.rec(h.recipientId).name}: $t');
                    db.changed();
                  },
                  icon: const Icon(Icons.edit_note)),
            IconButton(tooltip: 'Print view', onPressed: () => go(c, HandoverSheet(h)), icon: const Icon(Icons.print_outlined)),
          ]);

  Future<void> ack(BuildContext c) async {
    final open = h.tasks.where((t) => t.status == TaskStatus.pending || t.status == TaskStatus.inProgress).length;
    final t = await askText(c, 'Acknowledge receipt', 'Comment (optional)', 'I have reviewed this handover',
        info: 'This confirms you received the handover. It does not mark any open tasks as completed (open at submission: $open).');
    if (t == null) return;
    db.acknowledge(h, t);
    if (c.mounted) toast(c, 'Handover acknowledged');
  }
}

// ---------- History ----------
class HistoryView extends StatefulWidget {
  const HistoryView({super.key});
  @override
  State<HistoryView> createState() => _HistoryViewState();
}

class _HistoryViewState extends State<HistoryView> {
  String q = '', out = '', inc = '';
  DateTimeRange? range;
  Widget pick(String label, String v, ValueChanged<String> f) => DropdownButtonFormField<String>(
      key: ValueKey('$label$v'),
      initialValue: v,
      isExpanded: true,
      decoration: InputDecoration(labelText: label),
      items: [const DropdownMenuItem(value: '', child: Text('Anyone')), for (final m in db.members) DropdownMenuItem(value: m.id, child: Text(m.name, overflow: TextOverflow.ellipsis))],
      onChanged: (x) => setState(() => f(x ?? '')));
  @override
  Widget build(BuildContext context) => Live((c) {
        final l = db.myHandovers
            .where((h) =>
                h.status != HandoverStatus.draft &&
                (out.isEmpty || h.outgoingId == out) &&
                (inc.isEmpty || h.incomingId == inc) &&
                (range == null || (!dayOf(h.start).isBefore(range!.start) && !dayOf(h.start).isAfter(range!.end))) &&
                '${h.notes} ${h.instructions}'.toLowerCase().contains(q))
            .toList();
        return ListView(padding: pad.copyWith(top: 4), children: [
          SearchBox('Search handover notes', (v) => setState(() => q = v)),
          Row(children: [Expanded(child: pick('Outgoing', out, (v) => out = v)), const SizedBox(width: 10), Expanded(child: pick('Incoming', inc, (v) => inc = v))]),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
                child: OutlinedButton.icon(
                    onPressed: () async {
                      final r = await showDateRangePicker(context: c, firstDate: DateTime(2020), lastDate: addDays(DateTime.now(), 1), initialDateRange: range);
                      if (r != null) setState(() => range = r);
                    },
                    icon: const Icon(Icons.date_range),
                    label: Text(range == null ? 'Any date' : '${fDate(range!.start)} – ${fDate(range!.end)}', overflow: TextOverflow.ellipsis))),
            if (range != null || out.isNotEmpty || inc.isNotEmpty)
              TextButton(
                  onPressed: () => setState(() {
                        range = null;
                        out = inc = '';
                      }),
                  child: const Text('Clear')),
          ]),
          Heading('${l.length} handover${l.length == 1 ? '' : 's'}'),
          if (l.isEmpty) const Empty(Icons.history, 'No handovers match these filters'),
          for (final h in l) HandoverCard(h),
        ]);
      });
}
