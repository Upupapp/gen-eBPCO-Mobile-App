/// How the app writes the small things the same way everywhere (standards
/// round, 6 Dec 2026): an empty value, a count with its noun, a mobile number.
/// The Admin Portal and the Citizen portal follow the same rules.
library;

/// What a screen shows for a value nobody recorded (EV-17): never "Not
/// set", "Not recorded", "N/A" or "Not provided" — the same "—" both portals
/// show. Papers keep their own phrases ("Not on file").
const emptyValue = '—';

/// [text] trimmed, or "—" when it is empty or missing.
String orDash(String? text) {
  final value = text?.trim() ?? '';
  return value.isEmpty ? emptyValue : value;
}

/// The one plural helper (EV-22): "1 document", "3 documents"; [many] for a
/// noun that does not just take an "s" ("1 Order of Payment", "2 Orders of
/// Payment").
String plural(int count, String one, [String? many]) => '$count ${pluralWord(count, one, many)}';

/// The noun alone, agreeing with [count].
String pluralWord(int count, String one, [String? many]) => count == 1 ? one : (many ?? '${one}s');

final _mobileSeparators = RegExp(r'[\s\-.()]');
final _mobileShapes = [
  RegExp(r'^\+?63(9\d{9})$'),
  RegExp(r'^0(9\d{9})$'),
  RegExp(r'^(9\d{9})$'),
];

/// A Philippine mobile number written any way people write one — 0917…,
/// +63917…, 63917…, 917…, with spaces, dashes, dots or brackets — as the one
/// stored shape, "09171234567"; null when it is not a PH mobile (ED-09). The
/// server does the same since the standards round; doing it here too keeps an
/// older server (which takes only 09… or +639…) happy.
String? normaliseMobile(String? input) {
  final compact = (input ?? '').replaceAll(_mobileSeparators, '');
  for (final shape in _mobileShapes) {
    final match = shape.firstMatch(compact);
    if (match != null) return '0${match[1]}';
  }
  return null;
}

/// A mobile as screens show it, "0917 123 4567" (EV-18); a number in another
/// shape as given; "—" when there is none.
String formatMobile(String? stored) {
  final mobile = normaliseMobile(stored);
  if (mobile == null) return orDash(stored);
  return '${mobile.substring(0, 4)} ${mobile.substring(4, 7)} ${mobile.substring(7)}';
}

/// The hint every mobile box shows.
const mobileHint = '0917 123 4567';

/// The one message for a mobile the app cannot read.
const mobileProblem = 'Enter a Philippine mobile number, like 0917 123 4567.';

/// An email as it is sent and stored (ED-11): trimmed and lower-cased.
String normaliseEmail(String input) => input.trim().toLowerCase();
