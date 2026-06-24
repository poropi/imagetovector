// test/widget_smoke_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:imagetovector/app.dart';

void main() {
  testWidgets('app boots with title and open/save actions', (tester) async {
    await tester.pumpWidget(const MyApp());
    expect(find.text('Image to Vector'), findsOneWidget);
    expect(find.text('開く'), findsOneWidget);
    expect(find.text('SVG保存'), findsOneWidget);
    expect(find.text('画像をドロップ / 開く'), findsOneWidget);
  });
}
