import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:task_manager/main.dart';
import 'package:task_manager/models/task.dart';
import 'package:task_manager/providers/task_provider.dart';
import 'package:task_manager/utils/date_labels.dart';

void main() {
  // Without the app's own fonts, tests draw every letter as a wide square, and
  // the checks for overflowing text would mean nothing.
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    const fonts = {
      'Bricolage Grotesque': [
        'BricolageGrotesque-Medium',
        'BricolageGrotesque-SemiBold',
        'BricolageGrotesque-Bold',
      ],
      'Bricolage Grotesque Display': ['BricolageGrotesqueDisplay-ExtraBold'],
    };
    for (final MapEntry(key: family, value: files) in fonts.entries) {
      final loader = FontLoader(family);
      for (final file in files) {
        loader.addFont(rootBundle.load('assets/fonts/$file.ttf'));
      }
      await loader.load();
    }
  });

  // Starts the app at phone size and goes past the welcome page.
  Future<TaskProvider> openApp(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    double textScale = 1,
    bool animations = false,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        FakeAccessibilityFeatures(disableAnimations: !animations);
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);

    final provider = TaskProvider();
    await tester.pumpWidget(
      ChangeNotifierProvider.value(value: provider, child: const MyApp()),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Start my list'));
    await tester.tap(find.text('Start my list'));
    await tester.pumpAndSettle();
    return provider;
  }

  Future<void> openTab(WidgetTester tester, String name) async {
    await tester.tap(find.text(name).last);
    await tester.pumpAndSettle();
  }

  Future<void> addTask(WidgetTester tester, String title) async {
    await tester.tap(find.byTooltip('Add task'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), title);
    await tester.tap(find.text('Save task'));
    await tester.pumpAndSettle();
  }

  testWidgets('adds a task and shows it on every tab', (tester) async {
    final provider = await openApp(tester);
    expect(find.text('Nothing yet'), findsOneWidget);

    await addTask(tester, 'Buy groceries');

    expect(provider.tasks.single.title, 'Buy groceries');
    expect(find.text('0 of 1 done'), findsOneWidget);
    // A screen reader has to find the button by itself, not as part of the text.
    expect(find.bySemanticsLabel('Mark as done'), findsOneWidget);
    for (final tab in ['Today', 'All', 'Week']) {
      await openTab(tester, tab);
      expect(find.text('Buy groceries'), findsOneWidget, reason: tab);
    }
  });

  testWidgets('does not save a task without a title', (tester) async {
    final provider = await openApp(tester);
    await addTask(tester, '   ');

    expect(find.text('Write down what it is first'), findsOneWidget);
    expect(tester.testTextInput.isVisible, isTrue);
    expect(provider.tasks, isEmpty);
  });

  testWidgets('finishing the next task brings up the one after it, with undo',
      (tester) async {
    final provider = await openApp(tester, animations: true);
    provider
      ..addTask('First')
      ..addTask('Second');
    await tester.pumpAndSettle();

    await tester.tap(find.text('Mark as done'));
    await tester.pumpAndSettle();
    expect(provider.pending.map((t) => t.title), ['Second']);
    expect(find.text('First'), findsNothing);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(provider.pending.map((t) => t.title), ['First', 'Second']);
  });

  testWidgets('deletes a task and brings it back with Undo', (tester) async {
    final provider = await openApp(tester);
    provider
      ..addTask('First')
      ..addTask('Second');
    await openTab(tester, 'All');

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
    await openTab(tester, 'All');

    await tester.drag(find.text('Only'), const Offset(-400, 0));
    await tester.pumpAndSettle();
    expect(provider.tasks, isEmpty);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.text('Only'), findsOneWidget);
  });

  testWidgets('a task added from the Week tab uses the day that is open',
      (tester) async {
    final provider = await openApp(tester);
    await openTab(tester, 'Week');
    await tester.tap(find.byTooltip('Next week'));
    await tester.pumpAndSettle();
    expect(find.text('Next week'), findsOneWidget);

    await addTask(tester, 'Dentist');

    final today = DateUtils.dateOnly(DateTime.now());
    expect(provider.tasks.single.date, addDays(today, 7));
    expect(find.text('Dentist'), findsOneWidget);

    // Back to this week, where the task is no longer shown.
    await openTab(tester, 'Today');
    await openTab(tester, 'Week');
    await tester.tap(find.byTooltip('Previous week'));
    await tester.pumpAndSettle();
    expect(find.text('This week'), findsOneWidget);
    expect(find.text('Dentist'), findsNothing);
  });

  testWidgets('a day with very many tasks still fits', (tester) async {
    final provider = await openApp(tester);
    final today = DateUtils.dateOnly(DateTime.now());
    for (var i = 0; i < 150; i++) {
      provider.addTask('Task $i', date: today);
    }
    await tester.pumpAndSettle();
    expect(find.text('0 of 150 done'), findsOneWidget);
  });

  // An overflow is reported as a test failure, so visiting the screens is the check.
  for (final (name, size, scale) in [
    ('small phone with large text', const Size(320, 568), 1.6),
    ('phone on its side', const Size(844, 390), 1.0),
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
      await openTab(tester, 'All');
      await openTab(tester, 'Week');
      // Other weeks can have a longer title and more buttons.
      for (var i = 0; i < 6; i++) {
        await tester.tap(find.byTooltip('Next week'));
        await tester.pumpAndSettle();
      }
      await openTab(tester, 'Today');
      await tester.tap(find.byTooltip('Add task'));
      await tester.pumpAndSettle();
      expect(find.text('Save task'), findsOneWidget);
    });
  }

  test('deadlines decide which group a task is in', () {
    final now = DateTime(2026, 5, 10, 12);
    TaskGroup group(int day, [TimeOfDay? time]) =>
        Task(id: 0, title: '', date: DateTime(2026, 5, day), time: time)
            .groupAt(now);

    expect(group(9), TaskGroup.overdue);
    expect(group(10), TaskGroup.today);
    expect(group(10, const TimeOfDay(hour: 9, minute: 0)), TaskGroup.overdue);
    expect(group(10, const TimeOfDay(hour: 15, minute: 0)), TaskGroup.today);
    expect(group(11), TaskGroup.comingUp);
    expect(const Task(id: 0, title: '').groupAt(now), TaskGroup.noDate);
    expect(
      Task(id: 0, title: '', date: DateTime(2026, 5, 9), isDone: true)
          .groupAt(now),
      TaskGroup.done,
    );
  });

  test('pending tasks are sorted by deadline, with undated tasks last', () {
    final provider = TaskProvider()
      ..addTask('Undated')
      ..addTask('Later', date: DateTime(2030, 1, 2))
      ..addTask('Sooner', date: DateTime(2030, 1, 1));
    expect(
      provider.pending.map((t) => t.title),
      ['Sooner', 'Later', 'Undated'],
    );
  });

  test('weeks are named and start on the right day', () {
    final now = DateTime(2026, 12, 25);
    final sunday = startOfWeek(now, 0);
    expect(sunday, DateTime(2026, 12, 20));
    expect(startOfWeek(sunday, 0), sunday);
    expect(startOfWeek(now, 1), DateTime(2026, 12, 21));
    expect(startOfWeek(sunday, 1), DateTime(2026, 12, 14));

    expect(weekTitle(sunday, sunday), 'This week');
    expect(weekTitle(DateTime(2026, 12, 27), sunday), 'Next week');
    expect(weekTitle(DateTime(2027, 1, 3), sunday), 'January');
    expect(weekRange(sunday, now), 'Dec 20 to 26');
    expect(weekRange(DateTime(2026, 12, 27), now), 'Dec 27 to Jan 2, 2027');
    expect(weekRange(DateTime(2027, 1, 3), now), 'Jan 3 to 9, 2027');
  });
}
