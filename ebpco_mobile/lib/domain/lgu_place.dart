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

const List<String> nationalities = [
  'American', 'Australian', 'Bangladeshi', 'British', 'Bruneian', 'Burmese', 'Cambodian', 'Canadian',
  'Chinese', 'Emirati', 'Filipino', 'French', 'German', 'Indian', 'Indonesian', 'Italian', 'Japanese',
  'Jordanian', 'Kuwaiti', 'Lao', 'Malaysian', 'Mongolian', 'Nepalese', 'New Zealander', 'Pakistani',
  'Qatari', 'Russian', 'Saudi Arabian', 'Singaporean', 'South Korean', 'Spanish', 'Sri Lankan',
  'Taiwanese', 'Thai', 'Timorese', 'Vietnamese', 'Other',
];
