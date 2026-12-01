import 'package:agro_log/app.dart';
import 'package:agro_log/providers/agro_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('AgroLogApp renders loading state', (WidgetTester tester) async {
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => AgroProvider(),
        child: const AgroLogApp(),
      ),
    );
    expect(find.text('正在初始化农艺数据库...'), findsOneWidget);
  });
}
