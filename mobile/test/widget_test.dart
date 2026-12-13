import 'package:flutter_test/flutter_test.dart';
import 'package:inbox_sweep/main.dart';

void main() {
  testWidgets('ConnectScreen renders InboxSweep branding and Demo button', (tester) async {
    await tester.pumpWidget(const InboxSweepApp());

    expect(find.text('InboxSweep'), findsOneWidget);
    expect(find.text('Connect & Scan Inbox'), findsOneWidget);
    expect(find.text('Try Demo Inbox (No Login Needed)'), findsOneWidget);
  });
}
