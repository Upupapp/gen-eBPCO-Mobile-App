import 'package:flutter/material.dart';

import '../services/lgu_service.dart';

/// The neutral eBPCO mark, bundled: shown wherever the chosen LGU has set no
/// seal of its own (and as the app icon). It is no LGU's seal: one store build
/// serves every municipality, so nothing bundled may be one LGU's emblem.
const neutralMarkAsset = 'assets/images/ebpco_mark.png';

/// The chosen LGU's seal (`GET /lgu` → `seal.url`) when it set one, else the
/// neutral eBPCO mark. Redrawn when the settings arrive; a seal that cannot be
/// fetched falls back to the mark, never to another LGU's.
class LguSeal extends StatelessWidget {
  final double? width;
  final double? height;
  final BoxFit fit;

  const LguSeal({super.key, this.width, this.height, this.fit = BoxFit.contain});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: LguService.instance,
      builder: (context, _) {
        final mark = Image.asset(neutralMarkAsset, width: width, height: height, fit: fit);
        final url = LguService.instance.sealUrl;
        if (url == null) return mark;
        return Image.network(
          url,
          headers: LguService.instance.requestHeaders,
          width: width,
          height: height,
          fit: fit,
          errorBuilder: (_, _, _) => mark,
        );
      },
    );
  }
}

/// The chosen LGU's photo (`GET /lgu` → `photo.url`, its town hall or a view
/// of the town) when it set one, else a plain panel in its own brand colours.
/// Never a bundled photo: no picture of one real place may stand in for
/// another LGU's.
class LguPhotoPanel extends StatelessWidget {
  final Alignment alignment;

  const LguPhotoPanel({super.key, this.alignment = Alignment.center});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: LguService.instance,
      builder: (context, _) {
        final lgu = LguService.instance;
        final panel = DecoratedBox(
          key: const ValueKey('lgu-photo-panel'),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [lgu.deep, lgu.primary],
            ),
          ),
          child: const SizedBox.expand(),
        );
        final url = lgu.photoUrl;
        if (url == null) return panel;
        return Image.network(
          url,
          headers: lgu.requestHeaders,
          fit: BoxFit.cover,
          alignment: alignment,
          // The panel until the photo arrives, and if it never does.
          frameBuilder: (_, child, frame, wasSynchronouslyLoaded) =>
              frame == null && !wasSynchronouslyLoaded ? panel : child,
          errorBuilder: (_, _, _) => panel,
        );
      },
    );
  }
}
