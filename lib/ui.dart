import 'package:material_ui/material_ui.dart';
import 'data.dart';

const blue = Color(0xFF2563EB), teal = Color(0xFF0D9488), ink = Color(0xFF0F172A), muted = Color(0xFF5B6B80), line = Color(0xFFE2E8F0), bg = Color(0xFFF6F9FC);
const green = Color(0xFF15803D), amber = Color(0xFFB45309), red = Color(0xFFDC2626), slate = Color(0xFF64748B);

ThemeData appTheme() {
  final s = ColorScheme.fromSeed(seedColor: blue, primary: blue, secondary: teal, surface: Colors.white, error: red);
  final r = RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));
  OutlineInputBorder b(Color c) => OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c));
  return ThemeData(
    colorScheme: s,
    scaffoldBackgroundColor: bg,
    appBarTheme: const AppBarTheme(
        backgroundColor: Colors.white, surfaceTintColor: Colors.white, foregroundColor: ink, titleTextStyle: TextStyle(color: ink, fontSize: 18, fontWeight: FontWeight.w700), shape: Border(bottom: BorderSide(color: line))),
    inputDecorationTheme: InputDecorationTheme(
        filled: true, fillColor: Colors.white, border: b(line), enabledBorder: b(line), focusedBorder: b(blue), contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14)),
    filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(minimumSize: const Size(48, 48), shape: r)),
    outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48), shape: r, side: const BorderSide(color: line), backgroundColor: Colors.white)),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    dividerTheme: const DividerThemeData(color: line),
  );
}

const _mon = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const wdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
String fDate(DateTime d) => '${d.day} ${_mon[d.month - 1]} ${d.year}';
String fDay(DateTime d) {
  final n = DateTime.now();
  final diff = DateTime.utc(d.year, d.month, d.day).difference(DateTime.utc(n.year, n.month, n.day)).inDays;
  return switch (diff) { 0 => 'Today', -1 => 'Yesterday', 1 => 'Tomorrow', _ => '${wdays[d.weekday - 1]} ${d.day} ${_mon[d.month - 1]}' };
}

String fTime(DateTime d) => '${d.hour % 12 == 0 ? 12 : d.hour % 12}:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'AM' : 'PM'}';
String fDT(DateTime d) => '${fDay(d)}, ${fTime(d)}';

void toast(BuildContext c, String m) => ScaffoldMessenger.of(c)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(m), duration: const Duration(seconds: 2)));

Future<T?> go<T>(BuildContext c, Widget w) => Navigator.of(c).push<T>(MaterialPageRoute(builder: (_) => w));

Future<bool> confirm(BuildContext c, String title, String body, String action, {bool danger = true}) async =>
    await showDialog<bool>(
        context: c,
        builder: (d) => AlertDialog(title: Text(title), content: Text(body), actions: [
              TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
              FilledButton(style: danger ? FilledButton.styleFrom(backgroundColor: red) : null, onPressed: () => Navigator.pop(d, true), child: Text(action)),
            ])) ??
    false;

/// Rebuilds whenever the in-memory store changes.
class Live extends StatelessWidget {
  final WidgetBuilder builder;
  const Live(this.builder, {super.key});
  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: db, builder: (c, _) => builder(c));
}

class Panel extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final Color? border;
  final EdgeInsets padding;
  const Panel({super.key, required this.child, this.onTap, this.border, this.padding = const EdgeInsets.all(14)});
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
          color: Colors.white,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: border ?? line)),
          child: InkWell(onTap: onTap, child: Padding(padding: padding, child: SizedBox(width: double.infinity, child: child)))));
}

class Tag extends StatelessWidget {
  final String text;
  final Color color;
  final IconData? icon;
  const Tag(this.text, this.color, {super.key, this.icon});
  @override
  Widget build(BuildContext context) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: color.withValues(alpha: .1), borderRadius: BorderRadius.circular(20)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) Padding(padding: const EdgeInsets.only(right: 4), child: Icon(icon, size: 13, color: color)),
        Flexible(child: Text(text, overflow: TextOverflow.ellipsis, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600))),
      ]));
}

Color statusColor(TaskStatus s) => [amber, blue, green, slate][s.index];
IconData statusIcon(TaskStatus s) => [Icons.schedule, Icons.timelapse, Icons.check_circle, Icons.do_not_disturb_on_outlined][s.index];
Widget statusBadge(TaskStatus s) => Tag(statusLabel(s), statusColor(s), icon: statusIcon(s));
Widget priorityBadge(Priority p) => Tag(priorityLabel(p), p == Priority.urgent ? red : amber, icon: p == Priority.urgent ? Icons.warning_amber : Icons.flag_outlined);
Widget handoverBadge(HandoverStatus s) =>
    Tag(handoverLabel(s), [slate, blue, amber, green][s.index], icon: [Icons.edit_outlined, Icons.send_outlined, Icons.hourglass_top, Icons.verified_outlined][s.index]);

class Avatar extends StatelessWidget {
  final String name;
  final double size;
  final bool photo;
  const Avatar(this.name, {super.key, this.size = 44, this.photo = false});
  @override
  Widget build(BuildContext context) {
    final p = name.trim().split(RegExp(r'\s+'));
    final i = (p.first.isEmpty ? '?' : p.first[0]) + (p.length > 1 ? p.last[0] : '');
    return CircleAvatar(
        radius: size / 2,
        backgroundColor: photo ? teal : const Color(0xFFDBEAFE),
        child: photo ? Icon(Icons.face, color: Colors.white, size: size * .6) : Text(i.toUpperCase(), style: TextStyle(color: blue, fontWeight: FontWeight.w700, fontSize: size * .34)));
  }
}

class Heading extends StatelessWidget {
  final String text;
  final String? action;
  final VoidCallback? onAction;
  const Heading(this.text, {super.key, this.action, this.onAction});
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 8),
      child: Row(children: [
        Expanded(child: Text(text, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: ink))),
        if (action != null) TextButton(onPressed: onAction, child: Text(action!)),
      ]));
}

class Empty extends StatelessWidget {
  final IconData icon;
  final String text;
  const Empty(this.icon, this.text, {super.key});
  @override
  Widget build(BuildContext context) => Panel(
      child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 24),
          child: Column(children: [Icon(icon, size: 36, color: const Color(0xFF94A3B8)), const SizedBox(height: 8), Text(text, textAlign: TextAlign.center, style: const TextStyle(color: muted))])));
}

class KV extends StatelessWidget {
  final String k, v;
  const KV(this.k, this.v, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 118, child: Text(k, style: const TextStyle(color: muted, fontSize: 13))),
        Expanded(child: Text(v.isEmpty ? '—' : v, style: const TextStyle(color: ink, fontWeight: FontWeight.w500))),
      ]));
}

const title = TextStyle(fontWeight: FontWeight.w600, fontSize: 15, color: ink);
const sub = TextStyle(color: muted, fontSize: 13);

class SearchBox extends StatelessWidget {
  final String hint;
  final ValueChanged<String> onChanged;
  const SearchBox(this.hint, this.onChanged, {super.key});
  @override
  Widget build(BuildContext context) =>
      Padding(padding: const EdgeInsets.only(bottom: 10), child: TextField(onChanged: (v) => onChanged(v.toLowerCase()), decoration: InputDecoration(hintText: hint, prefixIcon: const Icon(Icons.search))));
}

class Chips<T> extends StatelessWidget {
  final Map<T, String> options;
  final T value;
  final ValueChanged<T> onChanged;
  const Chips(this.options, this.value, this.onChanged, {super.key});
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(children: [
        for (final e in options.entries)
          Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                  label: Text(e.value), selected: e.key == value, showCheckmark: false, onSelected: (_) => onChanged(e.key), backgroundColor: Colors.white, selectedColor: const Color(0xFFDBEAFE), side: const BorderSide(color: line)))
      ]));
}

class LivePage extends StatelessWidget {
  final String name;
  final WidgetBuilder builder;
  final List<Widget> Function(BuildContext)? actions;
  const LivePage(this.name, this.builder, {super.key, this.actions});
  @override
  Widget build(BuildContext context) => Live((c) => Scaffold(
      appBar: AppBar(title: Text(name), actions: actions?.call(c)), body: SafeArea(child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 860), child: builder(c))))));
}

const pad = EdgeInsets.fromLTRB(16, 14, 16, 96);

// ---------- Generic validated form ----------
enum FT { text, pick, date, time, multi, toggle }

class F {
  final String key, label;
  final FT type;
  final bool req;
  final int lines;
  final Map<String, String> options;
  final String? Function(String)? check;
  final bool Function(Map<String, dynamic>)? showIf;
  final TextInputType? kb;
  final bool secret;
  const F(this.key, this.label, {this.type = FT.text, this.req = false, this.lines = 1, this.options = const {}, this.check, this.showIf, this.kb, this.secret = false});
}

String? emailCheck(String v) => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v.trim()) ? null : 'Enter a valid email address';
String? phoneCheck(String v) => v.isEmpty || RegExp(r'^[+\d][\d\s-]{6,}$').hasMatch(v) ? null : 'Enter a valid phone number';

class FormPage extends StatefulWidget {
  final String name, action;
  final List<F> fields;
  final Map<String, dynamic> init;

  /// Return an error message to keep the form open, or null to close it.
  final String? Function(Map<String, dynamic>) onSave;
  const FormPage(this.name, this.fields, this.init, this.onSave, {super.key, this.action = 'Save'});
  @override
  State<FormPage> createState() => _FormPageState();
}

class _FormPageState extends State<FormPage> {
  final key = GlobalKey<FormState>();
  late final Map<String, dynamic> v = {...widget.init};
  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: Text(widget.name)),
      bottomNavigationBar: SafeArea(child: Padding(padding: EdgeInsets.fromLTRB(16, 8, 16, 12 + MediaQuery.viewInsetsOf(context).bottom), child: FilledButton(onPressed: save, child: Text(widget.action)))),
      body: Form(
          key: key,
          child: Center(
              child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 640),
                  child: SingleChildScrollView(
                      padding: const EdgeInsets.all(16),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        for (final f in widget.fields)
                          if (f.showIf?.call(v) ?? true) Padding(key: ValueKey(f.key), padding: const EdgeInsets.only(bottom: 14), child: field(f))
                      ]))))));

  void save() {
    if (!key.currentState!.validate()) return toast(context, 'Please check the highlighted fields');
    final err = widget.onSave(v);
    if (err != null) return toast(context, err);
    Navigator.pop(context, true);
  }

  Widget field(F f) {
    final label = f.req ? '${f.label} *' : f.label;
    switch (f.type) {
      case FT.text:
        return TextFormField(
            initialValue: v[f.key] ?? '',
            minLines: f.lines,
            maxLines: f.lines,
            keyboardType: f.kb,
            obscureText: f.secret,
            textCapitalization: f.kb == null && !f.secret ? TextCapitalization.sentences : TextCapitalization.none,
            decoration: InputDecoration(labelText: label, alignLabelWithHint: true),
            onChanged: (x) => v[f.key] = x.trim(),
            validator: (x) => f.req && (x ?? '').trim().isEmpty ? '${f.label} is required' : f.check?.call(x ?? ''));
      case FT.pick:
        final cur = f.options.containsKey(v[f.key]) ? v[f.key] as String : null;
        return DropdownButtonFormField<String>(
            initialValue: cur,
            isExpanded: true,
            decoration: InputDecoration(labelText: label),
            items: [for (final e in f.options.entries) DropdownMenuItem(value: e.key, child: Text(e.value, overflow: TextOverflow.ellipsis))],
            onChanged: (x) => setState(() => v[f.key] = x),
            validator: (x) => f.req && (x ?? '').isEmpty ? '${f.label} is required' : null);
      case FT.date:
      case FT.time:
        final d = v[f.key] as DateTime;
        return InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () async {
              if (f.type == FT.date) {
                final p = await showDatePicker(context: context, initialDate: d, firstDate: DateTime(1900), lastDate: DateTime(2100));
                if (p != null) setState(() => v[f.key] = DateTime(p.year, p.month, p.day, d.hour, d.minute));
              } else {
                final p = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(d));
                if (p != null) setState(() => v[f.key] = DateTime(d.year, d.month, d.day, p.hour, p.minute));
              }
            },
            child: InputDecorator(
                decoration: InputDecoration(labelText: label, suffixIcon: Icon(f.type == FT.date ? Icons.calendar_today : Icons.access_time, size: 20)), child: Text(f.type == FT.date ? fDate(d) : fTime(d))));
      case FT.multi:
        final s = v[f.key] as Set<String>;
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: sub),
          const SizedBox(height: 6),
          Wrap(spacing: 8, runSpacing: 4, children: [
            for (final e in f.options.entries) FilterChip(label: Text(e.value), selected: s.contains(e.key), onSelected: (on) => setState(() => on ? s.add(e.key) : s.remove(e.key)))
          ])
        ]);
      case FT.toggle:
        return SwitchListTile(contentPadding: EdgeInsets.zero, title: Text(label), value: v[f.key] as bool, onChanged: (x) => setState(() => v[f.key] = x));
    }
  }
}

/// Bottom sheet with one text field. Returns null when cancelled.
Future<String?> askText(BuildContext c, String heading, String label, String action, {bool req = false, String init = '', String? info}) =>
    showModalBottomSheet<String>(context: c, isScrollControlled: true, backgroundColor: Colors.white, builder: (_) => _Ask(heading, label, action, req, init, info));

class _Ask extends StatefulWidget {
  final String heading, label, action, init;
  final bool req;
  final String? info;
  const _Ask(this.heading, this.label, this.action, this.req, this.init, this.info);
  @override
  State<_Ask> createState() => _AskState();
}

class _AskState extends State<_Ask> {
  late final t = TextEditingController(text: widget.init);
  String? err;
  @override
  void dispose() {
    t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SafeArea(
      child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, 20, 20, 16 + MediaQuery.viewInsetsOf(context).bottom),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(widget.heading, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            if (widget.info != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(widget.info!, style: sub)),
            const SizedBox(height: 14),
            TextField(controller: t, minLines: 2, maxLines: 4, textCapitalization: TextCapitalization.sentences, decoration: InputDecoration(labelText: widget.label, errorText: err, alignLabelWithHint: true)),
            const SizedBox(height: 14),
            FilledButton(
                onPressed: () {
                  final x = t.text.trim();
                  if (widget.req && x.isEmpty) return setState(() => err = 'This is required');
                  Navigator.pop(context, x);
                },
                child: Text(widget.action)),
          ])));
}
