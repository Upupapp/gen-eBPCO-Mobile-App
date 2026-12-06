import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:ebpco_mobile/main.dart';
import 'package:ebpco_mobile/screens/splash/splash_screen.dart';
import 'package:ebpco_mobile/widgets/lgu_emblem.dart';

void main() {
  testWidgets('app boots to the splash screen', (WidgetTester tester) async {
    await tester.pumpWidget(EbpcoMobileApp());

    expect(find.byType(SplashScreen), findsOneWidget);
    // The neutral eBPCO mark: no LGU is chosen yet, and no LGU's seal is bundled.
    expect(find.image(const AssetImage(neutralMarkAsset)), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });
}
