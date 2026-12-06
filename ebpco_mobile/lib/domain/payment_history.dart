/// The Payments screen's history (2026-10-01): every payment the citizen
/// sent, in their words. The portal's `payments-list.page.ts` decides the
/// same way, so the two read alike.
library;

import 'dates.dart';
import 'lgu_contact.dart';
import 'models.dart';
import 'status_map.dart';

enum PaymentTone { verified, pending, danger, neutral }

/// The tone of a status map colour (standards round, 6 Dec 2026).
PaymentTone paymentToneOf(StatusColour colour) => switch (colour) {
      StatusColour.green => PaymentTone.verified,
      StatusColour.red => PaymentTone.danger,
      StatusColour.grey => PaymentTone.neutral,
      StatusColour.blue || StatusColour.amber => PaymentTone.pending,
    };

/// One payment sent, as the history shows it: a label, its colour, and the
/// line under it (the receipt, or why it did not count).
class PaymentAttemptView {
  /// 'Paid', 'Pending Verification', 'Rejected', 'Voided', 'Reversed',
  /// 'Refunded' or 'Overdue' — the status map's label.
  final String label;
  final PaymentTone tone;
  final String detail;
  const PaymentAttemptView(this.label, this.tone, this.detail);
}

/// The row reads the server's `displayStatus` ("Rejected" for a refused
/// proof, which is stored as 'Not Yet Available'), in the status map's words
/// and colour; an older server's row is read the same way from its
/// `rejectionReason` (see [PaymentEntry.displayStatus]).
PaymentAttemptView paymentAttemptView(PaymentEntry p) {
  final map = StatusMap.instance;
  PaymentAttemptView view(String key, String detail) {
    final entry = map.entry(StatusFamily.payment, key);
    return PaymentAttemptView(entry.label, paymentToneOf(entry.colour), detail);
  }

  switch (p.displayStatus) {
    case 'Rejected':
      return view('Rejected', p.rejectionReason ?? '');
    case 'Paid':
      final parts = [
        if (p.officialReceiptNumber != null) 'OR no. ${p.officialReceiptNumber}',
        if (p.verifiedAt != null) 'confirmed ${formatDate(p.verifiedAt)}',
      ];
      return view('Paid', parts.isEmpty ? 'Confirmed by the ${municipalTreasurer.short}.' : parts.join(' · '));
    case 'Voided' || 'Reversed' || 'Refunded':
      return view(p.displayStatus, p.exceptionReason ?? '');
    case 'Overdue':
      return view('Overdue', 'The Order of Payment is past its due date.');
    default:
      return view(
        'Pending Verification',
        'The ${municipalTreasurer.name} is checking this payment. Nothing more is needed from you.',
      );
  }
}

/// How a payment was made, as the history line says it: the server's method
/// name ('Bank Transfer', 'GCash' since ebpco-api 071), except onsite.
String paymentMethodText(String method) => method == 'Onsite' ? 'Paid at the ${municipalTreasurer.short}' : method;

/// Where an Order of Payment stands. Each order is in exactly one, so the
/// filter counts add up to All.
enum OrderState { awaiting, rejected, verifying, paid }

/// [paymentStatus] is the application's own; [last] its most recent payment.
OrderState orderStateOf(String paymentStatus, PaymentAttemptView? last) {
  final canPay = paymentStatus == 'Not Yet Available' || paymentStatus == 'Overdue';
  if (canPay) return last?.label == 'Rejected' ? OrderState.rejected : OrderState.awaiting;
  return paymentStatus == 'Paid' ? OrderState.paid : OrderState.verifying;
}
