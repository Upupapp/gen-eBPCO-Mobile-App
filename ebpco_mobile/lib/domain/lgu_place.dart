import '../services/lgu_service.dart';

/// The municipality's own place data.
///
/// Was a file of one LGU's constants (its barangays, town, province and ZIP):
/// correct for that LGU and wrong for an app that serves every LGU from one
/// store listing — a business in another town would have been filed against it.
///
/// These are top-level GETTERS, not constants, so every existing reference
/// reads the same way while now resolving against whichever municipality the
/// person chose. The values arrive from `GET /lgu` and `GET /lgu/barangays`
/// shortly after launch; before then they are empty, and the address forms
/// already render an empty dropdown as "no options yet".

/// The chosen municipality's barangays.
List<String> get lguBarangays => LguService.instance.barangays;

/// "San Jose" — the municipality alone.
String get lguCity => LguService.instance.cityName;

/// "Batangas".
String get lguProvince => LguService.instance.provinceName;

/// The LGU's postal code, from its published contact details. Empty until the
/// branding call lands, which is why the forms that prefill it read it at build
/// time rather than capturing it in a field initialiser.
String get lguPostalCode => LguService.instance.postalCode;

/// "Municipality of San Jose, Batangas": the LGU's official name and its
/// province, as papers name the issuer. Blank before the LGU is known.
String get lguOfficialPlace {
  final name = LguService.instance.officialName?.trim() ?? '';
  if (name.isEmpty) return '';
  return lguProvince.isEmpty ? name : '$name, $lguProvince';
}

/// "the Municipality of San Jose, Batangas" in running text; "the
/// Municipality" before the LGU is known (the generic wording, never a guess).
String get theLgu => lguOfficialPlace.isEmpty ? 'the Municipality' : 'the $lguOfficialPlace';

/// "the Municipality of San Jose" (no province), or "the Municipality".
String get theLguName {
  final name = LguService.instance.officialName?.trim() ?? '';
  return name.isEmpty ? 'the Municipality' : 'the $name';
}

/// "the Local Government Unit of San Jose, Batangas", or "the Local
/// Government Unit" before the LGU is known.
String get theLguUnit {
  if (lguCity.isEmpty) return 'the Local Government Unit';
  return 'the Local Government Unit of ${lguProvince.isEmpty ? lguCity : '$lguCity, $lguProvince'}';
}

/// The eyebrow over the app's name: "MUNICIPALITY OF SAN JOSE · BATANGAS", or
/// "SAN JOSE · BATANGAS" without [withKind]. Until `GET /lgu` answers, the name
/// the picker recorded; blank when there is none (never another LGU's).
String lguEyebrow({bool withKind = true}) {
  final lgu = LguService.instance;
  final official = lgu.officialName?.trim() ?? '';
  final town = withKind ? official : lgu.cityName.trim();
  final name = town.isNotEmpty ? town : (lgu.chosenName?.trim() ?? '');
  if (name.isEmpty) return '';
  final province = lgu.provinceName.trim();
  return (province.isEmpty ? name : '$name · $province').toUpperCase();
}

/// Capitalises the first letter, for a phrase above that starts a sentence.
String sentenceStart(String phrase) => phrase.isEmpty ? phrase : phrase[0].toUpperCase() + phrase.substring(1);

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
  final town = _bareTown(lguCity);
  if (town.isEmpty) return false;
  final folded = _bareTown(city);
  if (folded.isEmpty) return false;
  return folded == town || folded == _bareTown(LguService.instance.officialName);
}

/// A town name without "Municipality of" / "City of" or a closing "City", as
/// the server compares them (site-address.ts isTheLgu).
String _bareTown(String? value) =>
    _foldTown(value).replaceFirst(RegExp('^(municipalityof|cityof)'), '').replaceFirst(RegExp(r'city$'), '');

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
