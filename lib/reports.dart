import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'data.dart';
import 'ui.dart';

/// Paper-style preview shared by the handover sheet and care report.
class Sheet extends StatelessWidget {
  final String heading, subtitle;
  final List<Widget> kids;
  const Sheet(this.heading, this.subtitle, this.kids, {super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('PDF preview')),
      backgroundColor: const Color(0xFFCBD5E1),
      body: SafeArea(
          child: SingleChildScrollView(
              padding: const EdgeInsets.all(14),
              child: Center(
                  child: Container(
                      constraints: const BoxConstraints(maxWidth: 680),
                      padding: const EdgeInsets.all(20),
                      color: Colors.white,
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        const Text('CARESYNC', style: TextStyle(color: teal, fontWeight: FontWeight.w800, letterSpacing: 1.5, fontSize: 12)),
                        Text(heading, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700)),
                        Text(subtitle, style: sub),
                        const Divider(height: 24),
                        ...kids,
                        const Divider(height: 24),
                        Text('Generated ${fDate(DateTime.now())}, ${fTime(DateTime.now())} by ${db.me!.name}', style: sub),
                      ]))))));
}

Widget sheetSection(String t, List<String> l) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(t, style: const TextStyle(fontWeight: FontWeight.w700)),
      if (l.isEmpty) const Text('None', style: sub),
      for (final x in l) Padding(padding: const EdgeInsets.only(top: 4), child: Text('•  $x', style: const TextStyle(fontSize: 13))),
    ]));

class HandoverSheet extends StatelessWidget {
  final Handover h;
  const HandoverSheet(this.h, {super.key});
  @override
  Widget build(BuildContext context) {
    final r = db.rec(h.recipientId);
    List<String> t(TaskStatus s) => [
          for (final x in h.tasks.where((x) => x.status == s))
            '${x.title} – ${x.doneAt == null ? 'due ${fTime(x.when)}, ${x.assignee}' : '${fTime(x.doneAt!)}, ${x.doneBy}'}${x.reason.isEmpty ? '' : ' (${x.reason})'}'
        ];
    return Sheet('Shift handover sheet', '${r.name} · ${r.age} years', [
      KV('Shift', '${h.shiftType}, ${fDate(h.start)}'),
      KV('Period', '${fTime(h.start)} – ${fTime(h.end)}'),
      KV('Outgoing', db.nameOf(h.outgoingId)),
      KV('Incoming', db.nameOf(h.incomingId)),
      KV('Allergies', r.allergies),
      const SizedBox(height: 12),
      sheetSection('Completed tasks', t(TaskStatus.completed)),
      sheetSection('In progress', t(TaskStatus.inProgress)),
      sheetSection('Pending tasks', t(TaskStatus.pending)),
      sheetSection('Skipped tasks', t(TaskStatus.skipped)),
      sheetSection('Observations', [for (final o in h.observations) '${o.priority == Priority.normal ? '' : '[${priorityLabel(o.priority)}] '}${o.title}. ${o.desc}']),
      sheetSection('General notes', [if (h.notes.isNotEmpty) h.notes]),
      sheetSection('Instructions for next caregiver', [if (h.instructions.isNotEmpty) h.instructions]),
      if (h.corrections.isNotEmpty) sheetSection('Corrections', [for (final n in h.corrections) '${n.text} (${n.who}, ${fDate(n.at)})']),
      sheetSection('Acknowledgement', [for (final a in h.acks) '${a.who}, ${fDate(a.at)} ${fTime(a.at)}']),
    ]);
  }
}

class ReportsPage extends StatefulWidget {
  const ReportsPage({super.key});
  @override
  State<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends State<ReportsPage> {
  late String rid = db.selected.isNotEmpty ? db.selected : db.myRecipients.firstOrNull?.id ?? '';
  DateTimeRange range = DateTimeRange(start: addDays(dayOf(DateTime.now()), -6), end: dayOf(DateTime.now()));
  bool inR(DateTime d) => !dayOf(d).isBefore(range.start) && !dayOf(d).isAfter(range.end);
  @override
  Widget build(BuildContext context) => LivePage('Reports', (c) {
        if (rid.isEmpty) return ListView(padding: pad, children: const [Empty(Icons.bar_chart, 'No care recipients to report on')]);
        final ts = db.tasks.where((t) => t.recipientId == rid && inR(t.when)).toList()..sort((a, b) => a.when.compareTo(b.when));
        final os = db.observations.where((o) => o.recipientId == rid && inR(o.at)).toList();
        final hs = db.handovers.where((h) => h.recipientId == rid && inR(h.start) && h.status != HandoverStatus.draft).toList();
        int n(TaskStatus s) => ts.where((t) => t.status == s).length;
        final pct = ts.isEmpty ? 0 : (n(TaskStatus.completed) * 100 / ts.length).round();
        final act = <String, int>{};
        for (final t in ts.where((t) => t.status == TaskStatus.completed)) {
          act[t.doneBy!] = (act[t.doneBy!] ?? 0) + 1;
        }
        final period = '${fDate(range.start)} – ${fDate(range.end)}';
        final rows = <(String, String)>[
          ('Tasks scheduled', '${ts.length}'),
          ('Completed', '${n(TaskStatus.completed)}'),
          ('In progress', '${n(TaskStatus.inProgress)}'),
          ('Pending', '${n(TaskStatus.pending)}'),
          ('Skipped', '${n(TaskStatus.skipped)}'),
          ('Completion', '$pct%'),
        ];
        final actL = [for (final e in act.entries) '${e.key}: ${e.value} completed'];
        final obsL = [for (final o in os) '${fDate(o.at)}: ${o.title} (${o.by})'];
        final hoL = [for (final h in hs) '${fDate(h.start)} ${h.shiftType}: ${db.nameOf(h.outgoingId)} → ${db.nameOf(h.incomingId)}, ${handoverLabel(h.status)}'];
        return ListView(padding: pad, children: [
          DropdownButtonFormField<String>(
              initialValue: rid,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Care recipient'),
              items: [for (final r in db.myRecipients) DropdownMenuItem(value: r.id, child: Text(r.name))],
              onChanged: (v) => setState(() => rid = v!)),
          const SizedBox(height: 10),
          OutlinedButton.icon(
              onPressed: () async {
                final r = await showDateRangePicker(context: c, firstDate: DateTime(2020), lastDate: addDays(DateTime.now(), 365), initialDateRange: range);
                if (r != null) setState(() => range = r);
              },
              icon: const Icon(Icons.date_range),
              label: Text(period)),
          const SizedBox(height: 10),
          Panel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('$pct%', style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w700)),
            const Text('of scheduled tasks completed', style: sub),
            const SizedBox(height: 10),
            for (final (a, b) in rows.take(5)) KV(a, b),
          ])),
          Panel(child: sheetSection('Caregiver activity', actL)),
          Panel(child: sheetSection('Observation history', obsL)),
          Panel(child: sheetSection('Handover history', hoL)),
          FilledButton.icon(
              onPressed: () => go(
                  c,
                  Sheet('Care report', '${db.rec(rid).name} · $period',
                      [for (final (a, b) in rows) KV(a, b), const SizedBox(height: 12), sheetSection('Caregiver activity', actL), sheetSection('Observations', obsL), sheetSection('Handovers', hoL)])),
              icon: const Icon(Icons.picture_as_pdf_outlined),
              label: const Text('PDF preview')),
          const SizedBox(height: 8),
          OutlinedButton.icon(
              onPressed: () async {
                String e(String s) => '"${s.replaceAll('"', '""')}"';
                final csv = [
                  'Date,Time,Task,Category,Assigned,Status,Completed by',
                  for (final t in ts) [fDate(t.when), fTime(t.when), e(t.title), e(db.cat(t.categoryId).name), e(db.nameOf(t.assigneeId)), statusLabel(t.status), e(t.doneBy ?? '')].join(',')
                ].join('\n');
                await Clipboard.setData(ClipboardData(text: csv));
                if (c.mounted) toast(c, 'CSV copied to clipboard (${ts.length} rows)');
              },
              icon: const Icon(Icons.table_chart_outlined),
              label: const Text('Copy CSV')),
        ]);
      });
}
