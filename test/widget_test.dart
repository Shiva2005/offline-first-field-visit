import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:field_visit/main.dart';
import 'package:field_visit/services/visit_store.dart';

void main() {
  testWidgets('shows today screen and opens the visit form', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const FieldVisitApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump();

    expect(find.text('Today’s Visits'), findsOneWidget);
    expect(find.text('No visits yet today'), findsOneWidget);

    await tester.tap(find.byTooltip('Log Visit'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(TextFormField), findsNWidgets(2));
    expect(find.byType(DropdownButtonFormField<String>), findsOneWidget);
    expect(find.text('Enter shop name'), findsOneWidget);
    expect(find.text('Select outcome'), findsOneWidget);
    expect(find.text('Add Photo (Optional)'), findsOneWidget);
    expect(find.text('Save Visit'), findsOneWidget);
  });

  testWidgets('retry with no work shows the up-to-date message',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = VisitStore(connectionCheck: () async => false);
    await store.load();
    await tester.pumpWidget(MaterialApp(home: TodayScreen(store: store)));
    await tester.pump();

    await tester.tap(find.byTooltip('Retry sync'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(
      find.text('No sync needed. All visits are up to date.'),
      findsOneWidget,
    );
    store.dispose();
  });
}
