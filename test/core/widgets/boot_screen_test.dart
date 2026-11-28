import 'package:flutter_test/flutter_test.dart';

import 'package:arken/core/widgets/arken_logo.dart';
import 'package:arken/core/widgets/boot_screen.dart';

void main() {
  testWidgets('shows the logo while starting', (tester) async {
    await tester.pumpWidget(const BootScreen());
    expect(find.byType(ArkenLogo), findsOneWidget);
    expect(find.bySemanticsLabel('ARKEN logo'), findsOneWidget);
  });

  testWidgets('explains a startup failure', (tester) async {
    await tester.pumpWidget(const BootScreen(error: 'Key is missing'));
    expect(find.byType(ArkenLogo), findsOneWidget);
    expect(find.text('Key is missing'), findsOneWidget);
  });
}
