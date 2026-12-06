import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:ebpco_mobile/core/config/app_config.dart';
import 'package:ebpco_mobile/domain/permit_forms.dart';

import 'support/sample_lgu.dart';

/// A blank form is offered only where a requirement asks the citizen to fill
/// one in and upload it (2026-10-01): the Building Permit's Unified Building
/// Permit Form and its ancillary forms. Every other permit is filed online.
/// The forms are the LGU's own uploads (`GET /lgu` → `forms`); none is bundled.
void main() {
  const formKeys = [
    'Building Permit', 'Architectural Permit', 'Civil / Structural Permit', 'Electrical Permit', 'Mechanical Permit',
    'Sanitary Permit', 'Electronics Permit', 'Excavation Permit', 'Fencing Permit',
  ];
  Map<String, dynamic> uploaded(Iterable<String> keys) => {
        for (final key in keys) key: {'url': '/lgu/forms/${Uri.encodeComponent(key)}?v=1'},
      };

  tearDown(forgetSampleLgu);

  test('the Unified Building Permit Form and each ancillary form are the LGU\'s own uploads', () {
    useSampleLgu(sampleLguBody(forms: uploaded(formKeys)));
    for (final code in blankFormRequirementCodes) {
      final form = blankFormFor(code);
      expect(form, isNotNull, reason: code);
      expect(form!.url, startsWith('${AppConfig.apiBaseUrl}/lgu/forms/'), reason: code);
    }
    expect(blankFormFor('bpnc-ancillary-electrical')!.url, '${AppConfig.apiBaseUrl}/lgu/forms/Electrical%20Permit?v=1');
  });

  test('a form the LGU has not uploaded gets no link; nor does any form before the LGU is known', () {
    expect(blankFormFor('bpnc-unified-form'), isNull, reason: 'no LGU yet');
    useSampleLgu();
    expect(blankFormFor('bpnc-unified-form'), isNull, reason: 'the sample preset uploads no forms');
    useSampleLgu(sampleLguBody(forms: uploaded(['Electrical Permit'])));
    expect(blankFormFor('bpnc-ancillary-electrical'), isNotNull);
    expect(blankFormFor('bpnc-ancillary-mechanical'), isNull);
  });

  test('the sanitary/plumbing form is the Sanitary Permit\'s, else the Plumbing Permit\'s', () {
    useSampleLgu(sampleLguBody(forms: uploaded(['Plumbing Permit'])));
    expect(blankFormFor('bpnc-ancillary-sanitary-plumbing')!.formKey, 'Plumbing Permit');
    useSampleLgu(sampleLguBody(forms: uploaded(['Plumbing Permit', 'Sanitary Permit'])));
    expect(blankFormFor('bpnc-ancillary-sanitary-plumbing')!.formKey, 'Sanitary Permit');
  });

  test('a requirement that is not a form gets no form', () {
    useSampleLgu(sampleLguBody(forms: uploaded(formKeys)));
    for (final code in ['bpnc-valid-id', 'bpnc-survey-plan', 'fsec', '']) {
      expect(blankFormFor(code), isNull, reason: code);
    }
  });

  test('each form is saved and shared under its own name', () {
    useSampleLgu(sampleLguBody(forms: uploaded(formKeys)));
    for (final code in blankFormRequirementCodes) {
      final form = blankFormFor(code)!;
      expect(form.downloadName, endsWith('.pdf'), reason: form.title);
      expect(form.downloadName, isNot(contains('/')), reason: form.title);
    }
    expect(blankFormFor('bpnc-unified-form')!.downloadName, 'Unified Application Form for Building Permit.pdf');
  });

  test('no LGU\'s blank forms are bundled in the app', () {
    expect(Directory('assets/permits').existsSync(), isFalse);
  });
}
