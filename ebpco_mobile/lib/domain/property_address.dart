/// The property an application is for, as its printed documents (the permit,
/// the payment receipt, the Order of Payment) show it.
///
/// The application's own "Project / Property Address" (`location`) comes
/// first: a private individual's application names no business, so reading the
/// business's address printed "Not on file" for every home (found while
/// recording, 4 Nov 2026; fixed in both portals the same way). The business's
/// registered address is used only for an application that gave none.
library;

import 'lgu_place.dart';
import 'models.dart';

/// The one barangay of this LGU [address] names, or null when it names none,
/// or more than one (a street can share a barangay's name), so nothing is
/// guessed. A name inside a longer one that also matches ("Balagtasin" in
/// "Balagtasin I", common in the national list) is the longer one's.
String? barangayIn(String address) {
  final text = address.toLowerCase();
  final named = <String>{
    for (final barangay in lguBarangays)
      if (RegExp('(^|[^a-z])${RegExp.escape(barangay.toLowerCase())}(\$|[^a-z])').hasMatch(text)) barangay,
  };
  final longest = named
      .where((name) => !named.any((other) => other != name && other.toLowerCase().contains(name.toLowerCase())))
      .toList();
  return longest.length == 1 ? longest.single : null;
}

/// The parts of an address that are filled in, joined on one line: "10 Rizal
/// Street, Barangay Aguila, San Jose, Batangas". Empty when none is.
String addressLine(List<String?> parts) =>
    parts.map((part) => part?.trim() ?? '').where((part) => part.isNotEmpty).join(', ');

final _barangayPrefix = RegExp(r'^(brgy\.?|barangay)\s+', caseSensitive: false);

/// A barangay as the standard writes it (EV-19): "Brgy. Aguila" in lists and
/// running text, "Barangay Aguila" on papers ([paper]). Empty when there is
/// none; a name already written with either prefix is not prefixed twice.
String barangayLabel(String? barangay, {bool paper = false}) {
  final name = (barangay?.trim() ?? '').replaceFirst(_barangayPrefix, '');
  if (name.isEmpty) return '';
  return '${paper ? 'Barangay' : 'Brgy.'} $name';
}

/// The ONE address helper (ED-14): "10 Rizal St., Brgy. Aguila, San Jose,
/// Batangas 4227", skipping what is blank; "Barangay" on papers ([paper]).
String addressText({String? street, String? barangay, String? city, String? province, String? postalCode, bool paper = false}) {
  final line = addressLine([street, barangayLabel(barangay, paper: paper), city, province]);
  final postal = postalCode?.trim() ?? '';
  if (postal.isEmpty) return line;
  return line.isEmpty ? postal : '$line $postal';
}

/// An application's one-line site, built the server's way (`siteLocation`,
/// standards round, ED-12): "10 Rizal St., Barangay Aguila, San Jose,
/// Batangas", skipping a blank street; the town and province are this LGU's
/// own (GET /lgu). Sent as `location` beside `siteBarangay`/`siteStreet`, so
/// an older server keeps the same text.
String siteLocation(String? street, String barangay) =>
    addressLine([street, barangayLabel(barangay, paper: true), lguCity, lguProvince]);

/// A saved application's site, to fill the barangay select and street box:
/// the server's `siteBarangay`/`siteStreet` when it sends them (in the list's
/// spelling, kept as sent even before this LGU's list has loaded); else the
/// one barangay its location names, and the rest of the location as the
/// street (the town and province dropped). Nothing is guessed when the
/// location names no barangay, or more than one: the citizen picks.
({String? barangay, String street}) siteOf({String? location, String? siteBarangay, String? siteStreet}) {
  final sent = siteBarangay?.trim() ?? '';
  if (sent.isNotEmpty) return (barangay: lguBarangayNamed(sent) ?? sent, street: siteStreet?.trim() ?? '');
  final text = location?.trim() ?? '';
  final barangay = barangayIn(text);
  if (barangay == null) return (barangay: null, street: text);
  final dropped = {lguCity.toLowerCase(), lguProvince.toLowerCase(), barangay.toLowerCase()};
  final rest = text
      .split(',')
      .map((part) => part.trim())
      .where((part) => part.isNotEmpty && !dropped.contains(part.replaceFirst(_barangayPrefix, '').toLowerCase()))
      .join(', ');
  return (barangay: barangay, street: rest);
}

/// The "Property" section: one "Location" row, printed once (design review,
/// 4 Nov 2026: a Barangay row repeated what the address already said, beside
/// an owner address that said it a third time) — the portal's `propertyRows`.
List<(String, String)> propertyRows({String? location, Business? business}) =>
    [('Location', propertyLine(location: location, business: business))];

/// The one-line property, by the same rule: the application's address as
/// filed; else the business's registered address on one line; else "Not on
/// file". The Order of Payment's "Property", and the permit's "Location".
String propertyLine({String? location, Business? business}) {
  final address = location?.trim() ?? '';
  if (address.isNotEmpty) return address;
  final registered = addressText(
    street: business?.street,
    barangay: business?.barangay,
    city: business?.city,
    province: business?.province,
    paper: true,
  );
  return registered.isNotEmpty ? registered : 'Not on file';
}
