import 'package:flutter/material.dart';

import '../domain/models.dart';
import '../domain/status_map.dart';
import '../theme/app_status.dart';
import '../theme/soft_widget.dart';

/// A status pill — the design reference's dotted shape, in the status map's
/// words and colour (standards round, 6 Dec 2026: one map, read from the
/// server, the same on the Admin Portal, the Citizen portal and here).
/// Rebuilds when the server's map arrives.
class StatusBadge extends StatelessWidget {
  final StatusEntry Function() _resolve;

  /// The pill for a stored [statusKey] of a status [family] (`payment`,
  /// `delivery`, `verification`…).
  StatusBadge.of({super.key, required String family, required String statusKey})
      : _resolve = (() => StatusMap.instance.entry(family, statusKey));

  /// An application's pill ([ApplicationSummary.statusEntry]).
  StatusBadge.application(ApplicationSummary application, {super.key}) : _resolve = (() => application.statusEntry);

  /// A document's review verdict ([documentReviewEntry]).
  StatusBadge.review(String reviewStatus, {super.key}) : _resolve = (() => documentReviewEntry(reviewStatus));

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: StatusMap.instance,
        builder: (context, _) {
          final shown = _resolve();
          final style = statusStyleOf(shown.colour);
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(color: style.background, borderRadius: BorderRadius.circular(SoftRadius.pill)),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(width: 6, height: 6, decoration: BoxDecoration(color: style.foreground, shape: BoxShape.circle)),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    shown.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: SoftType.cellLabel.copyWith(color: style.foreground, fontWeight: FontWeight.w500),
                  ),
                ),
              ],
            ),
          );
        },
      );
}
