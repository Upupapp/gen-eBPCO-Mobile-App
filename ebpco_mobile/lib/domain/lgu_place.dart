import '../services/lgu_service.dart';

/// The municipality's own place data.
///
/// Was `castilla.dart`: 34 hardcoded barangays, `lguCity = 'Castilla'`,
/// `lguProvince = 'Sorsogon'`, `lguPostalCode = '4713'`. Correct for
/// one LGU and wrong for an app that serves every LGU from one store listing —
/// a business in another town would have been filed against Castilla.
///
/// These are top-level GETTERS, not constants, so every existing reference
/// reads the same way while now resolving against whichever municipality the
/// person chose. The values arrive from `GET /lgu` and `GET /lgu/barangays`
/// shortly after launch; before then they are empty, and the address forms
/// already render an empty dropdown as "no options yet".

/// The chosen municipality's barangays.
List<String> get lguBarangays => LguService.instance.barangays;

/// "Castilla" — the municipality alone.
String get lguCity => LguService.instance.cityName;

/// "Sorsogon".
String get lguProvince => LguService.instance.provinceName;

/// The LGU's postal code, from its published contact details. Empty until the
/// branding call lands, which is why the forms that prefill it read it at build
/// time rather than capturing it in a field initialiser.
String get lguPostalCode => LguService.instance.postalCode;

String _foldPlace(String? value) => (value ?? '').toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();

final _barangayMarker = RegExp(r'^(barangay|brgy|bgy|brg)\.?\s*');

/// The list's spelling of a barangay typed in any case, with or without
/// "Brgy."/"Barangay"/"Bgy.", or null when it is not one of this LGU's
/// barangays (the server's `matchBarangay`, standards round 6 Dec 2026).
/// A name that itself starts with "Barangay" ("Barangay I") matches as typed.
String? lguBarangayNamed(String? typed) {
  final folded = _foldPlace(typed);
  final key = folded.replaceFirst(_barangayMarker, '');
  if (key.isEmpty) return null;
  for (final barangay in lguBarangays) {
    final listed = _foldPlace(barangay);
    if (listed == key || listed == folded) return barangay;
  }
  return null;
}

String _foldTown(String? value) => (value ?? '').toLowerCase().replaceAll(RegExp('[^a-z0-9]'), '');

/// An address in this LGU's own town ("San Jose", "san jose ",
/// "Municipality of San Jose", the official name), where the barangay is one
/// of this LGU's (the server's in-town check). False while the LGU is not yet
/// known, so nothing is refused against an empty list.
bool isLguCity(String? city) {
  final town = _foldTown(lguCity);
  if (town.isEmpty) return false;
  final folded = _foldTown(city);
  if (folded.isEmpty) return false;
  return folded == town || folded == 'municipalityof$town' || folded == _foldTown(LguService.instance.officialName);
}

/// The barangay of an address in [city] is chosen from this LGU's list: the
/// town is this LGU's and its barangays have loaded. Until they have, the box
/// stays free text and the server checks it.
bool barangayFromList(String? city) => isLguCity(city) && lguBarangays.isNotEmpty;

const List<String> nationalities = [
  'American', 'Australian', 'Bangladeshi', 'British', 'Bruneian', 'Burmese', 'Cambodian', 'Canadian',
  'Chinese', 'Emirati', 'Filipino', 'French', 'German', 'Indian', 'Indonesian', 'Italian', 'Japanese',
  'Jordanian', 'Kuwaiti', 'Lao', 'Malaysian', 'Mongolian', 'Nepalese', 'New Zealander', 'Pakistani',
  'Qatari', 'Russian', 'Saudi Arabian', 'Singaporean', 'South Korean', 'Spanish', 'Sri Lankan',
  'Taiwanese', 'Thai', 'Timorese', 'Vietnamese', 'Other',
];
