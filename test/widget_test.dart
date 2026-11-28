import 'package:flutter_test/flutter_test.dart';
import 'package:vid_grab_pro/main.dart';

void main() {
  testWidgets('VidGrabApp renders header smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const VidGrabApp());
    await tester.pump();

    expect(find.text('VidGrab Pro'), findsOneWidget);
    expect(find.text('Select Platform'), findsOneWidget);
  });
}
