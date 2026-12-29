import 'package:material_ui/material_ui.dart';

import 'civic.dart';
import 'theme.dart';
import 'login.dart';

final store = CivicStore();

void main() => runApp(
  MaterialApp(
    title: 'CivicCare Connect',
    theme: theme,
    builder: (_, child) => Backdrop(child: child!),
    home: const LoginPage(),
  ),
);

void push(BuildContext c, Widget page) =>
    Navigator.push(c, MaterialPageRoute(builder: (_) => Backdrop(child: page)));

/// Common page frame: large title on tabs, centred title with back button elsewhere.
class Screen extends StatelessWidget {
  const Screen(this.title, this.children, {super.key, this.tab = false});
  final String title;
  final List<Widget> Function(BuildContext) children;
  final bool tab;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      backgroundColor: Colors.transparent,
      scrolledUnderElevation: 0,
      centerTitle: !tab,
      title: Text(title, style: sized(tab ? 28 : 17, FontWeight.w600)),
    ),
    body: ListenableBuilder(
      listenable: store,
      builder: (context, _) => ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: children(context),
      ),
    ),
  );
}

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int tab = 0;

  Widget page() => switch (tab) {
    0 => Screen(
      'Hello, Citizen',
      tab: true,
      (c) => [
        Pill(
          'Report an issue',
          () => push(c, const NewReport()),
          icon: Icons.add,
        ),
        Row(
          children: [
            stat(
              store.reports.where((r) => r.status != 'resolved').length,
              'Open',
            ),
            const SizedBox(width: 12),
            stat(store.reports.where((r) => r.overdue).length, 'Overdue'),
            const SizedBox(width: 12),
            stat(
              store.reports.where((r) => r.status == 'resolved').length,
              'Resolved',
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(top: 20, bottom: 12),
          child: Text('Recent reports', style: sized(17, FontWeight.w600)),
        ),
        for (final r in store.reports.take(3)) ReportRow(r),
      ],
    ),
    1 => Screen(
      'Reports',
      tab: true,
      (_) => [for (final r in store.reports) ReportRow(r)],
    ),
    2 => Screen(
      'Alerts',
      tab: true,
      (c) => [
        for (final (title, body, id) in alerts)
          Panel(
            onTap: () =>
                push(c, Detail(store.reports.firstWhere((r) => r.id == id))),
            child: ListTile(title: Text(title), subtitle: Text(body)),
          ),
      ],
    ),
    _ => Screen(
      'Contacts',
      tab: true,
      (_) => [
        for (final (dept, name, phone) in departments)
          Panel(
            child: ListTile(
              leading: badge(dept),
              title: Text(name),
              subtitle: Text('$dept\n$phone'),
            ),
          ),
      ],
    ),
  };

  Widget stat(int value, String label) => Expanded(
    child: Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$value', style: sized(28, FontWeight.w600, green)),
          Text(label, style: sized(13, FontWeight.w400, grey)),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    body: page(),
    bottomNavigationBar: NavigationBar(
      backgroundColor: Colors.white,
      indicatorColor: const Color(0xFFDAF5E0),
      selectedIndex: tab,
      onDestinationSelected: (i) => setState(() => tab = i),
      destinations: const [
        NavigationDestination(
          icon: Icon(Icons.home_outlined),
          selectedIcon: Icon(Icons.home),
          label: 'Home',
        ),
        NavigationDestination(
          icon: Icon(Icons.description_outlined),
          selectedIcon: Icon(Icons.description),
          label: 'Reports',
        ),
        NavigationDestination(
          icon: Icon(Icons.notifications_outlined),
          selectedIcon: Icon(Icons.notifications),
          label: 'Alerts',
        ),
        NavigationDestination(
          icon: Icon(Icons.phone_outlined),
          selectedIcon: Icon(Icons.phone),
          label: 'Contacts',
        ),
      ],
    ),
  );
}

Widget badge(String dept) => CircleAvatar(
  radius: 22,
  backgroundColor: green.withValues(alpha: .1),
  child: Icon(switch (dept) {
    'Engineering' => Icons.construction,
    'Water supply' => Icons.water_drop,
    'Electrical' => Icons.bolt,
    'Animal control' => Icons.pets,
    _ => Icons.delete,
  }, color: green),
);

Widget chip(Report r) {
  final (bg, fg) = r.overdue
      ? (const Color(0xFFFDE3E6), const Color(0xFFA50E26))
      : switch (r.status) {
          'resolved' => (const Color(0xFFDAF5E0), const Color(0xFF0A6B22)),
          'in_progress' => (const Color(0xFFFFEFCF), const Color(0xFF7A4B00)),
          'assigned' ||
          'inspected' => (const Color(0xFFDCEBFF), const Color(0xFF12509E)),
          _ => (const Color(0xFFE9EEF1), const Color(0xFF4A5360)),
        };
  return Container(
    margin: const EdgeInsets.only(top: 6),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(99),
    ),
    child: Text(r.label, style: sized(13, FontWeight.w500, fg)),
  );
}

Widget summary(Report r) => Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
    Text(
      r.title,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: sized(17, FontWeight.w600),
    ),
    Text(r.location, style: sized(13, FontWeight.w400, grey)),
    chip(r),
  ],
);

class ReportRow extends StatelessWidget {
  const ReportRow(this.r, {super.key});
  final Report r;
  @override
  Widget build(BuildContext context) => Panel(
    onTap: () => push(context, Detail(r)),
    child: Row(
      children: [
        badge(r.dept),
        const SizedBox(width: 12),
        Expanded(child: summary(r)),
        const Icon(Icons.chevron_right, color: grey),
      ],
    ),
  );
}

class Detail extends StatelessWidget {
  const Detail(this.r, {super.key});
  final Report r;

  @override
  Widget build(BuildContext context) => Screen('Report ${r.id}', (_) {
    final at = statusLabels.keys.toList().indexOf(r.status);
    final steps = statusLabels.values.toList();
    return [
      Panel(child: summary(r)),
      Panel(
        child: Column(
          children: [
            for (var i = 0; i < steps.length; i++)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Icon(
                      i <= at ? Icons.circle : Icons.circle_outlined,
                      size: 10,
                      color: i <= at ? green : grey,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        steps[i],
                        style: sized(15, FontWeight.w400, i <= at ? ink : grey),
                      ),
                    ),
                    Text(
                      i <= at ? 'Done' : 'Pending',
                      style: sized(13, FontWeight.w400, grey),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
      if (r.canEscalate)
        Pill(
          'Escalate complaint (level ${r.escalation + 1})',
          () => store.escalate(r),
          outline: true,
          color: red,
        ),
      if (r.status == 'resolved')
        Panel(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var s = 1; s <= 5; s++)
                IconButton(
                  onPressed: () => store.rate(r, s),
                  color: const Color(0xFFF5A300),
                  icon: Icon(
                    s <= (r.rating ?? 0) ? Icons.star : Icons.star_border,
                  ),
                ),
            ],
          ),
        ),
    ];
  });
}

class NewReport extends StatefulWidget {
  const NewReport({super.key});
  @override
  State<NewReport> createState() => _NewReportState();
}

class _NewReportState extends State<NewReport> {
  final description = TextEditingController();
  final location = TextEditingController();

  @override
  void dispose() {
    description.dispose();
    location.dispose();
    super.dispose();
  }

  void submit() {
    final d = description.text.trim(), l = location.text.trim();
    if (d.length < 10 || l.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Describe the problem and add the street and ward.'),
        ),
      );
      return;
    }
    store.submit(d, l);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Screen(
    'Report an issue',
    (_) => [
      TextField(
        controller: description,
        maxLines: 4,
        onChanged: (_) => setState(() {}),
        decoration: const InputDecoration(labelText: 'Description'),
      ),
      const SizedBox(height: 16),
      TextField(
        controller: location,
        decoration: const InputDecoration(labelText: 'Location'),
      ),
      const SizedBox(height: 16),
      Panel(
        child: Text(
          'Suggested department: ${description.text.isEmpty ? '-' : suggestDepartment(description.text)}',
          style: sized(15, FontWeight.w500),
        ),
      ),
      Pill('Submit complaint', submit, icon: Icons.auto_awesome),
      Pill('Cancel', () => Navigator.pop(context), outline: true, color: ink),
    ],
  );
}
