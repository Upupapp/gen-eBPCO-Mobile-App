/// The blank forms a citizen is asked to upload filled in, keyed by the
/// requirement that asks for them.
///
/// Only the Building Permit asks for one (2026-10-01, the server's own
/// requirement lists): the Unified Building Permit Form, which the applicant,
/// the lot owner and the engineer or architect sign and a notary notarises,
/// and the ancillary permit forms, signed and sealed by licensed professionals.
/// Neither can be signed online, so the citizen needs the blank one to print.
/// Every other permit is filed entirely online, so it gets no form: the link
/// sits on the document card that asks for the form, and nowhere else.
///
/// The files are the chosen LGU's own, uploaded in its settings (`GET /lgu` →
/// `forms`, keyed by permit type, served from `GET /lgu/forms/:key`). Nothing
/// is bundled: a form printed under one LGU's letterhead is no other LGU's
/// form, and one store build serves every municipality. A requirement whose
/// form the LGU has not uploaded shows no link; the office hands it out.
library;

import '../services/lgu_service.dart';

/// One of the LGU's blank forms.
class PermitForm {
  /// The LGU settings' form key ("Electrical Permit").
  final String formKey;

  /// Where the LGU's file is served (absolute, with its version).
  final String url;

  /// The form's heading and its National Building Code form number: what an
  /// applicant looks for at a counter.
  final String title;

  /// The name it is saved and shared under: the form's, not the server's.
  final String downloadName;

  const PermitForm({
    required this.formKey,
    required this.url,
    required this.title,
    required this.downloadName,
  });
}

/// The server's requirement codes (Building Permit, New), the LGU settings'
/// form keys that hold the form each one asks for (the first one uploaded
/// wins), and how it is named.
const Map<String, ({List<String> keys, String title, String downloadName})> _formsByRequirement = {
  'bpnc-unified-form': (
    keys: ['Building Permit'],
    title: 'Unified Application Form for Building Permit',
    downloadName: 'Unified Application Form for Building Permit.pdf',
  ),
  'bpnc-ancillary-architectural': (
    keys: ['Architectural Permit'],
    title: 'Architectural Permit Form (NBC Form No. A-01)',
    downloadName: 'Architectural Permit Form (NBC A-01).pdf',
  ),
  'bpnc-ancillary-civil-structural': (
    keys: ['Civil / Structural Permit'],
    title: 'Civil/Structural Permit Form (NBC Form No. A-02)',
    downloadName: 'Civil-Structural Permit Form (NBC A-02).pdf',
  ),
  'bpnc-ancillary-electrical': (
    keys: ['Electrical Permit'],
    title: 'Electrical Permit Form (NBC Form No. A-03)',
    downloadName: 'Electrical Permit Form (NBC A-03).pdf',
  ),
  'bpnc-ancillary-mechanical': (
    keys: ['Mechanical Permit'],
    title: 'Mechanical Permit Form (NBC Form No. A-04)',
    downloadName: 'Mechanical Permit Form (NBC A-04).pdf',
  ),
  'bpnc-ancillary-sanitary-plumbing': (
    keys: ['Sanitary Permit', 'Plumbing Permit'],
    title: 'Sanitary/Plumbing Permit Form (NBC Form No. A-05)',
    downloadName: 'Sanitary-Plumbing Permit Form (NBC A-05).pdf',
  ),
  'bpnc-ancillary-electronics': (
    keys: ['Electronics Permit'],
    title: 'Electronics Permit Form (NBC Form No. A-07)',
    downloadName: 'Electronics Permit Form (NBC A-07).pdf',
  ),
  'bpnc-ancillary-excavation': (
    keys: ['Excavation Permit'],
    title: 'Excavation and Ground Preparation Permit Form (NBC Form No. B-02)',
    downloadName: 'Excavation and Ground Preparation Permit Form (NBC B-02).pdf',
  ),
  'bpnc-ancillary-fencing': (
    keys: ['Fencing Permit'],
    title: 'Fencing Permit Form (NBC Form No. B-03)',
    downloadName: 'Fencing Permit Form (NBC B-03).pdf',
  ),
};

/// The requirement codes that ask for a blank form.
Iterable<String> get blankFormRequirementCodes => _formsByRequirement.keys;

/// The LGU's blank form the requirement [code] asks the citizen to fill in
/// and upload, or null when it asks for no form (the usual answer) or the LGU
/// has not uploaded that form.
PermitForm? blankFormFor(String code) {
  final entry = _formsByRequirement[code];
  if (entry == null) return null;
  for (final key in entry.keys) {
    final url = LguService.instance.formUrl(key);
    if (url != null) return PermitForm(formKey: key, url: url, title: entry.title, downloadName: entry.downloadName);
  }
  return null;
}
