import 'package:material_ui/material_ui.dart';

/// All data is in memory: this is a UI mockup, everything resets on restart.
enum TaskStatus { pending, inProgress, completed, skipped }

enum Priority { normal, important, urgent }

enum HandoverStatus { draft, submitted, awaiting, acknowledged }

class Recipient {
  String id, name, gender, info, contact, phone, instructions, allergies;
  DateTime dob;
  bool archived = false;
  bool photo = false;
  Recipient(this.id, this.name, this.dob, this.gender, this.info, this.contact, this.phone, this.instructions, this.allergies);
  int get age {
    final n = DateTime.now();
    var a = n.year - dob.year;
    if (n.month < dob.month || (n.month == dob.month && n.day < dob.day)) a--;
    return a;
  }
}

class Member {
  String id, name, email, phone;
  bool admin;
  String status; // Active, Invited, Removed
  Set<String> assigned;
  Member(this.id, this.name, this.email, this.phone, this.admin, this.status, this.assigned);
}

class Category {
  String id, name;
  IconData icon;
  Color color;
  bool enabled = true;
  Category(this.id, this.name, this.icon, this.color);
}

class Activity {
  final String who, what;
  final DateTime at;
  Activity(this.who, this.what, this.at);
}

class CareTask {
  String id, title, desc, categoryId, recipientId, assigneeId, recurrence, instructions;
  DateTime when;
  Priority priority;
  TaskStatus status;
  String? doneBy, note, reason;
  DateTime? doneAt;
  final List<Activity> history = [];
  CareTask(this.id, this.title, this.categoryId, this.recipientId, this.assigneeId, this.when,
      {this.desc = '', this.priority = Priority.normal, this.recurrence = 'None', this.instructions = '', this.status = TaskStatus.pending});
  bool get open => status == TaskStatus.pending || status == TaskStatus.inProgress;
  bool get overdue => open && when.isBefore(DateTime.now());
}

class Note {
  final String who, text;
  final DateTime at;
  Note(this.who, this.text, this.at);
}

class Observation {
  String id, title, desc, category, recipientId, by;
  DateTime at;
  Priority priority;
  bool attachment;
  final List<Note> followUps = [];
  Observation(this.id, this.title, this.desc, this.category, this.recipientId, this.by, this.at, this.priority, {this.attachment = false});
}

class Shift {
  String id, type, recipientId, outgoingId, incomingId, notes, status; // Upcoming, Active, Ended
  DateTime start, end;
  Shift(this.id, this.type, this.recipientId, this.start, this.end, this.outgoingId, this.incomingId, this.status, {this.notes = ''});
}

/// Frozen copies: later edits to tasks or observations never reach a handover.
class TaskSnap {
  final String title, category, assignee, doneBy, note, reason;
  final DateTime when;
  final DateTime? doneAt;
  final TaskStatus status;
  final Priority priority;
  TaskSnap(Store s, CareTask t)
      : title = t.title,
        category = s.cat(t.categoryId).name,
        assignee = s.nameOf(t.assigneeId),
        doneBy = t.doneBy ?? '',
        note = t.note ?? '',
        reason = t.reason ?? '',
        when = t.when,
        doneAt = t.doneAt,
        status = t.status,
        priority = t.priority;
}

class ObsSnap {
  final String title, desc, category, by;
  final DateTime at;
  final Priority priority;
  ObsSnap(Observation o)
      : title = o.title,
        desc = o.desc,
        category = o.category,
        by = o.by,
        at = o.at,
        priority = o.priority;
}

class Handover {
  String id, recipientId, shiftType, shiftId, outgoingId, incomingId, notes, instructions, careInstructions;
  DateTime start, end;
  DateTime? submittedAt;
  HandoverStatus status;
  List<TaskSnap> tasks = [];
  List<ObsSnap> observations = [];
  final List<Note> acks = [], comments = [], corrections = [];
  Handover(this.id, this.recipientId, this.shiftId, this.shiftType, this.start, this.end, this.outgoingId, this.incomingId,
      {this.notes = '', this.instructions = '', this.careInstructions = '', this.status = HandoverStatus.draft});
}

class Notif {
  final String title, body, kind, recipientId, refId;
  final String? forUser;
  final DateTime at;
  bool read = false;
  Notif(this.kind, this.title, this.body, this.at, {this.recipientId = '', this.refId = '', this.forUser});
}

const obsCategories = ['General', 'Behaviour', 'Appetite', 'Mobility', 'Sleep', 'Discomfort', 'Other'];
const shiftTypes = ['Morning', 'Afternoon', 'Evening', 'Night', 'Custom'];

DateTime dayOf(DateTime d) => DateTime(d.year, d.month, d.day);
bool sameDay(DateTime a, DateTime b) => dayOf(a) == dayOf(b);
DateTime addDays(DateTime d, int n) => DateTime(d.year, d.month, d.day + n, d.hour, d.minute);

final db = Store();

class Store extends ChangeNotifier {
  Store() {
    seed();
  }
  List<Recipient> recipients = [];
  List<Member> members = [];
  List<Category> categories = [];
  List<CareTask> tasks = [];
  List<Observation> observations = [];
  List<Shift> shifts = [];
  List<Handover> handovers = [];
  List<Notif> notifs = [];
  List<Activity> audit = [];
  String household = 'Sharma Household';
  Member? me;
  String selected = ''; // '' = all recipients
  int _n = 1000;
  String newId() => 'x${_n++}';

  void changed() => notifyListeners();
  void log(String what) => audit.insert(0, Activity(me?.name ?? 'System', what, DateTime.now()));

  bool get isAdmin => me?.admin ?? false;
  String nameOf(String id) => id.isEmpty ? 'Unassigned' : members.firstWhere((m) => m.id == id).name;
  Recipient rec(String id) => recipients.firstWhere((r) => r.id == id);
  Category cat(String id) => categories.firstWhere((c) => c.id == id);
  Shift? shift(String id) => shifts.where((s) => s.id == id).firstOrNull;

  bool canSee(String rid) => isAdmin || (me?.assigned.contains(rid) ?? false);
  List<Recipient> get myRecipients => recipients.where((r) => !r.archived && canSee(r.id)).toList();
  bool inScope(String rid) => canSee(rid) && !rec(rid).archived && (selected.isEmpty || selected == rid);
  List<Member> get activeMembers => members.where((m) => m.status == 'Active').toList();
  List<Member> team(String rid) => members.where((m) => m.status == 'Active' && (m.admin || m.assigned.contains(rid))).toList();

  List<CareTask> tasksOn(DateTime d) => tasks.where((t) => inScope(t.recipientId) && sameDay(t.when, d)).toList()..sort((a, b) => a.when.compareTo(b.when));
  List<Observation> get myObservations => observations.where((o) => inScope(o.recipientId)).toList()..sort((a, b) => b.at.compareTo(a.at));
  List<Handover> get myHandovers => handovers.where((h) => inScope(h.recipientId)).toList()..sort((a, b) => b.end.compareTo(a.end));
  List<Shift> get myShifts => shifts.where((s) => inScope(s.recipientId)).toList()..sort((a, b) => a.start.compareTo(b.start));
  List<Notif> get myNotifs => notifs.where((n) => (n.forUser == null || n.forUser == me?.id) && (n.recipientId.isEmpty || canSee(n.recipientId))).toList()..sort((a, b) => b.at.compareTo(a.at));
  int get unread => myNotifs.where((n) => !n.read).length;

  void login(Member m) {
    me = m;
    selected = '';
    changed();
  }

  void setStatus(CareTask t, TaskStatus s, {String? note, String? reason}) {
    t.status = s;
    t.note = note;
    t.reason = reason;
    final closed = s == TaskStatus.completed || s == TaskStatus.skipped;
    t.doneBy = closed ? me!.name : null;
    t.doneAt = closed ? DateTime.now() : null;
    final extra = [note, reason].where((x) => x != null && x.isNotEmpty).join();
    t.history.insert(0, Activity(me!.name, 'Marked ${statusLabel(s)}${extra.isEmpty ? '' : ': $extra'}', DateTime.now()));
    log('Task "${t.title}" marked ${statusLabel(s)}');
    changed();
  }

  void addObservation(Observation o) {
    observations.add(o);
    log('Observation "${o.title}" recorded');
    if (o.priority != Priority.normal) {
      notifs.add(Notif('obs', '${o.priority == Priority.urgent ? 'Urgent' : 'Important'} observation', '${o.title} – ${rec(o.recipientId).name}', DateTime.now(), recipientId: o.recipientId, refId: o.id));
    }
    changed();
  }

  /// Fills a handover with the current state of the shift day.
  void collect(Handover h) {
    final ts = tasks.where((t) => t.recipientId == h.recipientId && sameDay(t.when, h.start)).toList()..sort((a, b) => a.when.compareTo(b.when));
    final os = observations.where((o) => o.recipientId == h.recipientId && !o.at.isBefore(dayOf(h.start)) && o.at.isBefore(h.end.add(const Duration(hours: 1)))).toList()..sort((a, b) => a.at.compareTo(b.at));
    h.tasks = [for (final t in ts) TaskSnap(this, t)];
    h.observations = [for (final o in os) ObsSnap(o)];
    h.careInstructions = rec(h.recipientId).instructions;
  }

  void submit(Handover h) {
    collect(h);
    h.submittedAt = DateTime.now();
    h.status = h.incomingId.isEmpty ? HandoverStatus.submitted : HandoverStatus.awaiting;
    if (!handovers.contains(h)) handovers.add(h);
    shift(h.shiftId)?.status = 'Ended';
    log('Handover submitted for ${rec(h.recipientId).name}');
    notifs.add(Notif('handover', 'Handover awaiting acknowledgement', '${nameOf(h.outgoingId)} submitted the ${h.shiftType} handover for ${rec(h.recipientId).name}', DateTime.now(),
        recipientId: h.recipientId, refId: h.id, forUser: h.incomingId.isEmpty ? null : h.incomingId));
    changed();
  }

  bool canAck(Handover h) =>
      (h.status == HandoverStatus.awaiting || h.status == HandoverStatus.submitted) && h.outgoingId != me!.id && (h.incomingId.isEmpty || h.incomingId == me!.id);

  void acknowledge(Handover h, String comment) {
    h.status = HandoverStatus.acknowledged;
    h.acks.add(Note(me!.name, comment, DateTime.now()));
    log('Handover acknowledged for ${rec(h.recipientId).name}');
    notifs.add(Notif('handover', 'Handover acknowledged', '${me!.name} acknowledged your handover', DateTime.now(), recipientId: h.recipientId, refId: h.id, forUser: h.outgoingId));
    changed();
  }

  void seed() {
    tasks = [];
    handovers = [];
    final now = DateTime.now();
    final today = dayOf(now);
    DateTime at(int day, int h, [int m = 0]) => DateTime(today.year, today.month, today.day + day, h, m);
    recipients = [
      Recipient('r1', 'Kamala Sharma', DateTime(1944, 3, 12), 'Female', 'Lives with family. Enjoys morning walks and devotional music.', 'Priya Sharma', '+91 98765 43210', 'Always use the walking frame. Offer water every two hours.', 'Penicillin'),
      Recipient('r2', 'Rajan Sharma', DateTime(1940, 8, 25), 'Male', 'Hard of hearing in the left ear. Prefers tea at 4 PM.', 'Arjun Sharma', '+91 98765 11223', 'Speak slowly from the right side. Low-salt meals only.', 'Peanuts'),
      Recipient('r3', 'Meera Iyer', DateTime(1951, 11, 2), 'Female', 'Recovering after a knee operation.', 'Divya Iyer', '+91 99887 76655', 'Keep the leg raised when resting.', ''),
    ];
    members = [
      Member('m1', 'Priya Sharma', 'admin@caresync.app', '+91 98765 43210', true, 'Active', {'r1', 'r2', 'r3'}),
      Member('m2', 'Arjun Sharma', 'caregiver@caresync.app', '+91 98765 11223', false, 'Active', {'r1', 'r2'}),
      Member('m3', 'Divya Iyer', 'divya@example.com', '+91 99887 76655', false, 'Active', {'r1', 'r3'}),
      Member('m4', 'Rohan Mehta', 'rohan@example.com', '+91 90000 12345', false, 'Invited', {'r2'}),
    ];
    categories = [
      Category('c1', 'Medication', Icons.medication_outlined, const Color(0xFF2563EB)),
      Category('c2', 'Meals and Nutrition', Icons.restaurant_outlined, const Color(0xFFC2570C)),
      Category('c3', 'Personal Hygiene', Icons.shower_outlined, const Color(0xFF0E7490)),
      Category('c4', 'Mobility and Exercise', Icons.directions_walk, const Color(0xFF15803D)),
      Category('c5', 'Medical Appointments', Icons.event_outlined, const Color(0xFF7C3AED)),
      Category('c6', 'Monitoring', Icons.monitor_heart_outlined, const Color(0xFFBE185D)),
      Category('c7', 'Household Assistance', Icons.home_outlined, const Color(0xFF854D0E)),
      Category('c8', 'Other', Icons.more_horiz, const Color(0xFF475569)),
    ];
    final plan = [
      ('Morning medicines', 'c1', 'r1', 'm2', 8, 0, Priority.urgent),
      ('Breakfast and fluids', 'c2', 'r1', 'm2', 8, 30, Priority.normal),
      ('Assisted bath', 'c3', 'r1', 'm3', 10, 0, Priority.normal),
      ('Record blood pressure', 'c6', 'r2', 'm2', 9, 0, Priority.important),
      ('Short walk in garden', 'c4', 'r1', 'm2', 11, 0, Priority.normal),
      ('Lunch – low salt', 'c2', 'r2', 'm1', 13, 0, Priority.normal),
      ('Knee exercises', 'c4', 'r3', 'm3', 15, 0, Priority.important),
      ('Change bed linen', 'c7', 'r2', 'm2', 17, 0, Priority.normal),
      ('Evening medicines', 'c1', 'r1', 'm1', 20, 0, Priority.urgent),
      ('Prepare for bed', 'c3', 'r1', 'm1', 21, 30, Priority.normal),
    ];
    for (var d = -12; d <= 3; d++) {
      for (var i = 0; i < plan.length; i++) {
        final (title, c, r, m, h, mi, p) = plan[i];
        final t = CareTask(newId(), title, c, r, m, at(d, h, mi), priority: p, recurrence: 'Daily', desc: 'Part of the daily care routine.');
        t.history.add(Activity('Priya Sharma', 'Created task', at(d - 1, 18)));
        final skip = d < 0 ? (i * 3 + d * 5) % 11 == 0 : d == 0 && i == 2;
        final done = d < 0 ? (i + d * 3) % 7 != 0 : d == 0 && (i < 2 || i == 3);
        if (skip || done) {
          t.status = skip ? TaskStatus.skipped : TaskStatus.completed;
          t.doneBy = nameOf(m);
          final x = at(d, h, mi + 10);
          t.doneAt = x.isAfter(now) ? now : x;
          if (skip) t.reason = 'Preferred to rest';
          if (!skip && i == 0) t.note = 'Taken with food';
          t.history.insert(0, Activity(t.doneBy!, 'Marked ${statusLabel(t.status)}', t.doneAt!));
        } else if (d == 0 && i == 4) {
          t.status = TaskStatus.inProgress;
          t.history.insert(0, Activity('Arjun Sharma', 'Marked In Progress', now));
        }
        tasks.add(t);
      }
    }
    DateTime ago(int h) => now.subtract(Duration(hours: h));
    observations = [
      Observation(newId(), 'Unsteady when standing', 'Needed extra support getting up from the chair. Walking frame kept within reach.', 'Mobility', 'r1', 'Arjun Sharma', ago(1), Priority.urgent),
      Observation(newId(), 'Ate half of breakfast', 'Said they were not hungry. Drank a full glass of water.', 'Appetite', 'r1', 'Arjun Sharma', ago(3), Priority.important),
      Observation(newId(), 'Good mood', 'Enjoyed a phone call with the grandchildren.', 'Behaviour', 'r2', 'Priya Sharma', ago(5), Priority.normal),
      Observation(newId(), 'Slept through the night', 'No wake-ups noted.', 'Sleep', 'r1', 'Divya Iyer', ago(26), Priority.normal),
      Observation(newId(), 'Knee stiff after exercise', 'Rested with leg raised for 30 minutes.', 'Discomfort', 'r3', 'Divya Iyer', ago(28), Priority.important, attachment: true),
    ];
    observations[1].followUps.add(Note('Priya Sharma', 'Will offer a light snack before lunch.', ago(2)));
    final h0 = DateTime(now.year, now.month, now.day, now.hour);
    shifts = [
      Shift('s1', 'Morning', 'r1', h0.hour >= 5 ? h0.subtract(const Duration(hours: 5)) : today, h0.add(const Duration(hours: 3)), 'm2', 'm1', 'Active', notes: 'Physio visit expected.'),
      Shift('s2', 'Evening', 'r1', h0.add(const Duration(hours: 3)), h0.add(const Duration(hours: 11)), 'm1', 'm3', 'Upcoming'),
      Shift('s3', 'Afternoon', 'r2', h0.add(const Duration(hours: 2)), h0.add(const Duration(hours: 8)), 'm1', 'm2', 'Upcoming'),
    ];
    void hand(String r, int day, String type, int from, int to, String out, String inc, bool ack, String notes, String next) {
      final h = Handover(newId(), r, '', type, at(day, from), at(day, to), out, inc, notes: notes, instructions: next);
      collect(h);
      h.submittedAt = at(day, to, 5);
      h.status = ack ? HandoverStatus.acknowledged : HandoverStatus.awaiting;
      if (ack) h.acks.add(Note(nameOf(inc), 'Reviewed, thank you.', at(day, to, 20)));
      handovers.add(h);
    }

    hand('r1', -1, 'Evening', 14, 22, 'm3', 'm1', false, 'A calm evening overall. Watched TV after dinner.', 'Please check water intake and keep the hallway light on.');
    hand('r2', -1, 'Morning', 7, 14, 'm1', 'm2', false, 'Visitors came at noon.', 'Encourage a short rest after lunch.');
    hand('r1', -2, 'Morning', 7, 14, 'm2', 'm3', true, 'Completed the garden walk without difficulty.', 'Refill the medicine organiser.');
    hand('r1', -3, 'Evening', 14, 22, 'm1', 'm2', true, 'Went to bed early.', 'Breakfast a little later than usual.');
    hand('r3', -2, 'Afternoon', 13, 19, 'm3', 'm1', true, 'Knee exercises went well.', 'Keep the ice pack in the freezer.');
    notifs = [
      Notif('handover', 'Handover awaiting acknowledgement', 'Divya Iyer submitted the Evening handover for Kamala Sharma', at(-1, 22, 5), recipientId: 'r1', refId: handovers[0].id, forUser: 'm1'),
      Notif('handover', 'Handover awaiting acknowledgement', 'Priya Sharma submitted the Morning handover for Rajan Sharma', at(-1, 14, 5), recipientId: 'r2', refId: handovers[1].id, forUser: 'm2'),
      Notif('obs', 'Urgent observation', 'Unsteady when standing – Kamala Sharma', ago(1), recipientId: 'r1', refId: observations[0].id),
      Notif('task', 'Upcoming task', 'Evening medicines at 8:00 PM', ago(2), recipientId: 'r1', refId: tasks.firstWhere((t) => t.title == 'Evening medicines' && sameDay(t.when, now)).id),
      Notif('invite', 'Invitation sent', 'Rohan Mehta was invited to join', ago(30), forUser: 'm1'),
    ];
    audit = [Activity('Priya Sharma', 'Invited Rohan Mehta', ago(30))];
  }
}

String statusLabel(TaskStatus s) => const ['Pending', 'In Progress', 'Completed', 'Skipped'][s.index];
String handoverLabel(HandoverStatus s) => const ['Draft', 'Submitted', 'Awaiting acknowledgement', 'Acknowledged'][s.index];
String priorityLabel(Priority p) => const ['Normal', 'Important', 'Urgent'][p.index];
