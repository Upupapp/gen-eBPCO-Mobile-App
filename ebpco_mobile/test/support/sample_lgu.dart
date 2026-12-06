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

/// Loads the sample LGU into [LguService.instance], as `GET /lgu` and
/// `GET /lgu/barangays` would; pair with [forgetSampleLgu].
void useSampleLgu() => LguService.instance.useForTest(
      officialName: 'Municipality of San Jose',
      cityName: 'San Jose',
      provinceName: 'Batangas',
      postalCode: '4227',
      barangays: sampleBarangays,
    );

void forgetSampleLgu() => LguService.instance.reset();
