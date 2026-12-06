/// Who an application is for (ebpco-api migration 067, owner request
/// 2026-10-21): a business is not needed to apply. Each application asks
/// again, so one account files both (sign-up no longer asks, 4 Nov 2026):
///
///   - 'residential': a private individual, for their own home or private
///     property. No business. Owner ruling 2026-10-28: a citizen applies only
///     for themselves, so nothing is asked about the property's owner; the
///     server refuses an application for someone else's property.
///   - 'business': for a registered business or commercial establishment.
///
/// Kept in the application's `form` (`form.applyingAs`), the same key the
/// citizen portal writes. `form.propertyOwner` survives only on applications
/// filed before the ruling, and is only ever read back for display.
library;

const applyingAsResidential = 'residential';
const applyingAsBusiness = 'business';

/// The label for the stored 'residential' (design review I6, 4 Nov 2026): who
/// applies, not what the building is for. "Residential" sat next to "Use or
/// character of occupancy: Group E — Business and Mercantile" on one permit,
/// which then stated two uses. The stored value stays 'residential'; the
/// portal's `PRIVATE_INDIVIDUAL`.
const privateIndividualLabel = 'Private individual';

/// What the wizard's "Applying as" starts on (owner, 4 Nov 2026: sign-up no
/// longer asks): a private individual for a citizen with no active business, once their
/// list has loaded; otherwise nothing, and the citizen picks. A list that did
/// not load says nothing either way. From a business's own page the wizard has
/// already chosen Business.
String? startingApplyingAs({required bool listLoaded, required int activeBusinesses}) =>
    listLoaded && activeBusinesses == 0 ? applyingAsResidential : null;

/// The server's reading (`applyingAsOf`): what the form says, else a business
/// on the application means 'business'. An application filed before this
/// existed always named a business.
String applyingAsOf(Map<String, dynamic> form, String? businessId) {
  final value = form['applyingAs'];
  if (value == applyingAsResidential || value == applyingAsBusiness) return value as String;
  return businessId == null ? applyingAsResidential : applyingAsBusiness;
}

/// What a draft said when it was saved, for the wizard to reopen on: the
/// form's own answer, else a business already chosen means 'business'. A
/// draft that says neither asks again.
String? savedApplyingAs(Map<String, dynamic> form, String? businessId) {
  final value = form['applyingAs'];
  if (value == applyingAsResidential || value == applyingAsBusiness) return value as String;
  return businessId == null ? null : applyingAsBusiness;
}

/// The owner a residential application filed before the 2026-10-28 ruling
/// named, when the applicant was not the owner; null otherwise. History only:
/// the application detail shows it, nothing asks for it any more.
String? propertyOwnerNameOf(Map<String, dynamic> form) {
  final raw = form['propertyOwner'];
  if (raw is! Map || raw['isApplicant'] != false) return null;
  final name = raw['name'] is String ? (raw['name'] as String).trim() : '';
  return name.isEmpty ? null : name;
}

/// What is still unanswered in "Applying as", worded for the citizen, or null.
/// A private individual needs nothing more: the citizen applies for their own property.
String? applyingAsProblem({required String? applyingAs, required String? businessId}) {
  if (applyingAs == null) {
    return 'Please choose whether you are applying as a private individual or as a business.';
  }
  if (applyingAs == applyingAsBusiness) {
    return businessId == null ? 'Please select a business.' : null;
  }
  return null;
}

/// The whole `form` to save: PATCH replaces it, so every key goes every time.
/// [previous] is the form as last loaded, so keys this app does not edit
/// (the portal may write more) are kept. Empty text is saved as null, as before.
/// Never `propertyOwner`: a draft saved before the 2026-10-28 ruling may still
/// carry one, and the server refuses a filing for someone else's property.
///
/// [occupancy] is the use or character of occupancy as `occupancyForm` gives
/// it (ebpco-api 071), for a permit type that asks it; it replaces whatever the
/// form held, so a choice half-made (Others, the use not typed yet) saves
/// nothing rather than the earlier answer. Null for a type that does not ask,
/// and then the form carries none at all: an answer saved earlier (the draft
/// was another type, or the portal wrote one) is dropped, as the portal's own
/// form never sends it for such a type.
Map<String, dynamic> applicationForm({
  Map<String, dynamic> previous = const {},
  required String? applyingAs,
  required String scopeOfWork,
  required String professionalName,
  required String prcNumber,
  Map<String, dynamic>? occupancy,
}) {
  String? text(String value) => value.trim().isEmpty ? null : value.trim();
  const occupancyKeys = {'occupancyGroup', 'occupancyOther'};
  return {
    for (final MapEntry(:key, :value) in previous.entries)
      if (key != 'propertyOwner' && !occupancyKeys.contains(key)) key: value,
    'applyingAs': applyingAs,
    'scopeOfWork': text(scopeOfWork),
    // One box, cleaned like every name (ED-06): trimmed, inner spaces collapsed, case as typed.
    'professionalName': text(professionalName.replaceAll(RegExp(r'\s+'), ' ')),
    'prcNumber': text(prcNumber),
    ...?occupancy,
  };
}

/// What "Applying as" reads on a review or summary.
String applyingAsLabel(String? applyingAs) => switch (applyingAs) {
      applyingAsResidential => privateIndividualLabel,
      applyingAsBusiness => 'Business',
      _ => 'Not chosen',
    };
