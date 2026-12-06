/// How long an uploaded document stays valid, in the portal's words
/// (`documentValidity`), in whole Manila days, the date written the app's one
/// way (standards round, 6 Dec 2026, EV-06: it read "expired on 2026-11-20").
library;

import 'dates.dart';
import 'display.dart';

/// Within this many days of its last day, a document says how many are left.
const documentExpiryWarningDays = 60;

/// The validity sentence for a document whose last valid day is [expiresOn],
/// and whether it has expired; null when it gives none.
(String, bool)? documentValidity(String? expiresOn, {DateTime? now}) {
  final days = daysFromManilaToday(expiresOn, now);
  if (days == null) return null;
  final on = formatDate(expiresOn);
  if (days < 0) {
    return ('This document expired on $on (${plural(-days, 'day')} ago). The Municipality is likely to ask for a current one.', true);
  }
  if (days <= documentExpiryWarningDays) {
    return ('Valid until $on — ${days == 0 ? 'the last day' : '${plural(days, 'day')} left'}.', false);
  }
  return ('Valid until $on.', false);
}
