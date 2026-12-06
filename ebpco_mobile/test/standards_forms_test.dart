import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';

import 'package:ebpco_mobile/core/api/api_client.dart';
import 'package:ebpco_mobile/core/api/token_store.dart';
import 'package:ebpco_mobile/domain/status_map.dart';
import 'package:ebpco_mobile/screens/auth/register_screen.dart';
import 'package:ebpco_mobile/screens/permits/application_wizard_screen.dart';
import 'package:ebpco_mobile/services/applications_service.dart';
import 'package:ebpco_mobile/services/businesses_service.dart';
import 'package:ebpco_mobile/services/earlier_records_service.dart';
import 'package:ebpco_mobile/services/session_service.dart';
import 'package:ebpco_mobile/services/status_map_loader.dart';

import 'support/sample_lgu.dart';

/// The standards round's new form fields (6 Dec 2026): the sign-up suffix
/// select, offered only by a server that takes it, and an application's site
/// as a barangay select plus a street box. The server is a fake HTTP client.

/// A server of the standards round: it answers the status map.
const _serverMap = <String, dynamic>{
  'families': {
    'applicantStatus': {
      'Draft': {'label': 'Draft', 'colour': 'grey'},
    },
  },
  'choices': {
    'sex': {'Male': 'Male', 'Female': 'Female', 'Prefer not to say': 'Prefer not to say'},
    'civilStatus': {'Single': 'Single', 'Live-in': 'Live-in', 'Annulled': 'Annulled'},
  },
};

const _draft = <String, dynamic>{
  'id': 'app-1',
  'referenceNumber': 'E-BPCO-2026-000001',
  'permitType': 'Electrical Permit',
  'applicationAction': 'New',
  'location': '10 Rizal St., Barangay Aguila, San Jose, Batangas',
  'lifecycleStatus': 'Draft',
  'applicantStatus': 'Draft',
  'form': {'applyingAs': 'residential'},
};

void _tallScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 3200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

/// Every call answers 404 except the ones [answers] knows (by path).
void _serve(Map<String, Object> answers) {
  ApiClient.instance.httpClient = MockClient((request) async {
    final answer = answers[request.url.path];
    return answer == null
        ? http.Response(jsonEncode({'status': 404, 'detail': 'Not found'}), 404)
        : http.Response(jsonEncode(answer), 200);
  });
}

/// The list the wizard refreshes as it closes outlives the test's tree
/// (`.value`), as the app's own does.
final _applications = ApplicationsService();

Widget _host(Widget screen) => MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => SessionService()),
        ChangeNotifierProvider.value(value: _applications),
        ChangeNotifierProvider(create: (_) => BusinessesService()),
        ChangeNotifierProvider(create: (_) => EarlierRecordsService()),
      ],
      child: MaterialApp(home: screen),
    );

void main() {
  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    await TokenStore.instance.clear();
    StatusMapLoader.instance.forgetFailure();
    _serve(const {});
  });

  // The fake client stays: the wizard's closing refresh may still call out.
  tearDown(StatusMap.instance.resetToFallback);

  group('sign-up names', () {
    testWidgets('an older server (no status map): no suffix select, no new civil statuses', (tester) async {
      _tallScreen(tester);
      await tester.pumpWidget(_host(const RegisterScreen()));
      await tester.pumpAndSettle();

      expect(find.text('First name *'), findsOneWidget);
      expect(find.text('Suffix'), findsNothing);
      expect(StatusMap.instance.fromServer, isFalse);
    });

    testWidgets('the standards-round server: the suffix select, "None" first, and its own choices', (tester) async {
      _tallScreen(tester);
      _serve(const {'/public/status-map': _serverMap});
      await tester.pumpWidget(_host(const RegisterScreen()));
      await tester.pumpAndSettle();

      expect(StatusMap.instance.fromServer, isTrue);
      expect(find.text('Suffix'), findsOneWidget);
      expect(find.text('None'), findsOneWidget);

      await tester.tap(find.text('None'));
      await tester.pumpAndSettle();
      for (final suffix in ['Jr.', 'Sr.', 'II', 'III', 'IV', 'V']) {
        expect(find.text(suffix), findsWidgets, reason: suffix);
      }
    });
  });

  group('the application site', () {
    // This LGU's barangays and town: the sample LGU preset (San Jose, Batangas).
    setUp(useSampleLgu);
    tearDown(forgetSampleLgu);

    testWidgets('a draft reopens with its barangay chosen and the street in the street box', (tester) async {
      _tallScreen(tester);
      _serve(const {
        '/applications/app-1': _draft,
        '/applications/app-1/requirements': {'requirements': <Object>[]},
      });
      await tester.pumpWidget(_host(const ApplicationWizardScreen(draftId: 'app-1')));
      await tester.pumpAndSettle();

      final barangay = find.byKey(const ValueKey('site-barangay'));
      expect(barangay, findsOneWidget);
      expect(find.descendant(of: barangay, matching: find.text('Aguila')), findsOneWidget);
      final street = tester.widget<TextField>(find.byKey(const ValueKey('site-street')));
      expect(street.controller!.text, '10 Rizal St.');
      expect(find.text('San Jose, Batangas'), findsOneWidget, reason: 'the town is not typed: it is this LGU\'s');
    });

    testWidgets('the select offers this LGU\'s barangays', (tester) async {
      _tallScreen(tester);
      _serve(const {
        '/applications/app-1': _draft,
        '/applications/app-1/requirements': {'requirements': <Object>[]},
      });
      await tester.pumpWidget(_host(const ApplicationWizardScreen(draftId: 'app-1')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('site-barangay')));
      await tester.pumpAndSettle();
      // The menu is a lazy list 360 px tall: names near its top are built.
      for (final name in ['Balagtasin I', 'Lalayat']) {
        expect(find.text(name), findsWidgets, reason: name);
      }
    });

    testWidgets('before this LGU is known, the server\'s site barangay stays chosen and no town is shown', (tester) async {
      forgetSampleLgu();
      _tallScreen(tester);
      _serve(const {
        '/applications/app-1': {..._draft, 'siteBarangay': 'Santo Cristo', 'siteStreet': 'Purok 2'},
        '/applications/app-1/requirements': {'requirements': <Object>[]},
      });
      await tester.pumpWidget(_host(const ApplicationWizardScreen(draftId: 'app-1')));
      await tester.pumpAndSettle();

      final barangay = find.byKey(const ValueKey('site-barangay'));
      expect(find.descendant(of: barangay, matching: find.text('Santo Cristo')), findsOneWidget);
      final street = tester.widget<TextField>(find.byKey(const ValueKey('site-street')));
      expect(street.controller!.text, 'Purok 2');
      expect(find.text('San Jose, Batangas'), findsNothing);
    });
  });
}
