import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:task_manager/main.dart';
import 'package:task_manager/models/task.dart';
import 'package:task_manager/providers/task_provider.dart';

void main() {
  // Starts the app at phone size and goes past the welcome screen.
  Future<TaskProvider> openApp(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    double textScale = 1,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    // Stops the endless welcome animation so pumpAndSettle can finish.
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);

    final provider = TaskProvider();
    await tester.pumpWidget(
      ChangeNotifierProvider.value(value: provider, child: const MyApp()),
    );
    await tester.ensureVisible(find.text('Get started'));
    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();
    return provider;
  }

  Future<void> addTask(WidgetTester tester, String title) async {
    await tester.tap(find.byTooltip('Add task'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), title);
    await tester.tap(find.text('Save task'));
    await tester.pumpAndSettle();
  }

  testWidgets('adds a task and shows it on Home and Tasks', (tester) async {
    final provider = await openApp(tester);
    expect(find.text('Nothing is pending'), findsOneWidget);

    await addTask(tester, 'Buy groceries');

    expect(provider.tasks.single.title, 'Buy groceries');
    expect(find.text('1 task is pending'), findsOneWidget);
    await tester.tap(find.text('Tasks'));
    await tester.pumpAndSettle();
    expect(find.text('Buy groceries'), findsOneWidget);
  });

  testWidgets('does not save a task without a title', (tester) async {
    final provider = await openApp(tester);
    await addTask(tester, '   ');

    expect(find.text('Enter a title for the task.'), findsOneWidget);
    expect(provider.tasks, isEmpty);
  });

  testWidgets('deletes a task and brings it back with Undo', (tester) async {
    final provider = await openApp(tester);
    provider
      ..addTask('First')
      ..addTask('Second');
    await tester.tap(find.text('Tasks'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Delete "First"'));
    await tester.pumpAndSettle();
    expect(provider.tasks.map((t) => t.title), ['Second']);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(provider.tasks.map((t) => t.title), ['First', 'Second']);
  });

  testWidgets('swiping a task away can be undone', (tester) async {
    final provider = await openApp(tester);
    provider.addTask('Only');
    await tester.tap(find.text('Tasks'));
    await tester.pumpAndSettle();

    await tester.drag(find.text('Only'), const Offset(-400, 0));
    await tester.pumpAndSettle();
    expect(provider.tasks, isEmpty);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.text('Only'), findsOneWidget);
  });

  testWidgets('a finished task stays finished when another is deleted',
      (tester) async {
    final provider = await openApp(tester);
    provider
      ..addTask('First')
      ..addTask('Second');
    provider.toggleDone(provider.tasks.first.id);
    provider.deleteTask(provider.tasks.first.id);

    expect(provider.tasks.single.title, 'Second');
    expect(provider.tasks.single.isDone, isFalse);
  });

  testWidgets('a task added from the calendar uses the selected day',
      (tester) async {
    final provider = await openApp(tester);
    await tester.tap(find.text('Calendar'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.arrow_forward_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('15'));
    await tester.pumpAndSettle();
    await addTask(tester, 'Dentist');

    final now = DateTime.now();
    expect(provider.tasks.single.date, DateTime(now.year, now.month + 1, 15));
    expect(find.text('Dentist'), findsOneWidget);
  });

  // An overflow is reported as a test failure, so visiting the screens is the check.
  for (final (name, size, scale) in [
    ('small phone with large text', const Size(320, 568), 1.6),
    ('desktop window', const Size(1280, 800), 1.0),
  ]) {
    testWidgets('every screen fits on a $name', (tester) async {
      final provider = await openApp(tester, size: size, textScale: scale);
      final today = DateUtils.dateOnly(DateTime.now());
      provider
        ..addTask('A task with a rather long title that needs to wrap',
            date: today, time: const TimeOfDay(hour: 0, minute: 0))
        ..addTask('Another one',
            date: today, time: const TimeOfDay(hour: 23, minute: 59));
      for (final tab in ['Tasks', 'Calendar', 'Home']) {
        await tester.tap(find.text(tab).last);
        await tester.pumpAndSettle();
      }
      await tester.tap(find.byTooltip('Add task'));
      await tester.pumpAndSettle();
      expect(find.text('Save task'), findsOneWidget);
    });
  }

  test('deadlines decide what is due today and what is overdue', () {
    final now = DateTime(2026, 5, 10, 12);
    Task on(int day, [TimeOfDay? time]) =>
        Task(id: 0, title: '', date: DateTime(2026, 5, day), time: time);

    expect(on(10).isDueToday(now), isTrue);
    expect(on(10).isOverdue(now), isFalse);
    expect(on(9).isOverdue(now), isTrue);
    expect(on(10, const TimeOfDay(hour: 9, minute: 0)).isOverdue(now), isTrue);
    expect(on(10, const TimeOfDay(hour: 15, minute: 0)).isDueToday(now), isTrue);
    expect(on(9).copyWith(isDone: true).isOverdue(now), isFalse);
  });

  test('next up is the nearest deadline, with undated tasks last', () {
    final provider = TaskProvider()
      ..addTask('Undated')
      ..addTask('Later', date: DateTime(2030, 1, 2))
      ..addTask('Sooner', date: DateTime(2030, 1, 1));
    expect(provider.nextUp?.title, 'Sooner');
  });
}
