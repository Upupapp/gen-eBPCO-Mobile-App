import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ebpco_mobile/core/config/app_config.dart';
import 'package:ebpco_mobile/domain/legal_copy.dart';
import 'package:ebpco_mobile/domain/lgu_contact.dart';
import 'package:ebpco_mobile/domain/lgu_place.dart';
import 'package:ebpco_mobile/domain/permit_fields.dart';
import 'package:ebpco_mobile/services/lgu_service.dart';
import 'package:ebpco_mobile/widgets/lgu_emblem.dart';
import 'package:ebpco_mobile/widgets/paper_document.dart';

import 'support/sample_lgu.dart';

/// Everything that used to be one LGU's fact compiled into the app now comes
/// from the chosen LGU's settings (`GET /lgu`): its name, province, offices,
/// contact details, seal, photo and forms. Before they arrive the app names
/// no LGU at all, and shows the neutral eBPCO mark or a plain panel.
void main() {
  tearDown(forgetSampleLgu);

  group('reading GET /lgu and GET /lgu/barangays', () {
    test('the province is the national list\'s {code, name}; files are absolute URLs', () {
      useSampleLgu(sampleLguBody(
        seal: {'url': '/lgu/seal?v=abc'},
        photo: {'url': '/lgu/photo?v=def'},
      ));
      final lgu = LguService.instance;
      expect(lgu.provinceName, 'Batangas');
      expect(lgu.cityName, 'San Jose');
      expect(lgu.postalCode, '4227');
      expect(lgu.sealUrl, '${AppConfig.apiBaseUrl}/lgu/seal?v=abc');
      expect(lgu.photoUrl, '${AppConfig.apiBaseUrl}/lgu/photo?v=def');
      expect(lgu.office('treasury')!.shortName, 'MTO');
    });

    test('the barangays arrive as {code, name}; bare names are read too', () {
      expect(
        LguService.barangayNamesOf([
          {'code': '041022001', 'name': 'Aguila'},
          {'code': '041022031', 'name': 'Taysan'},
          'Tugtug',
          {'code': 'x'},
          42,
        ]),
        ['Aguila', 'Taysan', 'Tugtug'],
      );
    });

    test('an address is in the LGU\'s town however the town is written (as the server compares)', () {
      expect(isLguCity('San Jose'), isFalse, reason: 'no LGU yet');
      useSampleLgu();
      for (final city in ['San Jose', ' san jose', 'Municipality of San Jose', 'City of San Jose', 'San Jose City']) {
        expect(isLguCity(city), isTrue, reason: city);
      }
      expect(isLguCity('San Juan'), isFalse);
      expect(isLguCity(''), isFalse);
    });
  });

  group('the LGU named in running text and on papers', () {
    test('its official name and province, or the generic words before it is known', () {
      expect(theLgu, 'the Municipality');
      expect(theLguUnit, 'the Local Government Unit');
      expect(lguEyebrow(), '');
      useSampleLgu();
      expect(theLgu, 'the Municipality of San Jose, Batangas');
      expect(theLguName, 'the Municipality of San Jose');
      expect(theLguUnit, 'the Local Government Unit of San Jose, Batangas');
      expect(lguEyebrow(), 'MUNICIPALITY OF SAN JOSE · BATANGAS');
      expect(lguEyebrow(withKind: false), 'SAN JOSE · BATANGAS');
    });

    test('the privacy policy names the LGU\'s own controller and only the contacts it published', () {
      useSampleLgu();
      final text = privacyPolicySections.expand((s) => s.paragraphs).join('\n');
      expect(text, contains('The personal information controller is the Local Government Unit of San Jose, Batangas.'));
      expect(text, contains('You can reach the Office of the Building Official through the offices of the Municipality of San Jose.'));
      expect(termsSections.first.paragraphs.first, startsWith("eBPCO is the Municipality of San Jose's online service"));

      useSampleLgu(sampleLguBody(
        contact: {'address': 'Municipal Hall, San Jose, Batangas'},
        offices: {'obo': sampleOffice('Office of the Building Official', 'OBO', email: 'obo@example.gov.ph')},
      ));
      expect(
        reachTheBuildingOfficial(),
        'You can reach the Office of the Building Official at obo@example.gov.ph, or in person at Municipal Hall, '
        'San Jose, Batangas.',
      );
    });

    test('a permit\'s footer names the LGU that issues it', () {
      useSampleLgu();
      expect(PaymentDocumentText.orderFooter,
          "A copy of the Order of Payment issued through eBPCO by the Municipality of San Jose, Batangas. Present it at "
          "the Municipal Treasurer's Office when you pay.");
      expect(onsitePaymentWhere, "Pay at the Municipal Treasurer's Office (Cashier). Bring your Order of Payment.");
    });

    testWidgets('the paper header: the LGU\'s province and name under the neutral mark (no seal set)', (tester) async {
      useSampleLgu();
      await tester.pumpWidget(const MaterialApp(home: Scaffold(body: PaperHeader(office: 'Office of the Building Official'))));
      expect(find.text('Province of Batangas'), findsOneWidget);
      expect(find.text('Municipality of San Jose'), findsOneWidget);
      final image = tester.widget<Image>(find.descendant(of: find.byType(LguSeal), matching: find.byType(Image)));
      expect((image.image as AssetImage).assetName, neutralMarkAsset);
    });

    testWidgets('no LGU yet: the header names none, and the photo is a plain panel', (tester) async {
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
          body: Column(children: [
            PaperHeader(office: 'Office of the Building Official'),
            SizedBox(height: 100, width: 100, child: LguPhotoPanel()),
          ]),
        ),
      ));
      expect(find.textContaining('Province of'), findsNothing);
      expect(find.textContaining('Municipality of'), findsNothing);
      expect(find.byKey(const ValueKey('lgu-photo-panel')), findsOneWidget);
    });
  });
}
