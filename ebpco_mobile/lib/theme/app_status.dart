import 'package:flutter/material.dart';
import '../domain/status_map.dart';
import 'app_colors.dart';

/// eBPCO's own status vocabulary — ported field-for-field from the web
/// portals' shared `core/domain/status.model.ts`, whose own comment reads
/// "identical to ebpco-mobile's ApplicationStatus". This is that file.
/// Never invent a status label here: the backend's `lifecycle_status`
/// column is the authority (`lifecycle_transitions` table, seeded by
/// `eBPCOBackend`'s `domain/lifecycle.ts`), and this app only ever displays
/// the coarser citizen-facing projection the server itself computes and
/// returns as `applicantStatus` — never one derived locally from the raw
/// value, so a backend-side change to the projection is never silently
/// re-derived wrong here.
enum LifecycleStatus {
  draft,
  submitted,
  received,
  documentVerification,
  underEvaluation,
  revisionRequired,
  assessed,
  paymentSubmitted,
  paymentUnderVerification,
  paymentVerified,
  forApproval,
  approved,
  permitGenerated,
  readyForRelease,
  // ebpco-api 070: handed to a courier. Off the numbered happy path — a
  // delivery goes Permit Generated / Ready for Release → Out for Delivery →
  // Completed (the citizen confirms), or back to Ready for Release when the
  // courier returns it.
  outForDelivery,
  released,
  completed,
  rejected,
  cancelled,
  expired,
}

/// The five steps an application detail page draws, in order. Coarser than
/// the 20 lifecycle statuses on purpose: a citizen asks "how far along am
/// I", not which desk has the file. See [LifecycleStatusX.journeyStep].
const List<String> journeySteps = ['Apply', 'Review', 'Payment', 'Approval', 'Release'];

extension LifecycleStatusX on LifecycleStatus {
  String get label => switch (this) {
        LifecycleStatus.draft => 'Draft',
        LifecycleStatus.submitted => 'Submitted',
        LifecycleStatus.received => 'Received',
        LifecycleStatus.documentVerification => 'Document Verification',
        LifecycleStatus.underEvaluation => 'Under Evaluation',
        LifecycleStatus.revisionRequired => 'Revision Required',
        LifecycleStatus.assessed => 'Assessed',
        LifecycleStatus.paymentSubmitted => 'Payment Submitted',
        LifecycleStatus.paymentUnderVerification => 'Payment Under Verification',
        LifecycleStatus.paymentVerified => 'Payment Verified',
        LifecycleStatus.forApproval => 'For Approval',
        LifecycleStatus.approved => 'Approved',
        LifecycleStatus.permitGenerated => 'Permit Generated',
        LifecycleStatus.readyForRelease => 'Ready for Release',
        LifecycleStatus.outForDelivery => 'Out for Delivery',
        LifecycleStatus.released => 'Released',
        LifecycleStatus.completed => 'Completed',
        LifecycleStatus.rejected => 'Rejected',
        LifecycleStatus.cancelled => 'Cancelled',
        LifecycleStatus.expired => 'Expired',
      };

  /// Plain-language "what happens next", keyed by the raw lifecycle status —
  /// copied verbatim from `status.model.ts`'s `NEXT_STEP_TEXT` so the wording
  /// a citizen reads is the same regardless of which app they're using.
  String get nextStep => switch (this) {
        LifecycleStatus.draft => 'Finish your application and submit it when ready.',
        LifecycleStatus.submitted => 'Your application has been received and is queued for review.',
        LifecycleStatus.received => 'Your application has been received and is queued for review.',
        LifecycleStatus.documentVerification => 'Your submitted documents are being checked for completeness.',
        LifecycleStatus.underEvaluation => 'Your application is under technical evaluation by the reviewing office.',
        LifecycleStatus.revisionRequired => 'The office returned your application. Read what they need below, fix it, then tap Send Back to the Office.',
        LifecycleStatus.assessed => 'An Order of Payment has been issued. Please view your assessment and proceed to payment.',
        LifecycleStatus.paymentSubmitted => 'Your payment has been submitted and is awaiting verification.',
        LifecycleStatus.paymentUnderVerification => 'Your payment is being verified by the collecting office.',
        LifecycleStatus.paymentVerified => 'Your payment has been verified. Your application is proceeding to final approval.',
        LifecycleStatus.forApproval => 'Your application is awaiting final approval.',
        LifecycleStatus.approved => 'Your application has been approved. Your permit is being generated.',
        LifecycleStatus.permitGenerated => 'Your permit has been generated and is being prepared for release.',
        LifecycleStatus.readyForRelease => 'Your permit is ready for release. Visit the issuing office or check for pickup instructions.',
        LifecycleStatus.outForDelivery => 'Your permit is on its way by courier. Confirm here when you receive it.',
        LifecycleStatus.released => 'Your permit has been released.',
        LifecycleStatus.completed => 'This application is complete.',
        LifecycleStatus.rejected => 'Your application was rejected. See remarks for details.',
        LifecycleStatus.cancelled => 'This application was cancelled.',
        LifecycleStatus.expired => 'This application has expired.',
      };

  /// Where the application stands on the citizen's road ([journeySteps]):
  /// the index of the step under way, [journeySteps].length once the permit
  /// is out, and null once the application is closed without one (rejected,
  /// withdrawn, expired), where the road no longer applies. Revision Required
  /// stays at Review: it is the office's review, waiting on the citizen. Out
  /// for Delivery stays at Release: the permit is not in the citizen's hands
  /// until they confirm it arrived.
  int? get journeyStep => switch (this) {
        LifecycleStatus.draft => 0,
        LifecycleStatus.submitted ||
        LifecycleStatus.received ||
        LifecycleStatus.documentVerification ||
        LifecycleStatus.underEvaluation ||
        LifecycleStatus.revisionRequired => 1,
        LifecycleStatus.assessed ||
        LifecycleStatus.paymentSubmitted ||
        LifecycleStatus.paymentUnderVerification ||
        LifecycleStatus.paymentVerified => 2,
        LifecycleStatus.forApproval => 3,
        LifecycleStatus.approved ||
        LifecycleStatus.permitGenerated ||
        LifecycleStatus.readyForRelease ||
        LifecycleStatus.outForDelivery => 4,
        LifecycleStatus.released || LifecycleStatus.completed => journeySteps.length,
        LifecycleStatus.rejected || LifecycleStatus.cancelled || LifecycleStatus.expired => null,
      };

  /// The status named [label], or null for one this app does not know yet.
  /// The server may add a status before the app learns it (ebpco-api 070
  /// added Out for Delivery); that must never break a screen, and it must
  /// never read as something it is not — an unknown status once fell back
  /// to Draft, which offered "Continue Application" on a filed one.
  static LifecycleStatus? tryFromLabel(String label) {
    for (final status in LifecycleStatus.values) {
      if (status.label == label) return status;
    }
    return null;
  }
}

/// The "what happens next" line for a status this app does not know yet —
/// the portal's `nextStepTextOf`.
const unknownStatusNextStep = 'The office is working on your application. Check back here for updates.';

/// The coarse, citizen-facing status — what every screen in this app
/// renders. Prefer the server's own `applicantStatus` field over deriving
/// this locally; [ApplicantStatusX.fromLifecycle] exists for the few
/// contexts (e.g. the timeline) that only have the raw lifecycle string.
enum ApplicantStatus {
  draft,
  submitted,
  underReview,
  paymentVerification,
  approved,
  readyForRelease,
  rejected,
  // Standards round (6 Dec 2026, EV-01): an application that lapsed (an
  // unpaid order, an unanswered revision) is Expired, not Rejected — nobody
  // turned it down.
  expired,
}

extension ApplicantStatusX on ApplicantStatus {
  String get label => switch (this) {
        ApplicantStatus.draft => 'Draft',
        ApplicantStatus.submitted => 'Submitted',
        ApplicantStatus.underReview => 'Under Review',
        ApplicantStatus.paymentVerification => 'Payment Verification',
        ApplicantStatus.approved => 'Approved',
        ApplicantStatus.readyForRelease => 'Ready for Release',
        ApplicantStatus.rejected => 'Rejected',
        ApplicantStatus.expired => 'Expired',
      };

  static ApplicantStatus fromLabel(String label) {
    for (final status in ApplicantStatus.values) {
      if (status.label == label) return status;
    }
    return ApplicantStatus.draft;
  }

  static ApplicantStatus fromLifecycle(LifecycleStatus status) => switch (status) {
        LifecycleStatus.draft => ApplicantStatus.draft,
        LifecycleStatus.submitted => ApplicantStatus.submitted,
        LifecycleStatus.received => ApplicantStatus.submitted,
        LifecycleStatus.documentVerification => ApplicantStatus.underReview,
        LifecycleStatus.underEvaluation => ApplicantStatus.underReview,
        LifecycleStatus.revisionRequired => ApplicantStatus.underReview,
        LifecycleStatus.assessed => ApplicantStatus.paymentVerification,
        LifecycleStatus.paymentSubmitted => ApplicantStatus.paymentVerification,
        LifecycleStatus.paymentUnderVerification => ApplicantStatus.paymentVerification,
        LifecycleStatus.paymentVerified => ApplicantStatus.paymentVerification,
        LifecycleStatus.forApproval => ApplicantStatus.paymentVerification,
        LifecycleStatus.approved => ApplicantStatus.approved,
        LifecycleStatus.permitGenerated => ApplicantStatus.approved,
        LifecycleStatus.readyForRelease => ApplicantStatus.readyForRelease,
        LifecycleStatus.outForDelivery => ApplicantStatus.readyForRelease,
        LifecycleStatus.released => ApplicantStatus.readyForRelease,
        LifecycleStatus.completed => ApplicantStatus.readyForRelease,
        LifecycleStatus.rejected => ApplicantStatus.rejected,
        LifecycleStatus.cancelled => ApplicantStatus.rejected,
        LifecycleStatus.expired => ApplicantStatus.expired,
      };
}

/// The word actually shown on screen for a raw lifecycle status — distinct
/// from [ApplicantStatusX.fromLifecycle], which stays the categorization
/// every filter/count needs. Withdrawing your OWN application and having
/// the LGU reject it both categorize as "nothing more to do here" for
/// filtering, but they are not the same sentence to read — "Rejected" on an
/// application the citizen cancelled themselves would read as the
/// Municipality having turned them down. Ported verbatim from
/// `status.model.ts`'s `applicantStatusLabel`.
String applicantStatusLabel(LifecycleStatus status) {
  if (status == LifecycleStatus.cancelled) return 'Cancelled';
  return ApplicantStatusX.fromLifecycle(status).label;
}

class StatusStyle {
  final Color background;
  final Color foreground;
  const StatusStyle(this.background, this.foreground);
}

/// The app's palette for the status map's five colour names (standards
/// round, 6 Dec 2026, EV-08): the colours are the server's, the shades this
/// app's. "Under Review" was red-pink here, so it read as an error.
StatusStyle statusStyleOf(StatusColour colour) => switch (colour) {
      StatusColour.grey => const StatusStyle(AppColors.gray100, AppColors.gray700),
      StatusColour.blue => const StatusStyle(AppColors.info100, AppColors.infoText),
      StatusColour.amber => const StatusStyle(AppColors.warning100, AppColors.warningText),
      StatusColour.green => const StatusStyle(AppColors.success100, AppColors.successText),
      StatusColour.red => const StatusStyle(AppColors.danger100, AppColors.dangerText),
    };

/// What an application's pill reads, and its colour, from the one status map:
/// the words are the citizen portal's [statusLabel] (the server's
/// `applicantStatus`, said more exactly where the coarse word would mislead),
/// the colour is the map's for the raw lifecycle status (Revision Required and
/// Awaiting Payment amber: waiting on the citizen), else for the applicant
/// status.
StatusEntry applicationStatusEntry({required String lifecycleStatus, required String applicantStatus, required String label}) {
  final map = StatusMap.instance;
  final colour = map.knows(StatusFamily.application, lifecycleStatus)
      ? map.entry(StatusFamily.application, lifecycleStatus).colour
      : map.entry(StatusFamily.applicantStatus, applicantStatus).colour;
  return StatusEntry(label, colour);
}

/// A document's review verdict (documents.review_status). The status map has
/// no family for it yet (its `document` family is the upload scan), so these
/// few colours stay here until the server adds one; a verdict the map does
/// know (Rejected, Revision Required, Expired) takes the map's colour.
StatusEntry documentReviewEntry(String reviewStatus) {
  final map = StatusMap.instance;
  for (final family in const ['documentReview', StatusFamily.application]) {
    if (map.knows(family, reviewStatus)) return StatusEntry(reviewStatus, map.entry(family, reviewStatus).colour);
  }
  return StatusEntry(reviewStatus, switch (reviewStatus) {
    'Accepted' => StatusColour.green,
    'Uploaded' || 'Under Review' => StatusColour.blue,
    'Missing' => StatusColour.amber,
    _ => StatusColour.grey,
  });
}
