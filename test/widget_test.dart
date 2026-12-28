import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:task_manager/main.dart';
import 'package:task_manager/models/task.dart';
import 'package:task_manager/providers/task_provider.dart';
import 'package:task_manager/utils/app_version.dart';
import 'package:task_manager/utils/browser.dart';
import 'package:task_manager/utils/date_labels.dart';
import 'package:task_manager/widgets/app_logo.dart';
import 'package:task_manager/widgets/dock.dart';
import 'package:task_manager/widgets/key_button.dart';
import 'package:task_manager/widgets/surface.dart';
import 'package:task_manager/widgets/time_dial.dart';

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
      'Bricolage Grotesque Display': ['BricolageGrotesqueDisplay-Bold'],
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
    await tester.ensureVisible(find.text('Start today'));
    await tester.tap(find.text('Start today'));
    await tester.pumpAndSettle();
    return provider;
  }

  // Everything the phone was asked to vibrate, such as "selectionClick".
  List<String> recordHaptics(WidgetTester tester) {
    final felt = <String>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') {
        felt.add('${call.arguments}'.split('.').last);
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    return felt;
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

  // The card in front is the only one with a check key.
  Finder inFront(String title) => find.descendant(
    of: find.ancestor(
      of: find.byTooltip('Mark as done'),
      matching: find.byType(Column),
    ),
    matching: find.text(title),
  );

  const releases = 'https://github.com/Kortzyy/TaskManager/releases';

  // What GitHub says about the last release.
  http.Response release(
    String tag, {
    List<String> files = const ['app-release.apk'],
  }) => http.Response(
    jsonEncode({
      'tag_name': tag,
      'html_url': '$releases/tag/$tag',
      'assets': [
        for (final file in files)
          {
            'name': file,
            'browser_download_url': '$releases/download/$tag/$file',
          },
      ],
    }),
    200,
  );

  // Taps something while GitHub gives this answer.
  Future<void> tapWithAnswer(
    WidgetTester tester,
    Finder target,
    MockClientHandler answer,
  ) => http.runWithClient(() => tester.tap(target), () => MockClient(answer));

  Future<void> checkForUpdates(
    WidgetTester tester,
    MockClientHandler answer,
  ) async {
    final key = find.text('Check for updates', skipOffstage: false);
    await tester.ensureVisible(key);
    await tester.pumpAndSettle();
    await tapWithAnswer(tester, key, answer);
    await tester.pumpAndSettle();
  }

  // Every link that the app opened. Without [hasBrowser] it can't open any.
  List<String> recordLinks(WidgetTester tester, {bool hasBrowser = true}) {
    final opened = <String>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(Browser.channel, (call) async {
      if (hasBrowser) opened.add('${call.arguments}');
      return hasBrowser;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(Browser.channel, null),
    );
    return opened;
  }

  testWidgets('dragging across "Someday" opens the app', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final felt = recordHaptics(tester);
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => TaskProvider(),
        child: const MyApp(),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(AppLogo), findsOneWidget);
    expect(find.text('ToDos'), findsOneWidget);
    // The button stands halfway between the words and the edge of the screen.
    final words = tester.getRect(find.textContaining('Cross out someday'));
    final button = tester.getRect(find.byType(KeyButton));
    final halfway = (words.bottom + 844) / 2;
    expect(button.center.dy, moreOrLessEquals(halfway, epsilon: 8));

    await tester.drag(find.text('Someday'), const Offset(260, 0));
    await tester.pumpAndSettle();

    expect(find.text('Someday'), findsNothing);
    expect(find.text('Nothing yet'), findsOneWidget);
    expect(felt.last, 'successNotification');
  });

  testWidgets('adds a task and shows it on every tab', (tester) async {
    final provider = await openApp(tester);
    expect(find.text('Nothing yet'), findsOneWidget);

    await addTask(tester, 'Buy groceries');

    expect(provider.tasks.single.title, 'Buy groceries');
    expect(find.text('0 of 1 done'), findsOneWidget);
    for (final tab in ['Today', 'All', 'Week']) {
      await openTab(tester, tab);
      expect(find.text('Buy groceries'), findsOneWidget, reason: tab);
    }
  });

  testWidgets('a screen reader finds the buttons by themselves', (
    tester,
  ) async {
    final provider = await openApp(tester);
    provider.addTask('Buy groceries');
    await tester.pumpAndSettle();
    for (final name in ['Mark as done', 'Add task']) {
      expect(
        tester.getSemantics(find.byTooltip(name)),
        isSemantics(tooltip: name, isButton: true, hasTapAction: true),
      );
    }
    await openTab(tester, 'All');
    expect(
      tester.getSemantics(
        find.bySemanticsLabel('Mark "Buy groceries" as done'),
      ),
      isSemantics(hasCheckedState: true, hasTapAction: true),
    );
  });

  testWidgets('does not save a task without a title', (tester) async {
    final provider = await openApp(tester);
    final felt = recordHaptics(tester);
    await addTask(tester, '   ');

    expect(find.text('Write down what it is first'), findsOneWidget);
    expect(tester.testTextInput.isVisible, isTrue);
    expect(provider.tasks, isEmpty);
    expect(felt.last, 'errorNotification');
  });

  testWidgets('finishing the next task brings up the one after it, with undo', (
    tester,
  ) async {
    final provider = await openApp(tester, animations: true);
    provider
      ..addTask('First')
      ..addTask('Second');
    await tester.pumpAndSettle();
    expect(inFront('First'), findsOneWidget);

    await tester.tap(find.byTooltip('Mark as done'));
    await tester.pumpAndSettle();
    expect(provider.pending.map((t) => t.title), ['Second']);
    expect(find.text('First'), findsNothing);
    expect(inFront('Second'), findsOneWidget);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(provider.pending.map((t) => t.title), ['First', 'Second']);
    expect(inFront('First'), findsOneWidget);
  });

  testWidgets('dragging past halfway crosses a task out', (tester) async {
    final provider = await openApp(tester, animations: true);
    provider.addTask('Finish project report');
    await tester.pumpAndSettle();
    final felt = recordHaptics(tester);
    final title = find.text('Finish project report');
    final start = tester.getTopLeft(title) + const Offset(10, 20);

    // Letting go too early leaves the task as it was.
    await tester.dragFrom(start, const Offset(90, 0));
    await tester.pumpAndSettle();
    expect(provider.pending, hasLength(1));
    expect(felt, isNot(contains('successNotification')));

    felt.clear();
    await tester.dragFrom(start, const Offset(220, 0));
    await tester.pumpAndSettle();
    expect(provider.pending, isEmpty);
    expect(find.text('All done'), findsOneWidget);
    // One click at halfway, and a confirmation at the end.
    expect(felt.where((it) => it == 'lightImpact'), hasLength(1));
    expect(felt.last, 'successNotification');
  });

  testWidgets('tapping a card brings it to the front', (tester) async {
    final provider = await openApp(tester, animations: true);
    for (var i = 1; i <= 7; i++) {
      provider.addTask('Task $i');
    }
    await tester.pumpAndSettle();
    expect(find.text('See 3 more'), findsOneWidget);

    await tester.tap(find.text('Task 3'));
    await tester.pumpAndSettle();
    expect(inFront('Task 3'), findsOneWidget);

    // Then the next one in line follows again.
    await tester.tap(find.byTooltip('Mark as done'));
    await tester.pumpAndSettle();
    expect(provider.tasks.singleWhere((t) => t.isDone).title, 'Task 3');
    expect(inFront('Task 1'), findsOneWidget);

    // The message with Undo covers the end of the pile until it goes away.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.tap(find.text('See 2 more'));
    await tester.pumpAndSettle();
    expect(find.text('All tasks'), findsOneWidget);
  });

  testWidgets('deletes a task and brings it back with Undo', (tester) async {
    final provider = await openApp(tester);
    provider
      ..addTask('First')
      ..addTask('Second');
    await openTab(tester, 'All');
    final felt = recordHaptics(tester);

    await tester.tap(find.byTooltip('Delete "First"'));
    await tester.pumpAndSettle();
    expect(provider.tasks.map((t) => t.title), ['Second']);
    expect(felt, ['mediumImpact']);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(provider.tasks.map((t) => t.title), ['First', 'Second']);
  });

  testWidgets('swiping a task away can be undone', (tester) async {
    final provider = await openApp(tester);
    provider.addTask('Only');
    await openTab(tester, 'All');

    await tester.drag(find.text('Only'), const Offset(-300, 0));
    await tester.pumpAndSettle();
    expect(provider.tasks, isEmpty);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.text('Only'), findsOneWidget);
  });

  testWidgets('a finished task moves to Done and can be reopened there', (
    tester,
  ) async {
    final provider = await openApp(tester);
    provider.addTask('Only');
    await openTab(tester, 'All');

    await tester.tap(find.bySemanticsLabel('Mark "Only" as done'));
    await tester.pumpAndSettle();
    expect(find.text('Nothing to do. Tap + to add a task.'), findsOneWidget);

    await tester.tap(find.textContaining('Done  '));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Mark "Only" as done'));
    await tester.pumpAndSettle();
    expect(provider.pending, hasLength(1));
    expect(find.text('Finished tasks will show up here.'), findsOneWidget);
  });

  testWidgets('a task added from the Week tab uses the day that is open', (
    tester,
  ) async {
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
    await tester.tap(find.text('Back to today'));
    await tester.pumpAndSettle();
    expect(find.text('This week'), findsOneWidget);
    expect(find.text('Dentist'), findsNothing);
  });

  testWidgets('sliding over the days opens them', (tester) async {
    final provider = await openApp(tester);
    final start = startOfWeek(DateTime.now(), 0);
    provider
      ..addTask('On the first day', date: start)
      ..addTask('On the last day', date: addDays(start, 6));
    await openTab(tester, 'Week');
    final felt = recordHaptics(tester);

    // The seven days share the width between the margins of 24.
    final days = tester.getCenter(find.text('Sun')).dy;
    final finger = await tester.startGesture(Offset(195, days));
    await finger.moveTo(Offset(120, days));
    await finger.moveTo(Offset(30, days));
    await tester.pumpAndSettle();
    expect(find.text('On the first day'), findsOneWidget);
    await finger.moveTo(Offset(360, days));
    await finger.up();
    await tester.pumpAndSettle();
    expect(find.text('On the last day'), findsOneWidget);
    expect(felt.toSet(), {'selectionClick'});
  });

  testWidgets('the bar can be tapped, slid, and left with the back button', (
    tester,
  ) async {
    await openApp(tester, animations: true);
    final felt = recordHaptics(tester);

    await openTab(tester, 'Week');
    expect(find.text('This week'), findsOneWidget);
    expect(felt, ['selectionClick']);

    final finger = await tester.startGesture(
      tester.getCenter(find.text('Week')),
    );
    await finger.moveBy(const Offset(40, 0));
    await finger.moveTo(tester.getCenter(find.text('All')));
    await finger.up();
    await tester.pumpAndSettle();
    expect(find.text('All tasks'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Nothing yet'), findsOneWidget);
  });

  // The panel of the navigation bar, without the space around it.
  Rect barOf(WidgetTester tester) => tester.getRect(
    find
        .descendant(of: find.byType(Dock), matching: find.byType(Surface))
        .first,
  );

  testWidgets('the add key hides neither the bar, a task, nor Undo', (
    tester,
  ) async {
    final provider = await openApp(tester);
    final today = DateUtils.dateOnly(DateTime.now());
    for (var i = 1; i <= 12; i++) {
      provider.addTask('Task $i', date: today);
    }
    final key = tester.getRect(find.byTooltip('Add task'));
    expect(key.bottom, lessThan(barOf(tester).top));
    expect(key.right, barOf(tester).right);

    for (final (tab, last) in [
      ('Today', 'See 8 more'),
      ('Week', 'Task 12'),
      ('All', 'Task 12'),
    ]) {
      await openTab(tester, tab);
      await tester.dragFrom(const Offset(195, 400), const Offset(0, -3000));
      await tester.pumpAndSettle();
      expect(tester.getRect(find.text(last)).bottom, lessThan(key.top));
    }
    final update = find.ancestor(
      of: find.text('Check for updates'),
      matching: find.byType(KeyButton),
    );
    expect(tester.getRect(update).bottom, lessThan(key.top));

    await tester.tap(find.byTooltip('Delete "Task 12"'));
    await tester.pumpAndSettle();
    expect(tester.getRect(find.text('Undo')).bottom, lessThan(key.top));
  });

  testWidgets('the add key is next to the bar on a wide screen', (
    tester,
  ) async {
    await openApp(tester, size: const Size(844, 390));
    final key = tester.getRect(find.byTooltip('Add task'));
    final bar = barOf(tester);
    expect(key.left, greaterThan(bar.right));
    expect(key.center.dy, bar.center.dy);
  });

  testWidgets('the keyboard does not push the add key up', (tester) async {
    await openApp(tester, animations: true);
    final key = find.byTooltip('Add task');
    final place = tester.getRect(key);
    await tester.tap(key);
    await tester.pumpAndSettle();
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pump();

    // The page shrinks back into the key while the keyboard is still open.
    await tester.tap(find.byTooltip('Close'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.getRect(key), place);
    await tester.pumpAndSettle();
  });

  testWidgets('pulling the dial sets a time in quarters of an hour', (
    tester,
  ) async {
    final provider = await openApp(tester);
    await tester.tap(find.byTooltip('Add task'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Dentist');
    // On another day than today the dial always starts at 9:00.
    await tester.tap(find.bySemanticsLabel('Tomorrow'));
    await tester.pumpAndSettle();
    expect(find.text('Any time'), findsOneWidget);

    // Without a time the dial still stands where it stood for today, so the
    // first pull goes all the way to the start of the day.
    await tester.drag(find.byType(TimeDial), const Offset(2000, 0));
    await tester.pumpAndSettle();
    expect(find.text('12:00 AM'), findsOneWidget);

    // Every step is 14 wide, and the first 20 only start the drag.
    await tester.drag(find.byType(TimeDial), const Offset(-14 * 6 - 20, 0));
    await tester.pumpAndSettle();
    final time = find.textContaining(' AM');
    final label = (tester.widget(time) as Text).data!;
    expect(label, matches(r'^\d+:(00|15|30|45) AM$'));

    await tester.tap(find.text('Save task'));
    await tester.pumpAndSettle();
    expect(provider.tasks.single.time!.minute % 15, 0);
  });

  testWidgets('a day with very many tasks still fits', (tester) async {
    final provider = await openApp(tester);
    final today = DateUtils.dateOnly(DateTime.now());
    for (var i = 0; i < 150; i++) {
      provider.addTask('Task $i', date: today);
    }
    await openTab(tester, 'Week');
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
        ..addTask(
          'A task with a rather long title that needs to wrap',
          date: today,
          time: const TimeOfDay(hour: 0, minute: 0),
        )
        ..addTask(
          'Uncharacteristically long words',
          date: today,
          time: const TimeOfDay(hour: 23, minute: 59),
        );
      await tester.pumpAndSettle();
      await openTab(tester, 'All');
      await checkForUpdates(tester, (_) async => release('v99'));
      expect(find.text('Download version 99'), findsOneWidget);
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

  testWidgets('a newer version can be downloaded', (tester) async {
    await openApp(tester, animations: true);
    final links = recordLinks(tester);
    final felt = recordHaptics(tester);
    await openTab(tester, 'All');
    expect(find.text('Version $appVersion'), findsOneWidget);

    late Uri asked;
    await checkForUpdates(tester, (request) async {
      asked = request.url;
      return release('v99');
    });
    expect(
      '$asked',
      '${releases.replaceFirst('github.com', 'api.github.com/repos')}/latest',
    );
    expect(find.text('Check for updates'), findsNothing);
    expect(felt.last, 'successNotification');
    expect(links, isEmpty);

    await tester.tap(find.text('Download version 99'));
    await tester.pumpAndSettle();
    expect(links, ['$releases/download/v99/app-release.apk']);
    expect(
      find.text('Open the downloaded file to install it.'),
      findsOneWidget,
    );
  });

  testWidgets('says so when the app is up to date', (tester) async {
    await openApp(tester);
    await openTab(tester, 'All');
    for (final answer in [
      release('v$appVersion'),
      release('v1'),
      // Nothing has been released yet.
      http.Response('{"message":"Not Found"}', 404),
    ]) {
      await checkForUpdates(tester, (_) async => answer);
      expect(find.text('You have the latest version.'), findsOneWidget);
      expect(find.text('Check for updates'), findsOneWidget);
    }
  });

  testWidgets('without internet, checking can be tried again', (tester) async {
    await openApp(tester);
    final felt = recordHaptics(tester);
    await openTab(tester, 'All');
    await checkForUpdates(
      tester,
      (_) async => throw const SocketException('No route'),
    );
    expect(find.text("Couldn't connect. Check your internet."), findsOneWidget);
    expect(felt.last, 'errorNotification');

    // The second try gets no answer at all, and one more tap doesn't ask again.
    var asked = 0;
    Future<http.Response> neverAnswer(http.Request request) {
      asked++;
      return Completer<http.Response>().future;
    }

    await checkForUpdates(tester, neverAnswer);
    expect(find.text("Couldn't connect. Check your internet."), findsNothing);
    await tapWithAnswer(tester, find.text('Checking…'), neverAnswer);
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    expect(asked, 1);
    expect(find.text("Couldn't connect. Check your internet."), findsOneWidget);

    await checkForUpdates(tester, (_) async => release('v99'));
    expect(find.text('Download version 99'), findsOneWidget);
  });

  testWidgets('opens the page of the releases when GitHub does not answer', (
    tester,
  ) async {
    for (final answer in [
      http.Response('{"message":"API rate limit exceeded"}', 403),
      http.Response('<html>', 502),
      http.Response('<html>', 200),
      release('no-number'),
    ]) {
      await tester.pumpWidget(const SizedBox());
      await openApp(tester);
      final links = recordLinks(tester);
      await openTab(tester, 'All');
      await checkForUpdates(tester, (_) async => answer);
      expect(find.text("Couldn't check right now."), findsOneWidget);
      await tester.tap(find.text('Open the download page'));
      await tester.pumpAndSettle();
      expect(links, ['$releases/latest'], reason: answer.body);
      // After that, the app can ask again.
      expect(find.text('Check for updates'), findsOneWidget);
    }
  });

  testWidgets('copies the link on a phone without a browser', (tester) async {
    await openApp(tester);
    recordLinks(tester, hasBrowser: false);
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    await openTab(tester, 'All');
    // Without exactly one APK, the page of the release shows what there is.
    await checkForUpdates(tester, (_) async => release('v99', files: const []));
    await tester.tap(find.text('Download version 99'));
    await tester.pumpAndSettle();
    expect(copied, '$releases/tag/v99');
    expect(find.text('Link copied. Paste it in your browser.'), findsOneWidget);
  });

  test('the version in the app is the version in pubspec.yaml', () {
    final version = RegExp(
      r'^version: (\S+)\+(\d+)$',
      multiLine: true,
    ).firstMatch(File('pubspec.yaml').readAsStringSync())!;
    expect(versionIn(version[1]!), appVersion);
    // Android only installs an update with a higher number than the last one.
    expect(version[2], appVersion.split('.').first);
  });

  test('versions are compared by their numbers', () {
    expect(versionIn('v13'), '13');
    expect(versionIn('v13.0.0'), '13');
    expect(versionIn('ToDos 13.10'), '13.10');
    expect(() => versionIn('latest'), throwsFormatException);

    expect(isNewer('13', '12'), isTrue);
    expect(isNewer('12', '12'), isFalse);
    expect(isNewer('9', '12'), isFalse);
    expect(isNewer('12.1', '12'), isTrue);
    expect(isNewer('12.10', '12.9'), isTrue);
    expect(isNewer('12', '12.1'), isFalse);
  });

  test('deadlines decide which group a task is in', () {
    final now = DateTime(2026, 5, 10, 12);
    TaskGroup group(int day, [TimeOfDay? time]) => Task(
      id: 0,
      title: '',
      date: DateTime(2026, 5, day),
      time: time,
    ).groupAt(now);

    expect(group(9), TaskGroup.overdue);
    expect(group(10), TaskGroup.today);
    expect(group(10, const TimeOfDay(hour: 9, minute: 0)), TaskGroup.overdue);
    expect(group(10, const TimeOfDay(hour: 15, minute: 0)), TaskGroup.today);
    expect(group(11), TaskGroup.comingUp);
    expect(const Task(id: 0, title: '').groupAt(now), TaskGroup.noDate);
    expect(
      Task(
        id: 0,
        title: '',
        date: DateTime(2026, 5, 9),
        isDone: true,
      ).groupAt(now),
      TaskGroup.done,
    );
  });

  test('pending tasks are sorted by deadline, with undated tasks last', () {
    final provider = TaskProvider()
      ..addTask('Undated')
      ..addTask('Later', date: DateTime(2030, 1, 2))
      ..addTask('Sooner', date: DateTime(2030, 1, 1));
    expect(provider.pending.map((t) => t.title), [
      'Sooner',
      'Later',
      'Undated',
    ]);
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
