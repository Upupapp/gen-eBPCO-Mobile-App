import 'package:ebpco_mobile/services/lgu_service.dart';

/// The sample LGU preset the gen backend's tests use (lgu-presets/sample: the
/// made-up setup of the Municipality of San Jose, Batangas, PSGC 041022000,
/// ZIP 4227), with some of its barangays from the national list. No real
/// LGU is named in this app's code or tests: every place comes from here.
const sampleBarangays = <String>[
  'Aguila',
  'Balagtasin',
  'Balagtasin I',
  'Bigain I',
  'Lalayat',
  'Poblacion Barangay I',
  'Poblacion Barangay II',
  'Santo Cristo',
  'Taysan',
  'Tugtug',
];

const _hours = 'Monday–Friday, 8:00 AM–5:00 PM';

Map<String, dynamic> _office(String name, String shortName, {String email = '', String phone = '', String address = ''}) =>
    {'name': name, 'shortName': shortName, 'email': email, 'phone': phone, 'hours': _hours, 'address': address};

/// `GET /lgu` for the sample preset, as the API serves it (no seal, photo or
/// forms; no published address, phone or email). [contact] and [offices]
/// replace those groups' fields, as a test that needs them sets them.
Map<String, dynamic> sampleLguBody({
  Map<String, String> contact = const {},
  Map<String, Map<String, dynamic>> offices = const {},
  Map<String, dynamic>? seal,
  Map<String, dynamic>? photo,
  Map<String, dynamic> forms = const {},
}) =>
    {
      'configured': true,
      'systemName': 'eBPCO',
      'lgu': {
        'psgcCode': '041022000',
        'name': 'San Jose',
        'kind': 'municipality',
        'officialName': 'Municipality of San Jose',
        'province': {'code': '041000000', 'name': 'Batangas'},
      },
      'colours': {'primary': '#1d5fb8', 'deep': '#0b2552', 'accent': '#ffd166'},
      'seal': seal,
      'photo': photo,
      'contact': {
        'address': '',
        'phone': '',
        'email': '',
        'website': '',
        'zipCode': '4227',
        'landlineExample': '(043) 123 4567',
        ...contact,
      },
      'offices': {
        'obo': _office('Office of the Building Official', 'OBO'),
        'zoning': _office('Zoning Office', 'Zoning'),
        'fire': _office('Bureau of Fire Protection – San Jose Fire Station', 'BFP'),
        'health': _office('Municipal Health Office', 'MHO'),
        'treasury': _office("Municipal Treasurer's Office", 'MTO'),
        'mayor': _office('Office of the Municipal Mayor', 'Mayor’s Office'),
        for (final entry in offices.entries) entry.key: entry.value,
      },
      'forms': forms,
    };

/// An office of the sample preset with what a test publishes for it.
Map<String, dynamic> sampleOffice(String name, String shortName, {String email = '', String phone = '', String address = ''}) =>
    _office(name, shortName, email: email, phone: phone, address: address);

/// Loads the sample LGU into [LguService.instance], as `GET /lgu` ([body],
/// the preset's own by default) and `GET /lgu/barangays` would; pair with
/// [forgetSampleLgu].
void useSampleLgu([Map<String, dynamic>? body]) =>
    LguService.instance.useForTest(body: body ?? sampleLguBody(), barangays: sampleBarangays);

void forgetSampleLgu() => LguService.instance.reset();
