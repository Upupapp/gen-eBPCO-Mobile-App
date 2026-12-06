import 'package:flutter_test/flutter_test.dart';

import 'package:ebpco_mobile/domain/dates.dart';
import 'package:ebpco_mobile/domain/display.dart';
import 'package:ebpco_mobile/domain/document_validity.dart';
import 'package:ebpco_mobile/domain/lgu_place.dart';
import 'package:ebpco_mobile/domain/models.dart';
import 'package:ebpco_mobile/domain/payment_methods.dart';
import 'package:ebpco_mobile/domain/person_name.dart';
import 'package:ebpco_mobile/domain/property_address.dart';
import 'package:ebpco_mobile/domain/status_map.dart';

import 'support/sample_lgu.dart';

/// The standards round (6 Dec 2026): one Manila date format, one mobile
/// format, one status map from the server, names in parts, a site barangay,
/// and the date paid. Fixtures use made-up names only.
void main() {
  group('dates: the Manila day, one format', () {
    test('an instant reads as its Manila day; a calendar day is never shifted', () {
      // 5:40 PM UTC on Nov 3 is 1:40 AM on Nov 4 in Manila.
      expect(formatDate('2026-11-03T17:40:00Z'), 'Nov 4, 2026');
      expect(formatDate('2026-11-04'), 'Nov 4, 2026');
      expect(formatDate(null), '—');
      expect(formatDate('  '), '—');
      expect(formatDate('soon'), 'soon');
    });

    test('a moment is "Nov 4, 2026 · 4:00 PM" in Manila', () {
      expect(formatDateTime('2026-11-04T08:00:00Z'), 'Nov 4, 2026 · 4:00 PM');
      expect(formatDateTime('2026-11-04'), 'Nov 4, 2026');
      expect(formatDateTime(null), '—');
      expect(formatTime(DateTime.utc(2026, 11, 4, 8)), '4:00 PM');
    });

    test('today is the Manila day, whatever the phone\'s zone', () {
      expect(manilaToday(DateTime.utc(2026, 11, 3, 17, 40)), '2026-11-04');
      expect(manilaToday(DateTime.utc(2026, 11, 3, 15, 59)), '2026-11-03');
      expect(daysFromManilaToday('2026-11-10', DateTime.utc(2026, 11, 3, 17, 40)), 6);
    });
  });

  group('display: mobiles, blanks, plurals', () {
    test('any Philippine shape of a mobile becomes 09XXXXXXXXX', () {
      for (final typed in ['09171234567', '0917 123 4567', '0917-123-4567', '+63 917 123 4567', '639171234567', '9171234567', '(0917) 123.4567']) {
        expect(normaliseMobile(typed), '09171234567', reason: typed);
      }
      for (final wrong in ['12345', '08171234567', '+1 917 123 4567', '', null]) {
        expect(normaliseMobile(wrong), isNull, reason: '$wrong');
      }
    });

    test('a mobile shows as "0917 123 4567"; none shows "—"', () {
      expect(formatMobile('09171234567'), '0917 123 4567');
      expect(formatMobile('+639171234567'), '0917 123 4567');
      expect(formatMobile(null), '—');
      expect(orDash('  '), '—');
      expect(orDash('Aguila'), 'Aguila');
    });

    test('one plural helper', () {
      expect(plural(1, 'day'), '1 day');
      expect(plural(2, 'day'), '2 days');
      expect(plural(0, 'copy', 'copies'), '0 copies');
      expect(normaliseEmail('  Test.Citizen@Example.TEST '), 'test.citizen@example.test');
    });
  });

  group('the status map', () {
    tearDown(StatusMap.instance.resetToFallback);

    test('the bundled copy: Expired is red, a refused ID is "ID not accepted"', () {
      final map = StatusMap.fallback();
      expect(map.fromServer, isFalse);
      expect(map.entry(StatusFamily.applicantStatus, 'Expired'), const StatusEntry('Expired', StatusColour.red));
      expect(map.entry(StatusFamily.application, 'Expired').colour, StatusColour.red);
      expect(map.entry(StatusFamily.verification, 'rejected').label, 'ID not accepted');
      expect(map.choiceLabel('receiveBy', 'pickup'), 'Pick up at the office');
    });

    test('an unknown key reads as itself, grey', () {
      expect(StatusMap.fallback().entry(StatusFamily.payment, 'Mystery'), const StatusEntry('Mystery', StatusColour.grey));
      expect(StatusMap.fallback().entry('no-such-family', 'X'), const StatusEntry('X', StatusColour.grey));
    });

    test('the server\'s answer replaces the bundled copy, and listeners hear it', () {
      var heard = 0;
      void listener() => heard++;
      StatusMap.instance.addListener(listener);
      addTearDown(() => StatusMap.instance.removeListener(listener));
      StatusMap.instance.adopt(StatusMap.fromJson({
        'families': {
          'payment': {'Paid': {'label': 'Paid in full', 'colour': 'green'}},
        },
        'choices': {
          'civilStatus': {'Single': 'Single', 'Live-in': 'Live-in'},
        },
      }, fromServer: true));
      expect(heard, 1);
      expect(StatusMap.instance.fromServer, isTrue);
      expect(StatusMap.instance.entry(StatusFamily.payment, 'Paid').label, 'Paid in full');
      expect(StatusMap.instance.civilStatusChoices.keys, ['Single', 'Live-in']);
    });

    test('an older server: the two new civil statuses are not offered', () {
      expect(StatusMap.fallback().civilStatusChoices.keys, isNot(contains('Live-in')));
      expect(StatusMap.fallback().civilStatusChoices.keys, isNot(contains('Annulled')));
      expect(StatusMap.fallback().civilStatusChoices.keys, contains('Married'));
    });
  });

  group('names', () {
    test('the suffix select: "None" first, a stored suffix in the list\'s spelling', () {
      expect(suffixOptions.first, 'None');
      expect(suffixOptionOf(null), 'None');
      expect(suffixOptionOf('jr'), 'Jr.');
      expect(suffixOptionOf('III'), 'III');
      expect(suffixValueOf('None'), isNull);
      expect(suffixValueOf('Sr.'), 'Sr.');
      expect(namePart('  de la Cruz '), 'de la Cruz', reason: 'the case is the server\'s to set');
    });

    test('the profile shows the server\'s name, else the parts and suffix', () {
      final fromServer = CitizenProfile.fromJson(_profileJson(name: 'Juana T. Mercado Jr.'));
      expect(fromServer.fullName, 'Juana T. Mercado Jr.');
      final older = CitizenProfile.fromJson(_profileJson(suffix: 'Jr.'));
      expect(older.fullName, contains('Mercado'));
      expect(older.fullName, endsWith('Jr.'));
    });
  });

  group('payments: date paid, bank reference, the shown status', () {
    test('the server\'s displayStatus, paidOn and bankReference are read', () {
      final p = PaymentEntry.fromJson(_paymentJson({'displayStatus': 'Rejected', 'paidOn': '2026-12-01', 'bankReference': ' BR-123 '}));
      expect(p.displayStatus, 'Rejected');
      expect(p.paidOn, '2026-12-01');
      expect(p.bankReference, 'BR-123');
    });

    test('an older server: a rejection reason still reads as Rejected', () {
      final p = PaymentEntry.fromJson(_paymentJson({'rejectionReason': 'Blurry receipt'}));
      expect(p.displayStatus, 'Rejected');
      expect(PaymentEntry.fromJson(_paymentJson()).displayStatus, 'Pending Verification');
      expect(PaymentEntry.fromJson(_paymentJson()).paidOn, isNull);
    });

    test('the date paid is never after today in Manila', () {
      final now = DateTime.utc(2026, 12, 5, 17); // Dec 6, 1 AM in Manila
      expect(paidOnToSend(DateTime(2026, 12, 9), now: now), '2026-12-06');
      expect(paidOnToSend(DateTime(2026, 12, 6), now: now), '2026-12-06');
      expect(paidOnToSend(DateTime(2026, 12, 2), now: now), '2026-12-02');
      expect(paymentMethodLabel('Bank Transfer'), 'Bank Transfer');
    });
  });

  group('addresses and the site barangay', () {
    setUp(useSampleLgu);
    tearDown(forgetSampleLgu);

    test('"Brgy." in lists, "Barangay" on papers, never twice', () {
      expect(barangayLabel('Aguila'), 'Brgy. Aguila');
      expect(barangayLabel('Brgy. Aguila', paper: true), 'Barangay Aguila');
      expect(barangayLabel(' '), '');
      expect(addressText(street: '10 Rizal St.', barangay: 'Aguila', city: 'San Jose', province: 'Batangas', postalCode: '4227'),
          '10 Rizal St., Brgy. Aguila, San Jose, Batangas 4227');
    });

    test('the site is built the server\'s way with this LGU\'s town, and read back from either API', () {
      expect(siteLocation('10 Rizal St.', 'Aguila'), '10 Rizal St., Barangay Aguila, San Jose, Batangas');
      expect(siteLocation('', 'Aguila'), 'Barangay Aguila, San Jose, Batangas');
      final fromFields = siteOf(location: 'x', siteBarangay: 'Santo Cristo', siteStreet: ' Purok 2 ');
      expect((fromFields.barangay, fromFields.street), ('Santo Cristo', 'Purok 2'));
      final fromText = siteOf(location: '10 Rizal St., Barangay Aguila, San Jose, Batangas');
      expect((fromText.barangay, fromText.street), ('Aguila', '10 Rizal St.'));
      expect(siteOf(location: 'Somewhere far').barangay, isNull);
      // A numbered barangay is not mistaken for the one its name starts with.
      expect(siteOf(location: 'Purok 3, Balagtasin I, San Jose').barangay, 'Balagtasin I');
    });

    test('the server\'s site barangay is kept even before the list has loaded', () {
      forgetSampleLgu();
      final early = siteOf(location: 'x', siteBarangay: 'Santo Cristo', siteStreet: 'Purok 2');
      expect((early.barangay, early.street), ('Santo Cristo', 'Purok 2'));
    });

    test('a barangay of this LGU typed any way is the list\'s spelling', () {
      expect(lguBarangayNamed('brgy. santo cristo'), 'Santo Cristo');
      expect(lguBarangayNamed('BARANGAY  Aguila'), 'Aguila');
      expect(lguBarangayNamed('poblacion barangay ii'), 'Poblacion Barangay II');
      expect(lguBarangayNamed('Atlantis'), isNull);
      expect(isLguCity(' san jose '), isTrue);
      expect(isLguCity('Municipality of San Jose'), isTrue);
      expect(isLguCity('Batangas City'), isFalse);
    });

    test('no LGU known yet: no barangay matches and no town is in town', () {
      forgetSampleLgu();
      expect(lguBarangayNamed('Aguila'), isNull);
      expect(isLguCity('San Jose'), isFalse);
    });
  });

  group('permits and documents', () {
    test('the date issued is the server\'s Manila day; its words on paper', () {
      final permit = PermitInfo.fromJson({
        'permitNumber': 'BP-2026-000001',
        'issuedDate': '2026-12-05T17:30:00Z',
        'issuedOn': '2026-12-06',
        'issuedOnText': 'December 6, 2026',
      });
      expect(permit.issuedDay, 'Dec 6, 2026');
      expect(permit.issuedDayOnPaper, 'December 6, 2026');
      final older = PermitInfo.fromJson({'permitNumber': 'BP-2026-000002', 'issuedDate': '2026-12-05T17:30:00Z'});
      expect(older.issuedDay, 'Dec 6, 2026', reason: 'an older server: the instant\'s Manila day');
    });

    test('a business save\'s warnings are shown, not blocking', () {
      final saved = BusinessSaved.fromJson({
        ..._businessJson,
        'warnings': [
          {'code': 'same-name', 'message': 'Another business is already registered under this name.', 'businessId': 'b-2'},
          {'code': 'odd'},
        ],
      });
      expect(saved.business.name, 'Sample Sari-Sari Store');
      expect(saved.warnings, ['Another business is already registered under this name.']);
      expect(BusinessSaved.fromJson({..._businessJson, 'street': null}).business.street, '');
    });

    test('a document\'s validity counts Manila days', () {
      final now = DateTime.utc(2026, 12, 5, 17); // Dec 6 in Manila
      expect(documentValidity(null, now: now), isNull);
      expect(documentValidity('2026-12-16', now: now), ('Valid until Dec 16, 2026 — 10 days left.', false));
      expect(documentValidity('2026-12-06', now: now)!.$1, 'Valid until Dec 6, 2026 — the last day.');
      expect(documentValidity('2026-12-05', now: now)!.$2, isTrue);
      expect(documentValidity('2027-06-01', now: now), ('Valid until Jun 1, 2027.', false));
    });
  });
}

Map<String, dynamic> _profileJson({String? name, String? suffix}) => {
      'id': 'c-1',
      'email': 'test.citizen@example.test',
      'firstName': 'Juana',
      'middleName': 'Torres',
      'lastName': 'Mercado',
      'suffix': ?suffix,
      'name': ?name,
    };

Map<String, dynamic> _paymentJson([Map<String, dynamic> more = const {}]) => {
      'id': 'p-1',
      'referenceNumber': 'PAY-2026-000001',
      'method': 'Bank Transfer',
      'amountCentavos': 123400,
      'status': 'Pending Verification',
      'submittedAt': '2026-12-01T02:00:00Z',
      ...more,
    };

const _businessJson = <String, dynamic>{
  'id': 'b-1',
  'name': 'Sample Sari-Sari Store',
  'category': 'Retail',
  'street': 'Purok 1',
  'barangay': 'Aguila',
  'city': 'San Jose',
  'province': 'Batangas',
  'registrationNumber': 'DTI-0000001',
  'dateRegistered': '2026-01-15',
  'status': 'Active',
};
