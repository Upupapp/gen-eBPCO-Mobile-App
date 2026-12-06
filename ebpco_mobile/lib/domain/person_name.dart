/// A person's name as the citizen types it (standards round, 6 Dec 2026):
/// first, middle (optional), last and a suffix chosen from a list. The server
/// normalises every part (trim, collapse spaces, a part typed all lower or ALL
/// CAPS is capitalised, mixed case kept as typed) and answers the display
/// `name` ("Juan S. Dela Cruz Jr."), which is what screens show. The app
/// never splits a name or changes its case itself.
library;

/// The suffix select's "no suffix" choice.
const noSuffix = 'None';

/// The suffixes the select offers, after [noSuffix].
const suffixChoices = ['Jr.', 'Sr.', 'II', 'III', 'IV', 'V'];

/// Every option of the suffix select, "None" first.
const suffixOptions = [noSuffix, ...suffixChoices];

/// What the select shows for a stored suffix: the list's spelling, "None" for
/// none, or the stored text itself when it is not on the list (kept as typed).
String suffixOptionOf(String? stored) {
  final value = stored?.trim() ?? '';
  if (value.isEmpty) return noSuffix;
  for (final choice in suffixChoices) {
    if (choice.replaceAll('.', '').toLowerCase() == value.replaceAll('.', '').toLowerCase()) return choice;
  }
  return value;
}

/// What is sent for the select's choice: null for "None".
String? suffixValueOf(String option) => option == noSuffix ? null : option;

/// A name part as it is sent: trimmed only. Case and inner spacing are the
/// server's to normalise, so a mixed-case "de la Cruz" stays as typed.
String namePart(String typed) => typed.trim();
