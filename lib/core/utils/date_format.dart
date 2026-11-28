const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// `3 Oct 2026` (local time).
String formatDate(DateTime date) {
  final d = date.toLocal();
  return '${d.day} ${_months[d.month - 1]} ${d.year}';
}

/// `16 Nov 2026, 9:42 PM` (local time).
String formatDateTime(DateTime date) {
  final d = date.toLocal();
  final hour = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final minute = d.minute.toString().padLeft(2, '0');
  return '${formatDate(d)}, $hour:$minute ${d.hour < 12 ? 'AM' : 'PM'}';
}

/// "Today", "Yesterday", "12 days ago" (calendar days, local time).
String formatDaysAgo(DateTime then, DateTime now) {
  final a = then.toLocal();
  final b = now.toLocal();
  final days = DateTime(
    b.year,
    b.month,
    b.day,
  ).difference(DateTime(a.year, a.month, a.day)).inDays;
  if (days <= 0) return 'Today';
  if (days == 1) return 'Yesterday';
  return '$days days ago';
}

/// `2026-10-03`: the storage format for date fields.
String toIsoDate(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

/// "Expires today", "Expires in 14 days", "Expired 3 days ago".
String describeExpiry(int daysLeft) {
  if (daysLeft == 0) return 'Expires today';
  if (daysLeft == 1) return 'Expires tomorrow';
  if (daysLeft > 1) return 'Expires in $daysLeft days';
  if (daysLeft == -1) return 'Expired yesterday';
  return 'Expired ${-daysLeft} days ago';
}

/// "Good morning" / "Good afternoon" / "Good evening".
String greetingFor(DateTime now) {
  if (now.hour < 12) return 'Good morning';
  if (now.hour < 17) return 'Good afternoon';
  return 'Good evening';
}
