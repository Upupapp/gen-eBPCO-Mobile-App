/// The ONE key -> label -> colour map per status family (standards round,
/// 6 Dec 2026, ED-33/EV-08), read from the server's `GET /public/status-map`
/// so the Admin Portal, the Citizen portal and this app show a status in the
/// same words and the same colour. The app keeps no map of its own: the copy
/// below is the server's answer, bundled only for when the call fails (no
/// signal at start, or an older server without the endpoint).
///
/// Colours are five names (grey = not started / closed, blue = with the
/// office, amber = waiting on the citizen, green = done, red = refused or
/// lapsed); `app_status.dart` turns them into this app's palette. An unknown
/// key reads as itself, grey.
library;

import 'package:flutter/foundation.dart';

enum StatusColour { grey, blue, amber, green, red }

StatusColour _colourNamed(Object? name) => switch (name) {
      'blue' => StatusColour.blue,
      'amber' => StatusColour.amber,
      'green' => StatusColour.green,
      'red' => StatusColour.red,
      _ => StatusColour.grey,
    };

@immutable
class StatusEntry {
  final String label;
  final StatusColour colour;
  const StatusEntry(this.label, this.colour);

  @override
  bool operator ==(Object other) => other is StatusEntry && other.label == label && other.colour == colour;

  @override
  int get hashCode => Object.hash(label, colour);

  @override
  String toString() => 'StatusEntry($label, ${colour.name})';
}

/// The status families the app reads.
abstract final class StatusFamily {
  static const application = 'application';
  static const applicantStatus = 'applicantStatus';
  static const payment = 'payment';
  static const gcashCheckout = 'gcashCheckout';
  static const document = 'document';
  static const delivery = 'delivery';
  static const business = 'business';
  static const verification = 'verification';
  static const recordClaim = 'recordClaim';
}

class StatusMap extends ChangeNotifier {
  StatusMap._(this._families, this._choices, {required this.fromServer});

  /// The map in force: the bundled copy until the server answers.
  static final StatusMap instance = StatusMap.fallback();

  /// The bundled copy of the server's answer.
  factory StatusMap.fallback() => StatusMap.fromJson(_bundled, fromServer: false);

  factory StatusMap.fromJson(Map<String, dynamic> json, {required bool fromServer}) {
    final families = <String, Map<String, StatusEntry>>{};
    final rawFamilies = json['families'];
    if (rawFamilies is Map) {
      for (final MapEntry(key: family, value: entries) in rawFamilies.entries) {
        if (family is! String || entries is! Map) continue;
        families[family] = {
          for (final MapEntry(key: key, value: entry) in entries.entries)
            if (key is String && entry is Map && entry['label'] is String)
              key: StatusEntry(entry['label'] as String, _colourNamed(entry['colour'])),
        };
      }
    }
    final choices = <String, Map<String, String>>{};
    final rawChoices = json['choices'];
    if (rawChoices is Map) {
      for (final MapEntry(key: name, value: options) in rawChoices.entries) {
        if (name is! String || options is! Map) continue;
        choices[name] = {
          for (final MapEntry(key: key, value: label) in options.entries)
            if (key is String && label is String) key: label,
        };
      }
    }
    return StatusMap._(families, choices, fromServer: fromServer);
  }

  Map<String, Map<String, StatusEntry>> _families;
  Map<String, Map<String, String>> _choices;

  /// True once the server answered: the server has the standards round's
  /// API (suffix, site barangay, bank reference). An older server has no
  /// status map, and refuses those fields (its write shapes are strict).
  bool fromServer;

  /// The label and colour of [key] in [family]; an unknown key reads as
  /// itself, grey.
  StatusEntry entry(String family, String key) => _families[family]?[key] ?? StatusEntry(key, StatusColour.grey);

  /// Whether [family] knows [key].
  bool knows(String family, String key) => _families[family]?.containsKey(key) ?? false;

  /// A choice list (receiveBy, releaseMethod, sex, civilStatus): key -> label,
  /// in the server's order. Empty when the server sent none.
  Map<String, String> choices(String name) => _choices[name] ?? const {};

  /// The label of one choice, or the key itself.
  String choiceLabel(String name, String key) => _choices[name]?[key] ?? key;

  /// The civil statuses to offer: the server's list; while only the bundled
  /// copy is in force, without the two an older server refuses.
  Map<String, String> get civilStatusChoices => {
        for (final MapEntry(:key, :value) in choices('civilStatus').entries)
          if (fromServer || !civilStatusesNewInStandardsRound.contains(key)) key: value,
      };

  /// Takes the server's answer in place of the current one.
  void adopt(StatusMap other) {
    _families = other._families;
    _choices = other._choices;
    fromServer = other.fromServer;
    notifyListeners();
  }

  /// Back to the bundled copy (tests).
  @visibleForTesting
  void resetToFallback() => adopt(StatusMap.fallback());
}

/// Civil statuses an older server (before the standards round) refuses.
const civilStatusesNewInStandardsRound = {'Live-in', 'Annulled'};

/// The server's `GET /public/status-map` answer, copied 6 Dec 2026 from
/// eBPCOBackend `src/common/standards/status-map.ts` (commit 6e551e5). Used
/// only when the call fails; copy it again when the server's map changes.
const Map<String, dynamic> _bundled = {
  'colours': ['grey', 'blue', 'amber', 'green', 'red'],
  'families': {
    'application': {
      'Draft': {'label': 'Draft', 'colour': 'grey'},
      'Submitted': {'label': 'Submitted', 'colour': 'blue'},
      'Received': {'label': 'Received', 'colour': 'blue'},
      'Document Verification': {'label': 'Document Verification', 'colour': 'blue'},
      'Under Evaluation': {'label': 'Under Evaluation', 'colour': 'blue'},
      'Revision Required': {'label': 'Revision Required', 'colour': 'amber'},
      'Assessed': {'label': 'Assessed', 'colour': 'amber'},
      'Payment Submitted': {'label': 'Payment Submitted', 'colour': 'blue'},
      'Payment Under Verification': {'label': 'Payment Under Verification', 'colour': 'blue'},
      'Payment Verified': {'label': 'Payment Verified', 'colour': 'blue'},
      'For Approval': {'label': 'For Approval', 'colour': 'blue'},
      'Approved': {'label': 'Approved', 'colour': 'green'},
      'Permit Generated': {'label': 'Permit Generated', 'colour': 'green'},
      'Ready for Release': {'label': 'Ready for Release', 'colour': 'green'},
      'Out for Delivery': {'label': 'Out for Delivery', 'colour': 'blue'},
      'Released': {'label': 'Released', 'colour': 'green'},
      'Completed': {'label': 'Completed', 'colour': 'green'},
      'Rejected': {'label': 'Rejected', 'colour': 'red'},
      'Cancelled': {'label': 'Cancelled', 'colour': 'grey'},
      'Expired': {'label': 'Expired', 'colour': 'red'},
    },
    'applicantStatus': {
      'Draft': {'label': 'Draft', 'colour': 'grey'},
      'Submitted': {'label': 'Submitted', 'colour': 'blue'},
      'Under Review': {'label': 'Under Review', 'colour': 'blue'},
      'Payment Verification': {'label': 'Payment Verification', 'colour': 'blue'},
      'Approved': {'label': 'Approved', 'colour': 'green'},
      'Ready for Release': {'label': 'Ready for Release', 'colour': 'green'},
      'Rejected': {'label': 'Rejected', 'colour': 'red'},
      'Expired': {'label': 'Expired', 'colour': 'red'},
    },
    'payment': {
      'Not Yet Available': {'label': 'Not Yet Available', 'colour': 'grey'},
      'Pending Verification': {'label': 'Pending Verification', 'colour': 'blue'},
      'Paid': {'label': 'Paid', 'colour': 'green'},
      'Overdue': {'label': 'Overdue', 'colour': 'red'},
      'Rejected': {'label': 'Rejected', 'colour': 'red'},
      'Voided': {'label': 'Voided', 'colour': 'grey'},
      'Reversed': {'label': 'Reversed', 'colour': 'amber'},
      'Refunded': {'label': 'Refunded', 'colour': 'grey'},
    },
    'gcashCheckout': {
      'Pending': {'label': 'Pending', 'colour': 'blue'},
      'Paid': {'label': 'Paid', 'colour': 'green'},
      'Failed': {'label': 'Failed', 'colour': 'red'},
      'Cancelled': {'label': 'Cancelled', 'colour': 'grey'},
      'Expired': {'label': 'Expired', 'colour': 'grey'},
    },
    'document': {
      'Pending': {'label': 'Pending', 'colour': 'blue'},
      'Approved': {'label': 'Approved', 'colour': 'green'},
      'Rejected': {'label': 'Rejected', 'colour': 'red'},
      'Missing': {'label': 'Missing', 'colour': 'amber'},
    },
    'assessment': {
      'Draft': {'label': 'Draft', 'colour': 'grey'},
      'Submitted': {'label': 'Submitted', 'colour': 'blue'},
      'Approved': {'label': 'Approved', 'colour': 'green'},
      'Issued': {'label': 'Issued', 'colour': 'green'},
      'Withdrawn': {'label': 'Withdrawn', 'colour': 'grey'},
    },
    'release': {
      'Not Ready': {'label': 'Not Ready', 'colour': 'grey'},
      'Ready for Release': {'label': 'Ready for Release', 'colour': 'green'},
      'Released': {'label': 'Released', 'colour': 'green'},
    },
    'delivery': {
      'requested': {'label': 'Requested', 'colour': 'blue'},
      'out-for-delivery': {'label': 'Out for Delivery', 'colour': 'blue'},
      'delivered': {'label': 'Delivered', 'colour': 'green'},
      'received': {'label': 'Received', 'colour': 'green'},
      'closed': {'label': 'Closed', 'colour': 'grey'},
      'returned': {'label': 'Returned', 'colour': 'amber'},
    },
    'business': {
      'Active': {'label': 'Active', 'colour': 'green'},
      'Inactive': {'label': 'Inactive', 'colour': 'grey'},
    },
    'verification': {
      'unsubmitted': {'label': 'Not Submitted', 'colour': 'grey'},
      'pending': {'label': 'Pending', 'colour': 'blue'},
      'verified': {'label': 'Verified', 'colour': 'green'},
      'rejected': {'label': 'ID not accepted', 'colour': 'red'},
    },
    'accessRequest': {
      'pending': {'label': 'Pending', 'colour': 'blue'},
      'approved': {'label': 'Approved', 'colour': 'green'},
      'rejected': {'label': 'Rejected', 'colour': 'red'},
    },
    'recordClaim': {
      'pending': {'label': 'Pending', 'colour': 'blue'},
      'confirmed': {'label': 'Confirmed', 'colour': 'green'},
      'rejected': {'label': 'Rejected', 'colour': 'red'},
    },
    'staffAccount': {
      'Active': {'label': 'Active', 'colour': 'green'},
      'Pending': {'label': 'Pending', 'colour': 'blue'},
      'Disabled': {'label': 'Disabled', 'colour': 'grey'},
    },
    'citizenAccount': {
      'active': {'label': 'Active', 'colour': 'green'},
      'disabled': {'label': 'Disabled', 'colour': 'grey'},
    },
  },
  'choices': {
    'receiveBy': {'pickup': 'Pick up at the office', 'delivery': 'Delivery by courier'},
    'releaseMethod': {
      'Physical Claim': 'Picked up by the holder',
      'Authorized Representative': 'Picked up by a representative',
      'Courier Delivery': 'Delivered by courier',
    },
    'sex': {'Male': 'Male', 'Female': 'Female', 'Prefer not to say': 'Prefer not to say'},
    'civilStatus': {
      'Single': 'Single',
      'Married': 'Married',
      'Live-in': 'Live-in',
      'Widowed': 'Widowed',
      'Separated': 'Separated',
      'Annulled': 'Annulled',
      'Divorced': 'Divorced',
    },
  },
};
