import 'package:flutter/foundation.dart';

const statusLabels = {
  'submitted': 'Submitted',
  'assigned': 'Supervisor assigned',
  'inspected': 'Inspection completed',
  'in_progress': 'In progress',
  'needs_verification': 'Needs verification',
  'resolved': 'Resolved',
};

// name, supervisor, phone
const departments = [
  ('Engineering', 'R. Kumar', '+91 98765 43210'),
  ('Water supply', 'M. Devi', '+91 98765 43211'),
  ('Solid waste management', 'P. Nair', '+91 98765 43212'),
  ('Electrical', 'V. Singh', '+91 98765 43213'),
  ('Animal control', 'T. Das', '+91 98765 43214'),
];

String suggestDepartment(String text) {
  const keywords = {
    'Water supply': 'water|pipe|leak|tap|sewage|supply',
    'Electrical': 'light|lamp|electric|wire|power|pole',
    'Solid waste management': 'garbage|waste|trash|bin|dump|litter',
    'Animal control': 'dog|cattle|cow|animal|monkey|stray',
  };
  for (final e in keywords.entries) {
    if (RegExp(e.value, caseSensitive: false).hasMatch(text)) return e.key;
  }
  return 'Engineering';
}

class Report {
  Report(this.id, this.title, this.dept, this.location,
      {this.status = 'submitted', this.overdueDays = 0});
  final String id, title, dept, location;
  String status;
  int overdueDays, escalation = 0;
  int? rating;

  bool get overdue => status != 'resolved' && overdueDays > 0;
  bool get canEscalate => overdue && escalation < 3;
  String get label => overdue
      ? 'Overdue by $overdueDays ${overdueDays == 1 ? 'day' : 'days'}'
      : statusLabels[status]!;
}

class CivicStore extends ChangeNotifier {
  final reports = <Report>[
    Report('CR-1050', 'Road crack', 'Engineering', 'Station Road, Ward 8', status: 'assigned'),
    Report('CR-1047', 'Water pipe leak', 'Water supply', 'Temple Street, Ward 12', status: 'assigned'),
    Report('CR-1042', 'Pothole on Main Road', 'Engineering', 'Main Road, Ward 12', status: 'in_progress', overdueDays: 2)..escalation = 1,
    Report('CR-1031', 'Streetlight not working', 'Electrical', 'Lake View Road, Ward 12', status: 'resolved'),
  ];
  int _next = 1051;

  void submit(String description, String location) {
    reports.insert(0, Report('CR-${_next++}', description, suggestDepartment(description), location));
    notifyListeners();
  }

  void escalate(Report r) {
    if (!r.canEscalate) return;
    r.escalation++;
    notifyListeners();
  }

  void rate(Report r, int stars) {
    r.rating = stars;
    notifyListeners();
  }
}

// title, body, report id
const alerts = [
  ('Status updated', 'Work started on CR-1042.', 'CR-1042'),
  ('Overdue complaint', 'CR-1042 is past its expected date. You can escalate.', 'CR-1042'),
  ('Supervisor assigned', 'A supervisor will inspect CR-1050.', 'CR-1050'),
  ('Resolved', 'CR-1031 Streetlight fixed. Rate the supervisor.', 'CR-1031'),
];
