import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:selah/app/app.dart';

void main() {
  testWidgets('Selah welcome screen renders', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(child: SelahApp()),
    );

    await tester.pumpAndSettle();

    expect(find.textContaining('Grow in His Word'), findsOneWidget);
    expect(find.text('Welcome back'), findsOneWidget);
  });
}
