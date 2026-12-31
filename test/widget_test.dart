import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:task_manager/main.dart';
import 'package:task_manager/models/backup.dart';
import 'package:task_manager/models/task.dart';
import 'package:task_manager/providers/reminders_provider.dart';
import 'package:task_manager/providers/settings_provider.dart';
import 'package:task_manager/providers/task_provider.dart';
import 'package:task_manager/utils/app_version.dart';
import 'package:task_manager/utils/date_labels.dart';
import 'package:task_manager/utils/phone.dart';
import 'package:task_manager/utils/update_file.dart';
import 'package:task_manager/widgets/animated_rows.dart';
import 'package:task_manager/widgets/app_logo.dart';
import 'package:task_manager/widgets/dock.dart';
import 'package:task_manager/widgets/key_button.dart';
import 'package:task_manager/widgets/surface.dart';
import 'package:task_manager/widgets/time_dial.dart';
import 'package:task_manager/widgets/update_key.dart';

import '../tool/make_update.dart';

// A folder for the files of one test.
Directory temporaryFolder() {
  final folder = Directory.systemTemp.createTempSync('todos');
  addTearDown(() {
    try {
      folder.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows can still be looking for viruses in it.
    }
  });
  return folder;
}

// Does what MainActivity.kt does on a real phone.
class FakePhone {
  FakePhone(this._tester) {
    _messenger.setMockMethodCallHandler(Phone.channel, _answer);
    addTearDown(() => _messenger.setMockMethodCallHandler(Phone.channel, null));
  }

  final WidgetTester _tester;
  final texts = <String, String>{};
  final openedLinks = <String>[];

  // One item for every question, and whether the settings may open instead.
  final questions = <bool>[];
  bool hasBrowser = true;
  bool canNotify = true;
  bool canBeHeldBack = false;
  bool canGetLost = false;
  bool wasStopped = false;
  String maker = 'google';
  int backgroundQuestions = 0;
  int openedSettings = 0;

  // Where it keeps the APK of the app, and the APKs that it was asked to
  // install.
  Directory? _files;
  final installed = <String>[];
  bool canInstall = true;

  // The file that you choose when the app asks for one, outside the app. Without
  // a text, you go back instead.
  String fileName = '';
  String? file = '';
  bool canWriteFile = true;

  File get installedApk => File('${_files!.path}/base.apk');
  Directory get updateFolder => Directory('${_files!.path}/update');

  void installApp(Uint8List apk) {
    _files = temporaryFolder();
    installedApk.writeAsBytesSync(apk);
  }

  TestDefaultBinaryMessenger get _messenger =>
      _tester.binding.defaultBinaryMessenger;

  // The titles of the tasks that it is going to remind you of. Reminders.kt
  // finds them like this.
  var reminders = <String>[];

  // The look that its widget has.
  String? widgetLook;

  Future<Object?> _answer(MethodCall call) async {
    switch (call.method) {
      case 'openLink':
        if (hasBrowser) openedLinks.add(call.arguments as String);
        return hasBrowser;
      case 'read':
        return texts[call.arguments];
      case 'write':
        final {'name': String name, 'text': String text} =
            call.arguments as Map;
        texts[name] = text;
      case 'saveFile':
        final {'name': String name, 'text': String text} =
            call.arguments as Map;
        if (file == null) return null;
        if (!canWriteFile) return false;
        fileName = name;
        file = text;
        return true;
      case 'openFile':
        return file;
      case 'refresh':
        widgetLook = texts['look'];
        reminders = [
          for (final json in jsonDecode(texts['tasks'] ?? '[]') as List)
            if (Task.fromJson(json) case final task?
                when task.remindAt != null &&
                    !task.isDone &&
                    !task.isReminderSeen)
              task.title,
        ];
      case 'canNotify':
        return canNotify;
      case 'turnOnNotifications':
        questions.add(call.arguments as bool);
      case 'canBeHeldBack':
        return canBeHeldBack;
      case 'askToRunInBackground':
        backgroundQuestions++;
      case 'canGetLost':
        return canGetLost;
      case 'wasStopped':
        return wasStopped;
      case 'maker':
        return maker;
      case 'openAppSettings':
        openedSettings++;
        canGetLost = wasStopped = false;
      case 'installedApk':
        return _files == null ? null : installedApk.path;
      case 'updateFolder':
        return _files == null ? null : updateFolder.path;
      case 'install':
        if (canInstall) installed.add(call.arguments as String);
        return canInstall;
      default:
        throw MissingPluginException(call.method);
    }
    return null;
  }

  // Tells the app something while it is running.
  Future<void> _tell(String message, String text) async {
    await _messenger.handlePlatformMessage(
      Phone.channel.name,
      Phone.channel.codec.encodeMethodCall(MethodCall(message, text)),
      null,
    );
    await _tester.pumpAndSettle();
  }

  Future<void> tapReminder() => _tell('openPage', 'notifications');

  Future<void> tapAddOnWidget() => _tell('openPage', 'newTask');

  // Somebody finishes a task on the widget or in a notification. Tasks.kt saves the
  // tasks, and then it tells the app.
  Future<void> changeTasks(List<Task> tasks) async {
    texts['tasks'] = jsonEncode(tasks);
    await _tell('tasksChanged', texts['tasks']!);
  }
}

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

  // Shows the app at phone size, as it is right after it has started.
  Future<TaskProvider> startApp(
    WidgetTester tester, {
    List<Task> tasks = const [],
    bool isLight = false,
    AppPage? firstPage,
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

    final provider = TaskProvider(tasks);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => provider),
          ChangeNotifierProvider(
            create: (_) => SettingsProvider(isLight: isLight),
          ),
          ChangeNotifierProvider(create: (_) => RemindersProvider()..check()),
        ],
        child: MyApp(firstPage: firstPage),
      ),
    );
    // The line on the welcome page keeps moving, so this can't wait for the end.
    await tester.pump(const Duration(seconds: 1));
    return provider;
  }

  // Starts the app and goes past the welcome page.
  Future<TaskProvider> openApp(
    WidgetTester tester, {
    List<Task> tasks = const [],
    Size size = const Size(390, 844),
    double textScale = 1,
    bool animations = false,
  }) async {
    final provider = await startApp(
      tester,
      tasks: tasks,
      size: size,
      textScale: textScale,
      animations: animations,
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

  Future<void> scrollTo(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text, skipOffstage: false));
    await tester.pumpAndSettle();
  }

  Future<void> tapKey(WidgetTester tester, String label) async {
    await scrollTo(tester, label);
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  Future<void> tapButton(WidgetTester tester, String tooltip) async {
    await tester.ensureVisible(find.byTooltip(tooltip));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(tooltip));
    await tester.pumpAndSettle();
  }

  // A text field, by the words that it shows while it is empty.
  Finder field(String hint) => find.byWidgetPredicate(
    (widget) => widget is TextField && widget.decoration?.hintText == hint,
  );

  // Types in the field that has the cursor.
  Future<void> type(WidgetTester tester, String text, {int? cursor}) async {
    tester.testTextInput.updateEditingValue(
      TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: cursor ?? text.length),
      ),
    );
    await tester.pumpAndSettle();
  }

  String textIn(WidgetTester tester, String hint) =>
      tester.widget<TextField>(field(hint)).controller!.text;

  Future<void> addTask(
    WidgetTester tester,
    String title, {
    String note = '',
    bool hasDate = true,
  }) async {
    await tester.tap(find.byTooltip('Add task'));
    await tester.pumpAndSettle();
    if (!hasDate) {
      await tester.tap(find.bySemanticsLabel('No date'));
      await tester.pumpAndSettle();
    }
    await tester.enterText(field('Note'), note);
    await tester.enterText(field('Title'), title);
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

  // Back in the app, after a question or the settings of the phone.
  Future<void> comeBack(WidgetTester tester) async {
    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
  }

  const releases = 'https://github.com/Kortzyy/TaskManager/releases';

  // What GitHub says about the last release. The files come with their size.
  http.Response release(
    String tag, {
    Map<String, int> files = const {'ToDos.apk': 33375320},
  }) => http.Response(
    jsonEncode({
      'tag_name': tag,
      'html_url': '$releases/tag/$tag',
      'assets': [
        for (final MapEntry(key: name, value: size) in files.entries)
          {
            'name': name,
            'browser_download_url': '$releases/download/$tag/$name',
            'size': size,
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
    await scrollTo(tester, 'Check for updates');
    await tapWithAnswer(tester, find.text('Check for updates'), answer);
    await tester.pumpAndSettle();
  }

  testWidgets('dragging across "Someday" opens the app', (tester) async {
    await startApp(tester, animations: true);
    final felt = recordHaptics(tester);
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

    // The logo has moved to the upper left, next to the title of the page.
    final logo = tester.getRect(find.byType(AppLogo));
    final title = tester.getRect(find.text('Today').first);
    expect(logo.left, 24);
    expect(logo.right, lessThan(title.left));
    expect(logo.center.dy, moreOrLessEquals(title.center.dy, epsilon: 4));
  });

  testWidgets('every tab has the logo and the bell in the same place', (
    tester,
  ) async {
    // The More tab has the logo a second time, further down.
    (Rect, Rect) places() => (
      tester.getRect(find.byType(AppLogo).first),
      tester.getRect(find.byTooltip('Notifications')),
    );
    for (final textScale in [1.0, 1.6]) {
      await openApp(tester, textScale: textScale);
      final onToday = places();
      for (final tab in ['Week', 'All', 'More']) {
        await openTab(tester, tab);
        expect(places(), onToday, reason: '$tab at $textScale');
      }
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('adds a task and shows it on every tab', (tester) async {
    final provider = await openApp(tester);
    expect(find.text('Nothing yet'), findsOneWidget);

    await addTask(tester, 'Groceries', note: 'Milk\nEggs');

    final task = provider.tasks.single;
    expect((task.title, task.note), ('Groceries', 'Milk\nEggs'));
    expect(find.text('0 of 1 done'), findsOneWidget);
    for (final tab in ['Today', 'All', 'Week']) {
      await openTab(tester, tab);
      expect(find.text('Groceries'), findsOneWidget, reason: tab);
      expect(find.text('Milk\nEggs'), findsOneWidget, reason: tab);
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

    expect(find.text('Give the task a title first'), findsOneWidget);
    expect(tester.testTextInput.isVisible, isTrue);
    expect(provider.tasks, isEmpty);
    expect(felt.last, 'errorNotification');
  });

  testWidgets('Enter goes on in the note instead of saving the task', (
    tester,
  ) async {
    final provider = await openApp(tester);
    await tester.tap(find.byTooltip('Add task'));
    await tester.pumpAndSettle();

    // This is what gives the keyboard an Enter key instead of a check mark.
    void expectEnterKey() {
      final keyboard = tester.testTextInput.setClientArgs!;
      expect(keyboard['inputAction'], 'TextInputAction.newline');
      expect(
        keyboard['inputType'],
        containsPair('name', 'TextInputType.multiline'),
      );
    }

    expectEnterKey();
    await type(tester, 'Groceries ');
    await type(tester, 'Groceries \n');
    expect(textIn(tester, 'Title'), 'Groceries ');

    // Now the cursor is in the note, where Enter starts a new line. Keyboards
    // leave spaces behind words, and the last line can be empty.
    expectEnterKey();
    await type(tester, 'Milk  \n\nEggs\n');
    await tester.testTextInput.receiveAction(TextInputAction.newline);
    await tester.pumpAndSettle();
    expect(textIn(tester, 'Note'), 'Milk  \n\nEggs\n');
    expect(tester.testTextInput.isVisible, isTrue);

    // In the middle of the title, it doesn't split the title.
    await tester.showKeyboard(field('Title'));
    await type(tester, 'Groceries ', cursor: 4);
    await type(tester, 'Groc\neries ', cursor: 5);
    expect(textIn(tester, 'Title'), 'Groceries ');
    expect(provider.tasks, isEmpty);

    await tester.tap(find.text('Save task'));
    await tester.pumpAndSettle();
    final task = provider.tasks.single;
    expect((task.title, task.note), ('Groceries', 'Milk\n\nEggs'));
  });

  testWidgets('of pasted lines, the first one is the title', (tester) async {
    final provider = await openApp(tester);
    await tester.tap(find.byTooltip('Add task'));
    await tester.pumpAndSettle();
    await tester.enterText(field('Note'), 'By Friday');
    await tester.enterText(field('Title'), 'Groceries\n\nMilk\nEggs\n');
    await tester.tap(find.text('Save task'));
    await tester.pumpAndSettle();
    final task = provider.tasks.single;
    expect((task.title, task.note), ('Groceries', 'Milk\nEggs\nBy Friday'));
  });

  // On its side, a phone has no room for both the words and the save key.
  for (final (name, size, keyboard, keyStays) in [
    ('a phone', const Size(360, 800), 300.0, true),
    ('a small phone', const Size(320, 568), 216.0, true),
    ('a phone on its side', const Size(800, 360), 190.0, false),
  ]) {
    testWidgets('a long task can be typed and saved on $name', (tester) async {
      final provider = await openApp(tester, size: size);
      await tester.tap(find.byTooltip('Add task'));
      await tester.pumpAndSettle();
      tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
      final lines = [for (var i = 1; i <= 24; i++) 'Line $i'];
      await tester.enterText(field('Title'), 'A long list');
      await tester.enterText(field('Note'), lines.join('\n'));
      await tester.pumpAndSettle();

      final save = find.widgetWithText(KeyButton, 'Save task');
      final keyboardTop = size.height - keyboard;
      if (keyStays) {
        expect(tester.getRect(save).bottom, lessThan(keyboardTop));
      }

      // The line that you are typing is in view, and so is the one above it.
      final note = tester
          .state<EditableTextState>(
            find.descendant(
              of: field('Note'),
              matching: find.byType(EditableText),
            ),
          )
          .renderEditable;
      final cursor = note.getLocalRectForCaret(note.selection!.extent);
      final top = note.localToGlobal(cursor.topLeft).dy;
      expect(top, greaterThan(cursor.height));
      // The page fades out just above the key.
      final end = keyStays ? tester.getRect(save).top - 24 : keyboardTop;
      expect(top + cursor.height, lessThan(end));
      expect(note.size.height, greaterThan(24 * 20));

      await tester.ensureVisible(save);
      await tester.pumpAndSettle();
      await tester.tap(save);
      await tester.pumpAndSettle();
      expect(provider.tasks.single.note, lines.join('\n'));
    });
  }

  testWidgets('a long note is complete in the lists', (tester) async {
    final provider = await openApp(tester);
    final today = DateUtils.dateOnly(DateTime.now());
    final lines = [for (var i = 1; i <= 9; i++) 'Line $i'];
    provider.addTask('A long list', note: lines.join('\n'), date: today);
    await tester.pumpAndSettle();
    // The card in front has room for the start of it.
    expect(inFront('A long list'), findsOneWidget);
    expect(inFront('${lines.take(4).join('\n')}…'), findsOneWidget);

    void expectAllLines() {
      final text = find.descendant(
        of: find.text(lines.join('\n')),
        matching: find.byType(RichText),
      );
      final paragraph = tester.renderObject<RenderParagraph>(text);
      expect(paragraph.didExceedMaxLines, isFalse);
    }

    await openTab(tester, 'Week');
    expectAllLines();
    await tester.tap(find.byTooltip('Notifications'));
    await tester.pumpAndSettle();
    expectAllLines();
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    await openTab(tester, 'All');
    expectAllLines();
  });

  testWidgets('words are not split, and dates keep clear of the buttons', (
    tester,
  ) async {
    final today = DateUtils.dateOnly(DateTime.now());
    // The words of a text, without the ones that go on in the next line.
    int splitWords(String text) {
      final paragraph = tester.renderObject<RenderParagraph>(
        find.descendant(of: find.text(text), matching: find.byType(RichText)),
      );
      return RegExp(r'\S+').allMatches(text).where((word) {
        final boxes = paragraph.getBoxesForSelection(
          TextSelection(baseOffset: word.start, extentOffset: word.end),
        );
        return {for (final box in boxes) box.top.round()}.length > 1;
      }).length;
    }

    for (final (width, scale, isBeside) in [
      (360.0, 0.9, true),
      (360.0, 1.3, true),
      (320.0, 1.0, true),
      (320.0, 1.6, false),
    ]) {
      await tester.pumpWidget(const SizedBox());
      await openApp(
        tester,
        size: Size(width, 800),
        textScale: scale,
        tasks: [
          Task(
            id: 0,
            title: 'Groceries',
            date: addDays(today, 1),
            time: const TimeOfDay(hour: 22, minute: 30),
            isReminderSeen: true,
          ),
          Task(id: 1, title: 'Later', date: addDays(today, 9)),
        ],
      );
      final reason = '$width wide, with text of size $scale';
      expect(splitWords('Groceries'), 0, reason: reason);

      await openTab(tester, 'All');
      final later = relativeDay(addDays(today, 9), today);
      expect(splitWords(later.replaceAll(' ', '\u00A0')), 0, reason: reason);
      const caption = 'Tomorrow at\u00A010:30\u00A0PM';
      expect(splitWords(caption), 0, reason: reason);
      // Without room for it next to the buttons, it goes above them.
      final words = tester.getRect(find.text(caption));
      final buttons = tester.getRect(find.byTooltip('Pin "Groceries"'));
      expect(words.overlaps(buttons), isFalse, reason: reason);
      expect(words.bottom > buttons.top, isBeside, reason: reason);
    }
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

  testWidgets('the All tab starts with what is left to do', (tester) async {
    await openApp(
      tester,
      tasks: [for (var i = 1; i <= 7; i++) Task(id: i, title: 'Task $i')],
    );
    final done = find.textContaining('Done  ');
    await openTab(tester, 'All');
    await tester.tap(done);
    await tester.pumpAndSettle();
    expect(find.text('Finished tasks will show up here.'), findsOneWidget);

    await openTab(tester, 'Today');
    await tester.tap(find.text('See 3 more'));
    await tester.pumpAndSettle();
    expect(find.text('Task 5'), findsOneWidget);

    // A new task is there too, whichever side was open.
    await tester.tap(done);
    await tester.pumpAndSettle();
    await addTask(tester, 'Read a book');
    expect(find.text('Read a book'), findsOneWidget);
  });

  testWidgets('Undo does not get in the way of a new task', (tester) async {
    final provider = await openApp(tester);
    provider
      ..addTask('First')
      ..addTask('Second');
    await openTab(tester, 'All');
    await tester.tap(find.byTooltip('Delete "First"'));
    await tester.pumpAndSettle();
    expect(find.text('Undo'), findsOneWidget);

    await addTask(tester, 'Third');
    expect(provider.tasks.map((t) => t.title), ['Second', 'Third']);
  });

  testWidgets('asks before it throws away what you have typed', (tester) async {
    final provider = await openApp(tester);
    Future<void> goBack() async {
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
    }

    // Without any words, there is nothing to ask.
    await tester.tap(find.byTooltip('Add task'));
    await tester.pumpAndSettle();
    await tester.enterText(field('Title'), ' ');
    await goBack();
    expect(find.text('New task'), findsNothing);

    await tester.tap(find.byTooltip('Add task'));
    await tester.pumpAndSettle();
    await tester.enterText(field('Note'), 'Milk');
    await tester.pumpAndSettle();
    await goBack();
    expect(find.text('Discard this task?'), findsOneWidget);
    await tester.tap(find.text('Keep editing'));
    await tester.pumpAndSettle();
    expect(textIn(tester, 'Note'), 'Milk');
    await tester.enterText(field('Title'), 'Groceries');
    await tester.tap(find.text('Save task'));
    await tester.pumpAndSettle();
    expect(provider.tasks.single.note, 'Milk');

    // The same goes for the changes to a task, such as another day.
    final edit = find.byTooltip('Edit "Groceries"');
    await tester.tap(edit);
    await tester.pumpAndSettle();
    await goBack();
    await tester.tap(edit);
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Tomorrow'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Discard your changes?'), findsOneWidget);
    // Going back once more only closes the question.
    await goBack();
    expect(find.text('Edit task'), findsOneWidget);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(find.text('Edit task'), findsNothing);
    expect(provider.tasks.single.date, DateUtils.dateOnly(DateTime.now()));
  });

  testWidgets('a day that is many years ahead can be changed', (tester) async {
    final year = DateTime.now().year + 7;
    final provider = await openApp(
      tester,
      tasks: [Task(id: 1, title: 'Passport', date: DateTime(year, 5, 10))],
    );
    await tester.tap(find.byTooltip('Edit "Passport"'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel(RegExp('pick another date')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('20'));
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();
    expect(provider.tasks.single.date, DateTime(year, 5, 20));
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
    await tester.tap(find.byTooltip('Back to today'));
    await tester.pumpAndSettle();
    expect(find.text('This week'), findsOneWidget);
    expect(find.text('Dentist'), findsNothing);
  });

  testWidgets('the title of the Week tab makes room for the way back', (
    tester,
  ) async {
    await openApp(tester, size: const Size(360, 800), animations: true);
    await openTab(tester, 'Week');
    Rect title() => tester.getRect(find.text('This week'));
    final logo = tester.getRect(find.byType(AppLogo));
    final start = title();

    // Taps something, and looks at the title until everything has come to rest.
    Future<void> tapAndWatch(Finder target) async {
      await tester.tap(target);
      for (var i = 0; i < 60; i++) {
        final before = title().width;
        await tester.pump(const Duration(milliseconds: 16));
        expect(title().width, moreOrLessEquals(before, epsilon: 8));
        expect(tester.getRect(find.byType(AppLogo)), logo);
      }
      await tester.pumpAndSettle();
    }

    final today = DateTime.now().weekday;
    final backToToday = find.byTooltip('Back to today');
    expect(backToToday, findsNothing);
    await tapAndWatch(find.text(today == DateTime.sunday ? 'Mon' : 'Sun'));
    expect(title().width, lessThan(start.width));
    expect(title().right, lessThan(tester.getRect(backToToday).left));

    await tapAndWatch(backToToday);
    expect(title(), start);
    expect(backToToday, findsNothing);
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
    await tester.enterText(field('Title'), 'Dentist');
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
      final phone = FakePhone(tester)..canNotify = false;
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
        )
        ..addTask(
          'A list',
          note: 'with\na\nfew\nshort\nlines, and a long one after them',
          steps: const [
            (text: 'A step with enough words for more lines', isDone: true),
            (text: 'Uncharacteristically long words', isDone: false),
          ],
          date: today,
        )
        ..setPinned(2, isPinned: true);
      await tester.pumpAndSettle();
      await openTab(tester, 'All');
      final edit = find.byTooltip('Edit "A list"');
      await tester.ensureVisible(edit);
      await tester.pumpAndSettle();
      await tester.tap(edit);
      await tester.pumpAndSettle();
      expect(find.text('Save changes'), findsOneWidget);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      await openTab(tester, 'More');
      await tapKey(tester, 'Save a backup');
      await tapKey(tester, 'Restore a backup');
      expect(find.text('Replace your tasks?'), findsOneWidget);
      await tapKey(tester, 'Cancel');
      await checkForUpdates(tester, (_) async => release('v99.0.0'));
      expect(find.text('Update to version 99.0.0'), findsOneWidget);
      await openTab(tester, 'Week');
      await tester.tap(find.byTooltip('Notifications'));
      await tester.pumpAndSettle();
      expect(find.text('Notifications are off'), findsOneWidget);
      phone
        ..canNotify = true
        ..wasStopped = true
        ..maker = 'realme';
      await comeBack(tester);
      expect(find.text('Your phone stopped ToDos'), findsOneWidget);
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      // Other weeks can have a longer title and more buttons.
      for (var i = 0; i < 6; i++) {
        await tester.tap(find.byTooltip('Next week'));
        await tester.pumpAndSettle();
      }
      await openTab(tester, 'Today');
      await tester.tap(find.byTooltip('Add task'));
      await tester.pumpAndSettle();
      expect(find.text('Save task'), findsOneWidget);
      tester.view.viewInsets = FakeViewPadding(bottom: size.height * 0.45);
      await tester.pumpAndSettle();
      expect(find.text('Save task'), findsOneWidget);
    });
  }

  testWidgets('without an update file, the browser gets the newer version', (
    tester,
  ) async {
    final phone = FakePhone(tester);
    await openApp(tester, size: const Size(360, 800), animations: true);
    final felt = recordHaptics(tester);
    await openTab(tester, 'More');
    expect(find.text('By Kortzyy'), findsOneWidget);
    expect(find.text('Version $appVersion'), findsOneWidget);

    late Uri asked;
    await checkForUpdates(tester, (request) async {
      asked = request.url;
      return release('v99.0.0');
    });
    expect(
      '$asked',
      '${releases.replaceFirst('github.com', 'api.github.com/repos')}/latest',
    );
    expect(find.text('Check for updates'), findsNothing);
    expect(felt.last, 'successNotification');
    expect(phone.openedLinks, isEmpty);

    final update = find.text('Update to version 99.0.0');
    expect(tester.getSize(update).height, lessThan(30), reason: 'one line');
    await tester.tap(update);
    await tester.pumpAndSettle();
    expect(phone.openedLinks, ['$releases/download/v99.0.0/ToDos.apk']);
    expect(
      find.text('Open the downloaded file to install it.'),
      findsOneWidget,
    );
  });

  // Two versions of an app. Not much of the second one is new.
  final random = math.Random(1);
  Uint8List someBytes(int count) =>
      Uint8List.fromList([for (var i = 0; i < count; i++) random.nextInt(256)]);
  final oldApp = someBytes(300000);
  final newApp = Uint8List.fromList([
    ...oldApp.sublist(0, 90000),
    ...someBytes(120000),
    ...oldApp.sublist(100000),
  ]);
  final smallUpdate = makeUpdate(oldApp, newApp);
  final wholeApp = makeUpdate(Uint8List(0), newApp);

  http.StreamedResponse download(Uint8List file) => http.StreamedResponse(
    Stream.fromIterable([
      for (var i = 0; i < file.length; i += 10000)
        file.sublist(i, math.min(i + 10000, file.length)),
    ]),
    200,
  );

  // A release with these files. Every download can get another answer.
  MockClient server(
    Map<String, Uint8List> files, {
    http.StreamedResponse Function(Uint8List file)? answer,
  }) => MockClient.streaming((request, _) async {
    final path = request.url.path;
    if (!path.endsWith('/latest')) {
      return (answer ?? download)(files[path.split('/').last]!);
    }
    final sizes = files.map((name, file) => MapEntry(name, file.length));
    final body = release('v99.0.0', files: {'ToDos.apk': 1, ...sizes});
    return http.StreamedResponse(Stream.value(body.bodyBytes), 200);
  });

  // Files need real time to get on the phone, which a test only has in between.
  Future<void> waitFor(WidgetTester tester, Finder target) async {
    final waiting = Stopwatch()..start();
    while (target.evaluate().isEmpty && waiting.elapsed.inSeconds < 20) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump();
    }
    expect(target, findsOneWidget);
    await tester.pumpAndSettle();
  }

  // An app that GitHub has built, with the More tab open.
  Future<FakePhone> openInstalledApp(WidgetTester tester) async {
    final phone = FakePhone(tester)..installApp(oldApp);
    isFromGitHub = true;
    addTearDown(() => isFromGitHub = false);
    await openApp(tester, size: const Size(360, 800), animations: true);
    await comeBack(tester);
    await openTab(tester, 'More');
    await scrollTo(tester, 'Check for updates');
    return phone;
  }

  final updateKey = find.text('Update to version 99.0.0');
  final installKey = find.text('Install version 99.0.0');
  const smallOffer = 'Only what has changed: 0.1\u00A0MB.';
  const wholeOffer = 'The whole app this time: 0.4\u00A0MB.';

  testWidgets('the app updates itself with only what has changed', (
    tester,
  ) async {
    final phone = await openInstalledApp(tester);
    final felt = recordHaptics(tester);
    await http.runWithClient(
      () async {
        await tester.tap(find.text('Check for updates'));
        await waitFor(tester, updateKey);
        expect(find.text(smallOffer), findsOneWidget);
        // Nothing moves while the line with the progress is there.
        final place = tester.getRect(find.byType(UpdateKey));

        await tester.tap(updateKey);
        await tester.pump();
        expect(find.text('Updating…'), findsOneWidget);
        expect(find.text('0.0 of 0.1\u00A0MB'), findsOneWidget);
        expect(tester.getRect(find.byType(UpdateKey)), place);
        // One more tap doesn't start it again.
        await tester.tap(find.text('Updating…'));
        await waitFor(tester, installKey);
      },
      () =>
          server({updateFrom(appVersion): smallUpdate, wholeUpdate: wholeApp}),
    );
    // The phone asks right away if it may install the new version.
    final apk = File(phone.installed.single);
    expect(apk.readAsBytesSync(), newApp);
    expect(phone.updateFolder.listSync(), hasLength(1));
    expect(felt.last, 'successNotification');
    expect(phone.openedLinks, isEmpty);

    // After a no, the key can ask again without another download.
    await tester.tap(installKey);
    await tester.pumpAndSettle();
    expect(phone.installed, [apk.path, apk.path]);
  });

  testWidgets('takes the whole app when the small update does not fit', (
    tester,
  ) async {
    final phone = await openInstalledApp(tester);
    phone.installedApk.writeAsBytesSync(someBytes(300000));
    await http.runWithClient(
      () async {
        await tester.tap(find.text('Check for updates'));
        await waitFor(tester, find.text(smallOffer));
        await tester.tap(updateKey);
        // It says how much that is, and waits for another tap.
        await waitFor(tester, find.text(wholeOffer));
        expect(phone.installed, isEmpty);
        await tester.tap(updateKey);
        await waitFor(tester, installKey);
      },
      () =>
          server({updateFrom(appVersion): smallUpdate, wholeUpdate: wholeApp}),
    );
    expect(File(phone.installed.single).readAsBytesSync(), newApp);
  });

  testWidgets('an app from a computer starts with the whole app', (
    tester,
  ) async {
    final phone = await openInstalledApp(tester);
    isFromGitHub = false;
    await http.runWithClient(
      () async {
        await tester.tap(find.text('Check for updates'));
        await waitFor(tester, find.text(wholeOffer));
        // While you are in another app, the phone can't ask anything.
        await tester.tap(updateKey);
        await tester.pump();
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        await waitFor(tester, installKey);
        expect(find.text('It is ready to install.'), findsOneWidget);
        expect(phone.installed, isEmpty);
      },
      () =>
          server({updateFrom(appVersion): smallUpdate, wholeUpdate: wholeApp}),
    );

    // Android can close the app when you allow it to install others. Then the
    // new version is still there.
    await tester.pumpWidget(const SizedBox());
    await openApp(tester);
    await openTab(tester, 'More');
    await scrollTo(tester, 'Check for updates');
    await http.runWithClient(() async {
      await tester.tap(find.text('Check for updates'));
      await waitFor(tester, installKey);
    }, () => server({wholeUpdate: wholeApp}));
    await tester.tap(installKey);
    await tester.pumpAndSettle();
    expect(File(phone.installed.single).readAsBytesSync(), newApp);

    // Without a way to install it, the browser is left.
    phone.canInstall = false;
    await tester.tap(installKey);
    await tester.pumpAndSettle();
    await tester.tap(updateKey);
    await tester.pumpAndSettle();
    expect(phone.openedLinks, ['$releases/download/v99.0.0/ToDos.apk']);
  });

  testWidgets('an update can be tried again after a bad connection', (
    tester,
  ) async {
    final phone = await openInstalledApp(tester);
    // What happens to one download after the other.
    final answers = <http.StreamedResponse Function(Uint8List file)>[
      (_) => throw const SocketException('No route'),
      (_) => http.StreamedResponse(const Stream.empty(), 404),
      (file) => download(file.sublist(0, 20000)),
      download,
    ];
    await http.runWithClient(
      () async {
        await tester.tap(find.text('Check for updates'));
        await waitFor(tester, updateKey);
        for (var i = 1; i <= 3; i++) {
          await tester.tap(updateKey);
          await tester.pump();
          await waitFor(
            tester,
            find.text('Check your internet and try again.'),
          );
          expect(answers, hasLength(4 - i));
          expect(phone.updateFolder.listSync(), isEmpty);
        }
        await tester.tap(updateKey);
        await waitFor(tester, installKey);
      },
      () => server({
        wholeUpdate: wholeApp,
      }, answer: (file) => answers.removeAt(0)(file)),
    );
    expect(File(phone.installed.single).readAsBytesSync(), newApp);
  });

  testWidgets('says so when the app is up to date', (tester) async {
    await openApp(tester);
    await openTab(tester, 'More');
    for (final answer in [
      release('v$appVersion'),
      release('v1.0.0'),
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
    await openTab(tester, 'More');
    await checkForUpdates(
      tester,
      (_) async => throw const SocketException('No route'),
    );
    expect(find.text('Check your internet and try again.'), findsOneWidget);
    expect(felt.last, 'errorNotification');

    // The second try gets no answer at all, and one more tap doesn't ask again.
    var asked = 0;
    Future<http.Response> neverAnswer(http.Request request) {
      asked++;
      return Completer<http.Response>().future;
    }

    await checkForUpdates(tester, neverAnswer);
    expect(find.text('Check your internet and try again.'), findsNothing);
    await tapWithAnswer(tester, find.text('Checking…'), neverAnswer);
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    expect(asked, 1);
    expect(find.text('Check your internet and try again.'), findsOneWidget);

    await checkForUpdates(tester, (_) async => release('v99.0.0'));
    expect(find.text('Update to version 99.0.0'), findsOneWidget);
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
      final phone = FakePhone(tester);
      await openApp(tester);
      await openTab(tester, 'More');
      await checkForUpdates(tester, (_) async => answer);
      expect(find.text("Couldn't check right now."), findsOneWidget);
      await tester.tap(find.text('Open the download page'));
      await tester.pumpAndSettle();
      expect(phone.openedLinks, ['$releases/latest'], reason: answer.body);
      // After that, the app can ask again.
      expect(find.text('Check for updates'), findsOneWidget);
    }
  });

  testWidgets('copies the link on a phone without a browser', (tester) async {
    FakePhone(tester).hasBrowser = false;
    await openApp(tester);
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
    await openTab(tester, 'More');
    // Without exactly one APK, the page of the release shows what there is.
    await checkForUpdates(
      tester,
      (_) async => release('v99.0.0', files: const {}),
    );
    await tester.tap(find.text('Update to version 99.0.0'));
    await tester.pumpAndSettle();
    expect(copied, '$releases/tag/v99.0.0');
    expect(find.text('Link copied. Paste it in your browser.'), findsOneWidget);
  });

  testWidgets('the light mode is kept on the phone', (tester) async {
    final phone = FakePhone(tester);
    await openApp(tester, animations: true);
    Brightness page() => Theme.of(tester.element(find.byType(Dock))).brightness;
    expect(page(), Brightness.dark);
    expect((await SettingsProvider.load()).isLight, isFalse);

    await openTab(tester, 'More');
    // There is nothing to add here.
    expect(find.byTooltip('Add task'), findsNothing);
    final light = find.bySemanticsLabel('Light mode');
    expect(tester.getSemantics(light), isSemantics(isToggled: false));
    await tester.tap(light);
    await tester.pumpAndSettle();
    expect(tester.getSemantics(light), isSemantics(isToggled: true));
    expect(page(), Brightness.light);
    // The icons of the phone in the status bar stay readable.
    expect(SystemChrome.latestStyle?.statusBarIconBrightness, Brightness.dark);
    expect((await SettingsProvider.load()).isLight, isTrue);

    await tester.tap(light);
    await tester.pumpAndSettle();
    expect(page(), Brightness.dark);
    expect(phone.texts['look'], 'dark');
  });

  final today = DateUtils.dateOnly(DateTime.now());
  const midnight = TimeOfDay(hour: 0, minute: 0);

  // The reminder of the first task has come at midnight, whatever time it is
  // now. The other reminders are still to come.
  final dueTomorrow = Task(
    id: 7,
    title: 'Due tomorrow',
    date: addDays(today, 1),
    time: midnight,
  );
  final dueLater = Task(id: 8, title: 'Due later', date: addDays(today, 5));

  // Spaces that keep the time on one line.
  final dueAtMidnight =
      'Due tomorrow ${'at 12:00 AM'.replaceAll(' ', '\u00A0')}';

  testWidgets('the bell shows what is due within a day', (tester) async {
    final phone = FakePhone(tester);
    final provider = await openApp(tester, tasks: [dueLater, dueTomorrow]);
    // A task that you add on the day before is on the page, but isn't new.
    provider.addTask('Just added', date: addDays(today, 1), time: midnight);
    await tester.pumpAndSettle();
    expect(phone.reminders, ['Due later', 'Due tomorrow', 'Just added']);

    for (final tab in ['Today', 'Week', 'All', 'More']) {
      await openTab(tester, tab);
      expect(find.bySemanticsLabel('Notifications, 1 new'), findsOneWidget);
    }
    await tester.tap(find.byTooltip('Notifications'));
    await tester.pumpAndSettle();
    expect(find.text('Due tomorrow'), findsOneWidget);
    expect(find.text('Just added'), findsOneWidget);
    expect(find.text(dueAtMidnight), findsNWidgets(2));
    expect(find.text('Due later'), findsNothing);
    expect(find.bySemanticsLabel(RegExp('^New')), findsOneWidget);
    expect(find.text('Notifications are off'), findsNothing);
    // The phone takes its notification away. The other one is still to come.
    expect(phone.reminders, ['Due later', 'Just added']);

    await tester.tap(find.bySemanticsLabel('Mark "Due tomorrow" as done'));
    await tester.pumpAndSettle();
    expect(find.text('Due tomorrow'), findsNothing);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.text('Due tomorrow'), findsOneWidget);

    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Notifications'), findsOneWidget);
    await tester.tap(find.byTooltip('Notifications'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel(RegExp('^New')), findsNothing);
  });

  testWidgets('a tap on a reminder opens the notifications', (tester) async {
    final phone = FakePhone(tester);
    await startApp(
      tester,
      tasks: [dueTomorrow],
      firstPage: AppPage.notifications,
    );
    await tester.pumpAndSettle();
    expect(find.text('Someday', skipOffstage: false), findsNothing);
    expect(find.text(dueAtMidnight), findsOneWidget);

    // One more tap doesn't open them twice.
    await phone.tapReminder();
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Today').last, findsOneWidget);
    expect(find.text(dueAtMidnight), findsNothing);

    // They also open on top of another page.
    await tester.tap(find.byTooltip('Add task'));
    await tester.pumpAndSettle();
    await phone.tapReminder();
    expect(find.text(dueAtMidnight), findsOneWidget);
  });

  testWidgets('a snoozed reminder is new when it comes back', (tester) async {
    final now = DateTime.now();
    Task snoozed(int id, {required int minutes}) => Task(
      id: id,
      title: 'Task $id',
      date: addDays(today, 1),
      time: midnight,
      snoozedTo: now.add(Duration(minutes: minutes)),
    );
    final waiting = snoozed(1, minutes: 30);
    final provider = await openApp(
      tester,
      tasks: [waiting, snoozed(2, minutes: -5)],
    );
    await tester.tap(find.bySemanticsLabel('Notifications, 1 new'));
    await tester.pumpAndSettle();
    final time = TimeOfDay.fromDateTime(waiting.snoozedTo!);
    final label = time.format(tester.element(find.text('Task 1')));
    expect(
      find.text(
        '$dueAtMidnight\nSnoozed until ${label.replaceAll(' ', '\u00A0')}',
      ),
      findsOneWidget,
    );
    expect(find.text(dueAtMidnight), findsOneWidget);
    expect(
      [for (final task in provider.tasks) task.isReminderSeen],
      [false, true],
    );
  });

  testWidgets('the key on the widget opens a new task for today', (
    tester,
  ) async {
    final phone = FakePhone(tester);
    final provider = await startApp(tester, firstPage: AppPage.newTask);
    await tester.pumpAndSettle();
    expect(find.text('New task'), findsOneWidget);
    await tester.enterText(field('Title'), 'Buy milk');

    // One more tap keeps what you have written.
    await phone.tapAddOnWidget();
    expect(find.text('Buy milk'), findsOneWidget);
    await tester.tap(find.text('Save task'));
    await tester.pumpAndSettle();
    expect(find.text('New task'), findsNothing);
    expect(find.text('Start today', skipOffstage: false), findsNothing);
    expect(provider.tasks.single.title, 'Buy milk');

    // The day that is open on the Week tab doesn't matter, and neither does the
    // page on top of it.
    await openTab(tester, 'Week');
    await tester.tap(find.byTooltip('Next week'));
    await tester.pumpAndSettle();
    await openTab(tester, 'More');
    await tester.tap(find.byTooltip('Notifications'));
    await tester.pumpAndSettle();
    await phone.tapAddOnWidget();
    await tester.enterText(field('Title'), 'Bake a cake');
    await tester.tap(find.text('Save task'));
    await tester.pumpAndSettle();
    expect([for (final task in provider.tasks) task.date], [today, today]);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.text('0 of 2 done'), findsOneWidget);
  });

  testWidgets('the key on the widget also works on the welcome page', (
    tester,
  ) async {
    final phone = FakePhone(tester);
    final provider = await startApp(tester);
    await phone.tapAddOnWidget();
    await tester.enterText(field('Title'), 'Buy milk');
    await tester.tap(find.text('Save task'));
    await tester.pumpAndSettle();
    expect(provider.tasks.single.date, today);
    expect(find.text('Start today'), findsOneWidget);
  });

  testWidgets('the app knows what you finish on the widget', (tester) async {
    final phone = FakePhone(tester);
    final provider = await TaskProvider.load();
    provider
      ..addTask('Water the plants', date: today, repeat: Repeat.daily)
      ..addTask('Buy milk')
      ..deleteTask(1);
    final plants = provider.tasks.single;
    var changes = 0;
    provider.addListener(() => changes++);

    final next = plants.next!.copyWith(id: 1);
    await phone.changeTasks([plants.finished(), next]);
    expect(changes, 1);
    expect([for (final task in provider.tasks) task.isDone], [true, false]);
    provider.addTask('Bake a cake');
    expect([for (final task in provider.tasks) task.id], [0, 1, 2]);
    expect(jsonDecode(phone.texts['tasks']!), hasLength(3));
  });

  testWidgets('the widget has the colors of the app', (tester) async {
    final phone = FakePhone(tester);
    await openApp(tester);
    await openTab(tester, 'More');
    await tester.tap(find.text('Light mode'));
    await tester.pumpAndSettle();
    expect(phone.widgetLook, 'light');
    await tester.tap(find.text('Light mode'));
    await tester.pumpAndSettle();
    expect(phone.widgetLook, 'dark');
  });

  testWidgets('asks for notifications when there is something to remind of', (
    tester,
  ) async {
    final phone = FakePhone(tester)..canNotify = false;
    await openApp(tester);
    await addTask(tester, 'Without a date', hasDate: false);
    expect(phone.questions, isEmpty);

    await openTab(tester, 'Week');
    await tester.tap(find.byTooltip('Next week'));
    await tester.pumpAndSettle();
    await addTask(tester, 'Next week');
    await addTask(tester, 'Next week too');
    expect(phone.questions, [false]);
    expect(phone.reminders, ['Next week', 'Next week too']);

    // The page behind the bell can ask again, or open the settings.
    await tester.tap(find.byTooltip('Notifications'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Turn on'));
    expect(phone.questions, [false, true]);
    phone.canNotify = true;
    await comeBack(tester);
    expect(find.text('Notifications are off'), findsNothing);
  });

  testWidgets('asks to remind you while the app is closed', (tester) async {
    final phone = FakePhone(tester)
      ..canBeHeldBack = true
      ..canGetLost = true;
    await openApp(tester);
    await openTab(tester, 'Week');
    await tester.tap(find.byTooltip('Next week'));
    await tester.pumpAndSettle();
    // One question at a time, and each of them only once.
    await addTask(tester, 'First');
    expect((phone.questions.length, phone.backgroundQuestions), (1, 0));
    await addTask(tester, 'Second');
    await addTask(tester, 'Third');
    expect((phone.questions.length, phone.backgroundQuestions), (1, 1));

    // The page behind the bell helps with one thing after the other.
    expect(
      find.bySemanticsLabel('Notifications, your phone can block them'),
      findsOneWidget,
    );
    expect(find.text('!'), findsOneWidget);
    await tester.tap(find.byTooltip('Notifications'));
    await tester.pumpAndSettle();
    expect(find.text('Reminders can get lost'), findsOneWidget);
    expect(find.text('Reminders can come late'), findsNothing);
    await tester.tap(find.text('Open settings'));
    expect(phone.openedSettings, 1);
    await comeBack(tester);
    expect(find.text('Reminders can get lost'), findsNothing);

    await tester.tap(find.text('Let them through'));
    expect(phone.backgroundQuestions, 2);
    phone.canBeHeldBack = false;
    await comeBack(tester);
    expect(find.text('Reminders can come late'), findsNothing);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.text('!'), findsNothing);
  });

  testWidgets('says that the phone has stopped the app', (tester) async {
    final phone = FakePhone(tester)..maker = 'realme';
    await openApp(tester, tasks: [dueTomorrow]);
    expect(find.bySemanticsLabel('Notifications, 1 new'), findsOneWidget);

    // It stops the app, and shows the reminder only when you open it again.
    phone
      ..wasStopped = true
      ..canGetLost = true;
    await comeBack(tester);
    expect(
      find.bySemanticsLabel('Notifications, 1 new, your phone can block them'),
      findsOneWidget,
    );
    expect(find.text('!'), findsNothing);
    await tester.tap(find.byTooltip('Notifications'));
    await tester.pumpAndSettle();
    expect(find.text('Your phone stopped ToDos'), findsOneWidget);
    expect(find.text('Reminders can get lost'), findsNothing);
    // The words that this brand has in its settings.
    expect(find.textContaining('Allow auto launch'), findsOneWidget);

    // You have seen the reminder, but the phone can still stop the app.
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.text('!'), findsOneWidget);
    await tester.tap(find.byTooltip('Notifications'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open settings'));
    await comeBack(tester);
    expect(find.text('Your phone stopped ToDos'), findsNothing);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.text('!'), findsNothing);
  });

  testWidgets('a saved task can be edited', (tester) async {
    final phone = FakePhone(tester)..canNotify = false;
    final provider = await openApp(
      tester,
      tasks: [
        Task(
          id: 3,
          title: 'Groceries',
          note: 'Milk',
          date: today,
          time: const TimeOfDay(hour: 18, minute: 30),
          isPinned: true,
          isReminderSeen: true,
        ),
      ],
    );
    final felt = recordHaptics(tester);

    Future<void> openPage() async {
      await tester.tap(find.byTooltip('Edit "Groceries"'));
      await tester.pumpAndSettle();
      // It shows what was saved, and the keyboard waits until you tap the words.
      expect(find.text('Edit task'), findsOneWidget);
      expect(textIn(tester, 'Title'), 'Groceries');
      expect(textIn(tester, 'Note'), 'Milk');
      expect(find.text('6:30 PM'), findsOneWidget);
      expect(tester.testTextInput.isVisible, isFalse);
    }

    // Every place that shows the task has the button. Closing the page changes
    // nothing.
    for (final place in ['Today', 'Week', 'All', 'Notifications']) {
      final isTab = place != 'Notifications';
      await tester.tap(
        isTab ? find.text(place).last : find.byTooltip('Notifications'),
      );
      await tester.pumpAndSettle();
      await openPage();
      await tester.enterText(field('Title'), 'Something else');
      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Discard'));
      await tester.pumpAndSettle();
      expect(find.text('Groceries'), findsOneWidget, reason: place);
    }
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(phone.reminders, isEmpty);

    await openTab(tester, 'Today');
    await openPage();
    await tester.enterText(field('Title'), 'Weekend groceries');
    await tester.enterText(field('Note'), 'Milk\nRice ');
    final day = addDays(today, 2);
    await tester.tap(find.bySemanticsLabel(relativeDay(day, today)));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Any time'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();

    final task = provider.tasks.single;
    expect((task.id, task.title), (3, 'Weekend groceries'));
    expect(task.note, 'Milk\nRice');
    expect((task.date, task.time), (day, null));
    expect(task.isPinned, isTrue);
    expect(inFront('Weekend groceries'), findsOneWidget);
    expect(felt.last, 'successNotification');
    // There is a new day to remind you of.
    expect(phone.reminders, ['Weekend groceries']);
    expect(phone.questions, [false]);
  });

  testWidgets('a pinned task comes first on every tab', (tester) async {
    final provider = await openApp(
      tester,
      tasks: [
        for (final (id, title) in ['One', 'Two', 'Three'].indexed)
          Task(id: id, title: title, date: today),
      ],
    );
    void expectOrder(List<String> titles) {
      final tops = [
        for (final title in titles) tester.getTopLeft(find.text(title)).dy,
      ];
      expect(tops, [...tops]..sort(), reason: '$titles');
    }

    await openTab(tester, 'All');
    expectOrder(['One', 'Two', 'Three']);
    expect(find.text('Pinned'), findsNothing);
    final felt = recordHaptics(tester);
    await tester.tap(find.byTooltip('Pin "Three"'));
    await tester.pumpAndSettle();
    expect(felt, ['lightImpact']);
    expectOrder(['Pinned', 'Three', 'One', 'Two']);
    await openTab(tester, 'Week');
    expectOrder(['Three', 'One', 'Two']);
    await openTab(tester, 'Today');
    expect(inFront('Three'), findsOneWidget);

    // Behind another card, it still shows that it is pinned.
    expect(find.bySemanticsLabel(RegExp('Pinned')), findsNothing);
    await tester.tap(find.text('One'));
    await tester.pumpAndSettle();
    expect(inFront('One'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Pinned')), findsOneWidget);
    await tester.tap(find.text('Three'));
    await tester.pumpAndSettle();

    // It has no pin while it is done, and gets it back with Undo.
    await tester.tap(find.byTooltip('Mark as done'));
    await tester.pumpAndSettle();
    expect(inFront('One'), findsOneWidget);
    await openTab(tester, 'Week');
    expect(find.byTooltip('Edit "Three"'), findsOneWidget);
    expect(find.byTooltip('Unpin "Three"'), findsNothing);
    expectOrder(['One', 'Two', 'Three']);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expectOrder(['Three', 'One', 'Two']);

    await openTab(tester, 'Today');
    await tester.tap(find.byTooltip('Unpin "Three"'));
    await tester.pumpAndSettle();
    expect(inFront('One'), findsOneWidget);
    expect(provider.tasks.any((task) => task.isPinned), isFalse);
  });

  testWidgets('Enter and pasted lines add steps to a checklist', (
    tester,
  ) async {
    final provider = await openApp(tester);
    await tester.tap(find.byTooltip('Add task'));
    await tester.pumpAndSettle();
    await tester.enterText(field('Title'), 'Groceries');
    List<String> steps() => [
      for (final step in tester.widgetList<TextField>(field('Step')))
        step.controller!.text,
    ];
    Future<void> tick(String step) async {
      final check = find.bySemanticsLabel('Mark "$step" as done');
      await tester.ensureVisible(check);
      await tester.pumpAndSettle();
      await tester.tap(check);
      await tester.pumpAndSettle();
    }

    await tapKey(tester, 'Add a checklist');
    expect(find.bySemanticsLabel('Mark "this step" as done'), findsOneWidget);
    expect(find.byTooltip('Remove this step'), findsOneWidget);
    await type(tester, 'Eggs');
    await type(tester, 'Eggs\n');
    await type(tester, 'Milk and tea');
    expect(steps(), ['Eggs', 'Milk and tea']);
    // In the middle of a step, Enter makes two of it. The cursor is at the start
    // of the second one.
    await type(tester, 'Milk \nand tea', cursor: 6);
    expect(steps(), ['Eggs', 'Milk ', 'and tea']);
    final cursor = tester.testTextInput.editingState!;
    expect((cursor['text'], cursor['selectionBase']), ('and tea', 0));
    await type(tester, 'Tea');
    await tapKey(tester, 'Add a step');
    await type(tester, 'Bread\n\n  Coffee \nCheese');
    expect(steps(), ['Eggs', 'Milk ', 'Tea', 'Bread', '  Coffee ', 'Cheese']);

    // Only one empty line at a time, and Enter in it ends the list.
    await tapKey(tester, 'Add a step');
    await tapKey(tester, 'Add a step');
    expect(steps(), hasLength(7));
    expect(tester.testTextInput.isVisible, isTrue);
    await type(tester, '\n');
    expect(steps(), hasLength(6));
    expect(tester.testTextInput.isVisible, isFalse);

    // In front of a step, Enter moves it down with its check mark.
    await tapButton(tester, 'Remove "Tea"');
    await tick('Eggs');
    await tester.showKeyboard(field('Step').first);
    await type(tester, '\nEggs', cursor: 1);
    expect(steps(), ['', 'Eggs', 'Milk ', 'Bread', '  Coffee ', 'Cheese']);
    await tapKey(tester, 'Add a step');
    await tapKey(tester, 'Save task');
    expect(provider.tasks.single.steps, const [
      (text: 'Eggs', isDone: true),
      (text: 'Milk', isDone: false),
      (text: 'Bread', isDone: false),
      (text: 'Coffee', isDone: false),
      (text: 'Cheese', isDone: false),
    ]);

    // Nothing has changed until you change something.
    await tester.tap(find.byTooltip('Edit "Groceries"'));
    await tester.pumpAndSettle();
    await tapKey(tester, 'Add a step');
    await tapButton(tester, 'Close');
    expect(find.text('Edit task'), findsNothing);
    await tester.tap(find.byTooltip('Edit "Groceries"'));
    await tester.pumpAndSettle();
    await tick('Milk');
    await tapButton(tester, 'Close');
    expect(find.text('Discard your changes?'), findsOneWidget);
  });

  testWidgets('the step that you type is above the keyboard', (tester) async {
    await openApp(tester, animations: true);
    await tester.tap(find.byTooltip('Add task'));
    await tester.pumpAndSettle();
    await tapKey(tester, 'Add a checklist');
    tester.view.viewInsets = const FakeViewPadding(bottom: 336);
    await tester.pumpAndSettle();
    for (var i = 0; i < 12; i++) {
      await type(tester, 'Step $i\n');
      final step = tester.getRect(field('Step').last);
      final key = tester.getRect(find.text('Save task'));
      expect(step.bottom, lessThan(key.top), reason: 'step $i');
      expect(step.top, greaterThan(0));
    }
  });

  testWidgets('steps can be ticked off wherever the task is', (tester) async {
    final provider = await openApp(
      tester,
      tasks: [
        Task(
          id: 1,
          title: 'Groceries',
          date: today,
          repeat: Repeat.weekly,
          steps: const [
            (text: 'Eggs', isDone: true),
            (text: 'Milk', isDone: false),
          ],
        ),
        Task(id: 2, title: 'Call', date: addDays(today, 1), isPinned: true),
      ],
    );
    final felt = recordHaptics(tester);
    List<bool> done() => [
      for (final step in provider.tasks.first.steps) step.isDone,
    ];

    // The card behind the first one only says how far you are.
    expect(find.text('1 of 2'), findsOneWidget);
    expect(find.text('Milk'), findsNothing);
    provider.setPinned(2, isPinned: false);
    await tester.pumpAndSettle();
    expect(find.text('1 of 2'), findsNothing);
    await tester.tap(find.text('Milk'));
    await tester.pumpAndSettle();
    expect(done(), [true, true]);
    expect(felt, ['selectionClick']);
    expect(
      tester.getSemantics(find.text('Milk')),
      isSemantics(label: 'Milk', isChecked: true, hasTapAction: true),
    );
    // The task itself is still open.
    expect(provider.pending, hasLength(2));

    for (final tab in ['Week', 'All']) {
      await openTab(tester, tab);
      await tester.tap(find.text('Milk'));
      await tester.pumpAndSettle();
      expect(done(), [true, tab == 'All'], reason: tab);
    }

    // The next one starts from the beginning. The finished one stays as it was.
    await tester.tap(find.bySemanticsLabel('Mark "Groceries" as done'));
    await tester.pumpAndSettle();
    expect(provider.tasks.last.date, addDays(today, 7));
    expect(provider.tasks.last.steps, const [
      (text: 'Eggs', isDone: false),
      (text: 'Milk', isDone: false),
    ]);
    await tester.tap(find.text('Done  1'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Milk'));
    await tester.pumpAndSettle();
    expect(done(), [true, true]);
  });

  testWidgets('the search looks in titles and notes', (tester) async {
    await openApp(
      tester,
      tasks: [
        const Task(id: 0, title: 'Groceries', note: 'Milk\nEggs'),
        Task(id: 1, title: 'Call the dentist', date: today),
        const Task(id: 2, title: 'Buy milk', isDone: true),
      ],
    );
    await openTab(tester, 'All');
    Future<void> search(String words) async {
      await tester.enterText(field('Search tasks'), words);
      await tester.pumpAndSettle();
    }

    await search(' MILK');
    expect(find.text('Groceries'), findsOneWidget);
    expect(find.text('Call the dentist'), findsNothing);
    // Both sides say how much they have found.
    expect(find.text('To do  1'), findsOneWidget);
    expect(find.text('Done  1'), findsOneWidget);

    // A task has to have every word, in any order.
    await search('eggs groc');
    expect(find.text('Groceries'), findsOneWidget);
    await search('eggs dentist');
    expect(find.text('Nothing found for "eggs dentist".'), findsOneWidget);

    await search('buy');
    expect(find.text('Nothing found here. Look under Done.'), findsOneWidget);
    await tester.tap(find.text('Done  1'));
    await tester.pumpAndSettle();
    expect(find.text('Buy milk'), findsOneWidget);
    await search('dentist');
    expect(find.text('Nothing found here. Look under To do.'), findsOneWidget);
    await tester.tap(find.text('To do  1'));
    await tester.pumpAndSettle();
    expect(find.text('Call the dentist'), findsOneWidget);

    await tester.tap(find.byTooltip('Clear the search'));
    await tester.pumpAndSettle();
    expect(find.text('To do  2'), findsOneWidget);
    expect(find.byTooltip('Clear the search'), findsNothing);

    // The keyboard goes away when you touch the results. A new task, or another
    // tab, ends the search.
    await search('dentist');
    expect(tester.testTextInput.isVisible, isTrue);
    await tester.tap(find.text('Call the dentist'));
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isFalse);
    expect(find.text('Groceries'), findsNothing);
    await addTask(tester, 'Read a book');
    expect(find.text('Read a book'), findsOneWidget);
    expect(find.text('Groceries'), findsOneWidget);
    await search('dentist');
    await openTab(tester, 'Week');
    await openTab(tester, 'All');
    expect(textIn(tester, 'Search tasks'), isEmpty);
    expect(find.text('To do  3'), findsOneWidget);
  });

  testWidgets('a row that moves closes here and opens there', (tester) async {
    Future<void> show(String names) => tester.pumpWidget(
      MaterialApp(
        home: SingleChildScrollView(
          child: AnimatedRows(
            rows: [
              for (final name in names.split(''))
                SizedBox(
                  key: ValueKey(name),
                  height: 50,
                  child: Text(name, semanticsLabel: name),
                ),
            ],
          ),
        ),
      ),
    );

    var before = 'ABCD';
    await show(before);
    // Up, down, and both ways between neighbors.
    for (final (after, moved) in [
      ('DABC', 'D'),
      ('ABCD', 'D'),
      ('BACD', 'B'),
      ('ABCD', 'A'),
      ('ACDB', 'B'),
    ]) {
      await show(after);
      await tester.pump(const Duration(milliseconds: 100));
      for (final name in after.split('')) {
        final count = name == moved ? 2 : 1;
        final reason = '$name in $before to $after';
        expect(find.text(name), findsNWidgets(count), reason: reason);
      }
      await tester.pumpAndSettle();
      for (final (i, name) in after.split('').indexed) {
        expect(tester.getTopLeft(find.text(name)).dy, i * 50, reason: after);
      }
      before = after;
    }
  });

  testWidgets('the tasks are still there when the app starts again', (
    tester,
  ) async {
    final phone = FakePhone(tester);
    final first = await TaskProvider.load();
    expect(first.tasks, isEmpty);
    first
      ..addTask(
        'Mag-aral 📚',
        note: 'Math\nEnglish',
        date: addDays(today, 3),
        time: midnight,
      )
      ..addTask('No date')
      ..addTask('Finished', date: today, time: midnight)
      ..finish(2)
      ..setPinned(0, isPinned: true);
    first.dispose();
    final saved = phone.texts['tasks'];

    final second = await TaskProvider.load();
    expect(phone.reminders, ['Mag-aral 📚']);
    final [task, noDate, finished] = second.tasks;
    expect((task.title, task.note), ('Mag-aral 📚', 'Math\nEnglish'));
    expect((task.isPinned, noDate.isPinned), (true, false));
    expect(task.deadline, addDays(today, 3));
    expect(task.isReminderSeen, isFalse);
    expect((noDate.date, noDate.isDone), (null, false));
    expect((finished.date, finished.isDone), (today, true));
    expect((finished.remindsOnTime, finished.isReminderSeen), (true, true));

    // A new task gets a number of its own.
    second.addTask('One more');
    expect(second.tasks.map((task) => task.id), [0, 1, 2, 3]);
    second.dispose();

    for (final (text, count) in [
      (saved!.replaceFirst('"id":0', '"id":"?"'), 2),
      ('{}', 0),
      ('[1, null]', 0),
      ('', 0),
    ]) {
      phone.texts['tasks'] = text;
      final provider = await TaskProvider.load();
      expect(provider.tasks, hasLength(count), reason: text);
      provider.dispose();
    }
  });

  // Everything about the tasks, without the numbers that the app gives them.
  List<Object?> contentOf(List<Task> tasks) =>
      jsonDecode(jsonEncode([for (final task in tasks) task.copyWith(id: 0)]))
          as List;

  testWidgets('a backup brings the tasks to another phone', (tester) async {
    final phone = FakePhone(tester);
    final tasks = [
      const Task(id: 3, title: 'Groceries', note: 'Rice\nPiña', isPinned: true),
      Task(
        id: 5,
        title: 'Dentist',
        date: addDays(today, 3),
        time: const TimeOfDay(hour: 10, minute: 45),
      ),
      Task(id: 9, title: 'Laundry', date: addDays(today, 2), isDone: true),
    ];
    await openApp(tester, tasks: tasks);
    final felt = recordHaptics(tester);
    await openTab(tester, 'More');
    expect(find.text('No backup yet.'), findsOneWidget);
    await tapKey(tester, 'Save a backup');
    expect(find.textContaining('Last backup: today at '), findsOneWidget);
    expect(felt.last, 'successNotification');
    final day = DateTime.now().toIso8601String().split('T').first;
    expect(phone.fileName, 'todos-$day.json');

    // The app remembers when that was.
    await tester.pumpWidget(const SizedBox());
    await openApp(tester);
    await openTab(tester, 'More');
    expect(find.textContaining('Last backup: today at '), findsOneWidget);

    // On an empty phone, there is nothing to ask.
    await tester.pumpWidget(const SizedBox());
    final other = FakePhone(tester)..file = phone.file;
    final provider = await openApp(tester);
    await openTab(tester, 'More');
    expect(find.text('No backup yet.'), findsOneWidget);
    await tapKey(tester, 'Restore a backup');
    expect(find.text('Restored 3 tasks'), findsOneWidget);
    expect(contentOf(provider.tasks), contentOf(tasks));
    expect(other.reminders, ['Dentist']);
    expect(jsonDecode(other.texts['tasks']!), hasLength(3));
  });

  testWidgets('restoring asks before it replaces tasks, with undo', (
    tester,
  ) async {
    final phone = FakePhone(tester);
    final provider = await openApp(tester);
    provider.addTask('Old', date: addDays(today, 4));
    await openTab(tester, 'More');
    await tapKey(tester, 'Save a backup');
    provider
      ..deleteTask(provider.tasks.single.id)
      ..addTask('New')
      ..addTask('Newer', date: addDays(today, 4));
    await tester.pumpAndSettle();
    final before = provider.tasks;

    await tapKey(tester, 'Restore a backup');
    expect(find.text('Replace your tasks?'), findsOneWidget);
    expect(
      find.textContaining(RegExp('has 1 task, saved today at .* the 2 tasks')),
      findsOneWidget,
    );
    await tapKey(tester, 'Cancel');
    expect(provider.tasks, before);

    await tapKey(tester, 'Restore a backup');
    await tapKey(tester, 'Replace');
    expect(provider.tasks.single.title, 'Old');
    expect(phone.reminders, ['Old']);
    // Its number is new, because the phone can still show an old reminder.
    expect([
      for (final task in before) task.id,
    ], isNot(contains(provider.tasks.single.id)));
    provider.addTask('Newest');
    await tapKey(tester, 'Undo');
    expect(provider.tasks.take(2), before);
    expect(provider.tasks.last.title, 'Newest');
    expect(phone.reminders, ['Newer']);
    expect(phone.texts['tasks'], jsonEncode(provider.tasks));
  });

  testWidgets('says what is wrong with a backup', (tester) async {
    final phone = FakePhone(tester);
    final provider = await openApp(tester);
    final felt = recordHaptics(tester);
    await openTab(tester, 'More');
    await tapKey(tester, 'Save a backup');
    expect(find.text('There are no tasks to save yet.'), findsOneWidget);
    expect(phone.fileName, isEmpty);

    provider.addTask('Groceries');
    phone.canWriteFile = false;
    await tapKey(tester, 'Save a backup');
    expect(
      find.text("Couldn't save it there. Try another place."),
      findsOneWidget,
    );
    expect(felt.last, 'errorNotification');

    String backupOf(List<Task> tasks, {String version = appVersion}) =>
        Backup(tasks, savedAt: DateTime.now(), version: version).toText();
    for (final (file, message) in [
      ('', "That file isn't a backup of ToDos."),
      ('\uFFFDPNG', "That file isn't a backup of ToDos."),
      ('[]', "That file isn't a backup of ToDos."),
      ('{"app": "Other", "tasks": []}', "That file isn't a backup of ToDos."),
      (backupOf(const []), 'That backup has no tasks.'),
      (
        backupOf([dueLater], version: '99.0.0'),
        'That backup is from version 99.0.0. Update the app first.',
      ),
    ]) {
      phone.file = file;
      await tapKey(tester, 'Restore a backup');
      expect(find.text(message), findsOneWidget, reason: file);
    }
    expect(provider.tasks.single.title, 'Groceries');

    // Going back without choosing a file is no mistake.
    phone.file = null;
    await tapKey(tester, 'Restore a backup');
    expect(find.text('No backup yet.'), findsOneWidget);
    await tapKey(tester, 'Save a backup');
    expect(find.text('No backup yet.'), findsOneWidget);
  });

  Task repeating(
    Repeat repeat,
    DateTime date, {
    TimeOfDay? time,
    int? monthDay,
    Reminder? reminder,
  }) => Task(
    id: 4,
    title: 'Again',
    date: date,
    time: time,
    repeat: repeat,
    monthDay: monthDay,
    reminder: reminder,
    isPinned: true,
    isReminderSeen: true,
  );

  test('a task that repeats comes back on its next date', () {
    for (final (task, date) in [
      (repeating(Repeat.daily, DateTime(2027, 3, 31)), DateTime(2027, 4)),
      (repeating(Repeat.weekly, DateTime(2027, 12, 30)), DateTime(2028, 1, 6)),
      (repeating(Repeat.monthly, DateTime(2027, 12, 5)), DateTime(2028, 1, 5)),
      // In a shorter month, on its last day.
      (repeating(Repeat.monthly, DateTime(2028, 1, 31)), DateTime(2028, 2, 29)),
      (
        repeating(Repeat.monthly, DateTime(2027, 2, 28), monthDay: 31),
        DateTime(2027, 3, 31),
      ),
      (repeating(Repeat.monthly, DateTime(2027, 2, 28)), DateTime(2027, 3, 28)),
    ]) {
      final next = task.next!;
      expect(next.date, date, reason: jsonEncode(task));
      expect((next.time, next.repeat), (task.time, task.repeat));
      expect(next.isReminderSeen, isFalse);
    }
    // The 31st comes back after every shorter month.
    Task? task = repeating(Repeat.monthly, DateTime(2027, 1, 31));
    final days = <int>[];
    for (var i = 0; i < 12; i++) {
      task = Task.fromJson(jsonDecode(jsonEncode(task!.next)))!;
      days.add(task.date!.day);
    }
    expect(days, [28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31, 31]);
    expect(Task(id: 1, title: 'Once', date: today).next, isNull);
    expect(
      const Task(id: 1, title: 'No date', repeat: Repeat.daily).next,
      isNull,
    );
  });

  test('the next one takes the place of a task that you have missed', () {
    const eight = TimeOfDay(hour: 8, minute: 0);
    final daily = repeating(Repeat.daily, DateTime(2027, 3, 1), time: eight);
    for (final (task, now, date) in [
      (daily, DateTime(2027, 2, 20), DateTime(2027, 3, 1)),
      // It stays overdue for the rest of the day.
      (daily, DateTime(2027, 3, 1, 23, 59), DateTime(2027, 3, 1)),
      (daily, DateTime(2027, 3, 2), DateTime(2027, 3, 2)),
      (daily, DateTime(2027, 3, 9, 20), DateTime(2027, 3, 9)),
      // The others make way when the next reminder comes, one day before.
      for (final (now, date) in [
        (DateTime(2027, 3, 7, 7, 59), DateTime(2027, 3, 1)),
        (DateTime(2027, 3, 7, 8), DateTime(2027, 3, 8)),
        (DateTime(2027, 3, 14, 8), DateTime(2027, 3, 15)),
      ])
        (
          repeating(Repeat.weekly, DateTime(2027, 3, 1), time: eight),
          now,
          date,
        ),
      (
        repeating(Repeat.monthly, DateTime(2027, 1, 31)),
        DateTime(2027, 2, 27, 9),
        DateTime(2027, 2, 28),
      ),
      // With a reminder of your own, this doesn't have to wait for that.
      for (final reminder in [Reminder.none, Reminder.oneHour])
        for (final (now, date) in [
          (DateTime(2027, 3, 7, 7, 59), DateTime(2027, 3, 1)),
          (DateTime(2027, 3, 7, 8), DateTime(2027, 3, 8)),
        ])
          (
            repeating(
              Repeat.weekly,
              DateTime(2027, 3, 1),
              time: eight,
              reminder: reminder,
            ),
            now,
            date,
          ),
      // The reminder before midnight is about the next day.
      for (final (now, date) in [
        (DateTime(2027, 3, 1, 23, 29), DateTime(2027, 3, 1)),
        (DateTime(2027, 3, 1, 23, 30), DateTime(2027, 3, 2)),
        (DateTime(2027, 3, 9, 12), DateTime(2027, 3, 9)),
      ])
        (
          repeating(
            Repeat.daily,
            DateTime(2027, 3, 1),
            time: const TimeOfDay(hour: 0, minute: 30),
            reminder: Reminder.oneHour,
          ),
          now,
          date,
        ),
      (Task(id: 1, title: 'Once', date: DateTime(2027)), DateTime(2028), null),
    ]) {
      final current = task.atNow(now);
      final reason = '${jsonEncode(task)} at $now';
      expect(current.date, date ?? task.date, reason: reason);
      if (current.date == task.date) {
        expect(current, same(task), reason: reason);
      } else {
        expect((current.id, current.isPinned), (task.id, true));
        expect(current.reminder, task.reminder);
        expect(current.isReminderSeen, isFalse);
        expect(
          current.remindsOnTime,
          task.repeat == Repeat.daily && task.reminder == null,
        );
      }
    }
  });

  testWidgets('finishing a task that repeats brings the next one', (
    tester,
  ) async {
    final phone = FakePhone(tester);
    final provider = await openApp(tester);
    await tester.tap(find.byTooltip('Add task'));
    await tester.pumpAndSettle();
    await tester.enterText(field('Title'), 'Take vitamins');
    // Without a date, there is nothing to repeat.
    await tester.tap(find.bySemanticsLabel('No date'));
    await tester.pumpAndSettle();
    expect(find.text('Repeat'), findsNothing);
    await tester.tap(find.bySemanticsLabel('Today'));
    await tester.pumpAndSettle();
    expect(find.text('Never'), findsNWidgets(2));
    await tapKey(tester, 'Weekly');
    expect(find.text('Every ${weekday(today)}'), findsOneWidget);
    await tapKey(tester, 'Monthly');
    expect(find.textContaining('Every month on the ${today.day}'), findsOne);
    await tapKey(tester, 'Daily');
    expect(find.text('Every day'), findsOneWidget);
    await tester.tap(find.text('Save task'));
    await tester.pumpAndSettle();
    final first = provider.tasks.single;
    expect((first.date, first.repeat), (today, Repeat.daily));
    expect(first.remindsOnTime, isTrue);

    // The card in front is the next one now, and the finished one is a task
    // like any other.
    await openTab(tester, 'Today');
    provider.setPinned(first.id, isPinned: true);
    await tester.pumpAndSettle();
    expect(find.textContaining('· Daily'), findsOneWidget);
    await tester.tap(find.byTooltip('Mark as done'));
    await tester.pumpAndSettle();
    expect(find.text('Done. Next: tomorrow'), findsOneWidget);
    expect(find.text('1 of 1 done'), findsOneWidget);
    expect(find.textContaining('Tomorrow'), findsOneWidget);
    var [done, next] = provider.tasks;
    expect((done.id, done.isDone, done.repeat), (first.id, true, null));
    expect((next.date, next.repeat), (addDays(today, 1), Repeat.daily));
    expect((next.isPinned, next.isReminderSeen), (false, false));
    expect(phone.reminders, ['Take vitamins']);

    // Undo brings back exactly what there was.
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(
      provider.tasks.single.toJson(),
      first.copyWith(isPinned: true).toJson(),
    );

    // Bringing back the finished one later doesn't touch the next one.
    provider
      ..finish(first.id)
      ..reopen(first.id);
    [done, next] = provider.tasks;
    expect((done.isDone, done.repeat), (false, null));
    provider.finish(first.id);
    expect(provider.tasks, hasLength(2));
    expect(jsonDecode(phone.texts['tasks']!), hasLength(2));
  });

  testWidgets('changing a monthly task keeps its day', (tester) async {
    FakePhone(tester);
    final date = DateTime(today.year + 1, 2, 28);
    final provider = await openApp(
      tester,
      tasks: [repeating(Repeat.monthly, date, monthDay: 31)],
    );
    await openTab(tester, 'All');
    expect(find.textContaining('· Monthly'), findsOneWidget);
    await tester.tap(find.byTooltip('Edit "Again"'));
    await tester.pumpAndSettle();
    expect(find.text('Every month on the 31st'), findsOneWidget);
    // Nothing has changed yet, so this closes without a question.
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    provider.editTask(4, 'Rent', date: date, repeat: Repeat.monthly);
    expect(provider.tasks.single.monthDay, 31);
    provider.editTask(
      4,
      'Rent',
      date: addDays(date, -1),
      repeat: Repeat.monthly,
    );
    expect(provider.tasks.single.monthDay, isNull);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Edit "Rent"'));
    await tester.pumpAndSettle();
    expect(find.text('Every month on the 27th'), findsOneWidget);
    await tapKey(tester, 'Never');
    await tapButton(tester, 'Close');
    expect(find.text('Discard your changes?'), findsOneWidget);
  });

  testWidgets('a missed task moves on when the app opens', (tester) async {
    final phone = FakePhone(tester);
    phone.texts['tasks'] = jsonEncode([
      repeating(Repeat.daily, addDays(today, -5)),
    ]);
    var provider = await TaskProvider.load();
    expect(provider.tasks.single.date, today);
    expect(provider.tasks.single.isReminderSeen, isFalse);
    expect(phone.reminders, ['Again']);
    expect(jsonDecode(phone.texts['tasks']!), [
      jsonDecode(jsonEncode(provider.tasks.single)),
    ]);

    // Without a change, there is nothing to write.
    phone.texts['tasks'] = 'Not a list of tasks';
    provider = await TaskProvider.load();
    expect(provider.tasks, isEmpty);
    expect(phone.texts['tasks'], 'Not a list of tasks');

    // A backup can be old, and what is over is no news.
    provider.replaceAll([
      repeating(Repeat.weekly, addDays(today, -14)),
      repeating(
        Repeat.daily,
        addDays(today, -9),
        time: const TimeOfDay(hour: 0, minute: 0),
      ),
    ]);
    final [weekly, daily] = provider.tasks;
    expect(weekly.date, today);
    expect((daily.date, daily.isReminderSeen), (today, true));
  });

  test('what older versions have saved gets a title and a note', () {
    Task read(String title) => Task.fromJson({
      'id': 4,
      'title': title,
      'date': [2026, 12, 31],
      'done': true,
    })!;

    final list = read('Groceries\n\nMilk\nEggs');
    expect((list.id, list.title), (4, 'Groceries'));
    expect(list.note, 'Milk\nEggs');
    expect((list.date, list.isDone), (DateTime(2026, 12, 31), true));
    expect(list.isPinned, isFalse);
    final task = read('Call the dentist');
    expect((task.title, task.note), ('Call the dentist', ''));
  });

  test('the steps are kept with the task', () {
    final json = {
      'id': 1,
      'title': 'Groceries',
      'steps': ['Eggs', 'Milk', 'Bread'],
      'doneSteps': [0, 2],
      'date': [2027, 3, 1],
      'repeat': 'weekly',
    };
    final task = Task.fromJson(json)!;
    expect(task.steps, const [
      (text: 'Eggs', isDone: true),
      (text: 'Milk', isDone: false),
      (text: 'Bread', isDone: true),
    ]);
    expect(task.toJson(), json);
    expect(task.finished().steps, task.steps);
    expect(task.next!.toJson()['steps'], ['Eggs', 'Milk', 'Bread']);
    expect(task.next!.toJson()['doneSteps'], isNull);
    expect(task.matches('bread groc'), isTrue);
    expect(task.matches('bread tea'), isFalse);
    for (final odd in <Object?>[null, 'Eggs', 1]) {
      expect(Task.fromJson({...json, 'steps': odd})!.steps, isEmpty);
      final task = Task.fromJson({...json, 'doneSteps': odd})!;
      expect(task.steps.any((step) => step.isDone), isFalse);
    }
  });

  test('a reminder comes one day before the task is due', () {
    DateTime? remindAt(DateTime? date, [TimeOfDay? time]) =>
        Task(id: 0, title: '', date: date, time: time).remindAt;

    const evening = TimeOfDay(hour: 18, minute: 30);
    expect(
      remindAt(DateTime(2026, 12, 31), evening),
      DateTime(2026, 12, 30, 18, 30),
    );
    // Without a time, it comes in the morning.
    expect(remindAt(DateTime(2027, 1, 1)), DateTime(2026, 12, 31, 9));
    expect(remindAt(null), isNull);

    final task = Task(id: 0, title: '', date: DateTime(2026, 12, 31));
    expect(task.isReminded(DateTime(2026, 12, 30, 8, 59)), isFalse);
    expect(task.isReminded(DateTime(2026, 12, 30, 9)), isTrue);
  });

  test('a reminder comes as long before the task as you want', () {
    const evening = TimeOfDay(hour: 18, minute: 30);
    for (final (reminder, withTime, withoutTime) in [
      (Reminder.none, null, null),
      (Reminder.onTime, DateTime(2027, 1, 1, 18, 30), DateTime(2027, 1, 1, 9)),
      // Without a time, these two mean nothing.
      (
        Reminder.tenMinutes,
        DateTime(2027, 1, 1, 18, 20),
        DateTime(2026, 12, 31, 9),
      ),
      (
        Reminder.oneHour,
        DateTime(2027, 1, 1, 17, 30),
        DateTime(2026, 12, 31, 9),
      ),
      (
        Reminder.oneDay,
        DateTime(2026, 12, 31, 18, 30),
        DateTime(2026, 12, 31, 9),
      ),
    ]) {
      for (final (time, moment) in [(evening, withTime), (null, withoutTime)]) {
        final task = const Task(
          id: 0,
          title: '',
        ).edited('Call', date: DateTime(2027), time: time, reminder: reminder);
        final json = task.toJson();
        expect(task.remindAt, moment, reason: '$json');
        expect(Task.fromJson(jsonDecode(jsonEncode(json)))!.toJson(), json);
        expect(task.isReminded(DateTime(2026)), isFalse);
        expect(task.isReminded(DateTime(2028)), moment != null);
      }
    }
    // Of a daily task, one day before is the day of the one before it.
    final daily = const Task(id: 0, title: '').edited(
      'Walk',
      date: DateTime(2027),
      repeat: Repeat.daily,
      reminder: Reminder.oneDay,
    );
    expect((daily.reminder, daily.wantedReminder), (null, Reminder.onTime));
    // Something that only a newer version knows.
    final newer = {...daily.toJson(), 'reminder': 'oneYear'};
    expect(Task.fromJson(newer)!.reminder, isNull);
  });

  test('a reminder of your own that would be over comes on time', () {
    final due = DateTime(2027, 3, 2, 15);
    final bus = const Task(id: 0, title: '').edited(
      'Take the bus',
      date: DateUtils.dateOnly(due),
      time: TimeOfDay.fromDateTime(due),
      reminder: Reminder.oneHour,
    );
    for (final (now, remindAt, isSeen) in [
      (DateTime(2027, 3, 2, 13, 59), DateTime(2027, 3, 2, 14), false),
      (DateTime(2027, 3, 2, 14), due, false),
      (due, due, true),
    ]) {
      final saved = bus.savedAt(now);
      expect((saved.remindAt, saved.isReminderSeen), (remindAt, isSeen));
      // On another day, it comes one hour before again.
      final moved = saved
          .edited(
            saved.title,
            date: DateTime(2027, 3, 9),
            time: saved.time,
            reminder: saved.reminder,
          )
          .savedAt(now);
      expect(moved.remindAt, DateTime(2027, 3, 9, 14));
      expect(moved.isReminderSeen, isFalse);
    }

    // What you can choose a quarter of an hour before.
    final now = DateTime(2027, 3, 2, 14, 45);
    List<Reminder> choices(Task task) => [
      for (final reminder in Reminder.values)
        if (task.canHave(reminder, now)) reminder,
    ];
    expect(choices(bus), [Reminder.none, Reminder.onTime, Reminder.tenMinutes]);
    // One that repeats can have the others from its next date on.
    final weekly = bus
        .edited(
          'Take the bus',
          date: bus.date,
          time: bus.time,
          repeat: Repeat.weekly,
          reminder: Reminder.oneHour,
        )
        .savedAt(now);
    expect(choices(weekly), Reminder.values);
    expect(weekly.nextReminder(now), due);
    expect(weekly.nextReminder(due), DateTime(2027, 3, 9, 14));
    expect(bus.savedAt(now).nextReminder(due), isNull);
  });

  testWidgets('a task can have a reminder of its own', (tester) async {
    final phone = FakePhone(tester);
    final due = addDays(today, 3);
    final provider = await openApp(
      tester,
      tasks: [
        Task(
          id: 1,
          title: 'Take the bus',
          date: due,
          time: const TimeOfDay(hour: 18, minute: 30),
        ),
      ],
    );
    await openTab(tester, 'All');

    // The words next to "Reminder" say when it comes.
    void expectReminder(int daysBefore, String time) {
      final day = relativeDay(addDays(due, -daysBefore), today);
      final words = '$day at $time'.replaceAll('\u00A0', ' ');
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is Text && widget.data?.replaceAll('\u00A0', ' ') == words,
        ),
        findsOneWidget,
        reason: words,
      );
    }

    await tapButton(tester, 'Edit "Take the bus"');
    expectReminder(1, '6:30 PM');
    await tapKey(tester, 'On time');
    expectReminder(0, '6:30 PM');
    await tapKey(tester, '10 min');
    expectReminder(0, '6:20 PM');
    // Closing the page would lose that.
    await tapButton(tester, 'Close');
    await tapKey(tester, 'Keep editing');
    await tapKey(tester, '1 hour');
    expectReminder(0, '5:30 PM');
    await tapKey(tester, 'Save changes');
    expect(provider.tasks.single.reminder, Reminder.oneHour);
    expect(phone.reminders, ['Take the bus']);

    // Without a time, one hour before means nothing, and you can't choose it.
    await tapButton(tester, 'Edit "Take the bus"');
    expectReminder(0, '5:30 PM');
    await tapButton(tester, 'Any time');
    expectReminder(1, '9:00 AM');
    await tapKey(tester, '1 hour');
    expectReminder(1, '9:00 AM');
    await tapKey(tester, 'None');
    expect(find.text('None'), findsNWidgets(2));
    await tapKey(tester, 'Save changes');
    expect(provider.tasks.single.reminder, Reminder.none);
    expect(phone.reminders, isEmpty);

    // It is still on the page behind the bell when it is due soon.
    expect(provider.dueSoon(due), hasLength(1));
    expect(provider.newReminders(due), 0);
  });

  test('a reminder that would be over comes on the day itself', () {
    final tomorrow = addDays(today, 1);
    final provider = TaskProvider()
      ..addTask('Due tomorrow', date: tomorrow, time: midnight);
    addTearDown(provider.dispose);
    Task task() => provider.tasks.single;

    // The moment one day before was at midnight, whatever time it is now.
    expect(task().remindAt, tomorrow);
    expect(task().isReminderSeen, isFalse);
    // It is on the page behind the bell already, but nothing new has come.
    final now = DateTime.now();
    expect(provider.dueSoon(now), hasLength(1));
    expect(provider.newReminders(now), 0);
    expect(provider.seeReminders(now), isEmpty);
    expect(provider.newReminders(tomorrow), 1);
    expect(provider.seeReminders(tomorrow), {0});

    // On another day, one day before is still possible.
    provider.editTask(0, 'Due later', date: addDays(today, 5));
    final (year, month, day) = (today.year, today.month, today.day);
    expect(task().remindAt, DateTime(year, month, day + 4, 9));
    expect(task().isReminderSeen, isFalse);

    // And if the day itself is over too, there is nothing to remind you of.
    provider.editTask(0, 'Overdue', date: today, time: midnight);
    expect(task().isReminderSeen, isTrue);
    expect(provider.newReminders(DateTime.now()), 0);
  });

  test('a snooze moves the reminder of a task, and not the next one', () {
    // What Tasks.kt writes when you tap Snooze at 11:10 PM.
    final json = {
      'id': 1,
      'title': 'Floss',
      'date': [2027, 3, 1],
      'time': [23, 0],
      'repeat': 'daily',
      'onDay': true,
      'snooze': [2027, 3, 2, 0, 10],
    };
    final task = Task.fromJson(json)!;
    expect(task.toJson(), json);
    expect(task.isReminded(DateTime(2027, 3, 2, 0, 9)), isFalse);
    expect(task.isReminded(DateTime(2027, 3, 2, 0, 10)), isTrue);

    // It is still about yesterday, until the next one reminds you.
    expect(task.atNow(DateTime(2027, 3, 2, 22, 59)), same(task));
    final next = task.atNow(DateTime(2027, 3, 2, 23));
    expect(next.date, DateTime(2027, 3, 2));
    expect(next.remindAt, DateTime(2027, 3, 2, 23));
    expect(task.finished().snoozedTo, isNull);
  });

  test('a snooze stays when you change what a task says', () {
    final now = DateTime.now();
    final soon = now.add(const Duration(minutes: 30));
    Task edit(Task task, String title, {DateTime? date}) {
      final provider = TaskProvider([task])
        ..editTask(task.id, title, date: date ?? task.date, time: task.time);
      addTearDown(provider.dispose);
      return provider.tasks.single;
    }

    Task call(DateTime snoozedTo) => Task(
      id: 1,
      title: 'Call',
      date: today,
      time: midnight,
      snoozedTo: snoozedTo,
    );
    final changed = edit(call(soon), 'Call the dentist');
    expect((changed.title, changed.remindAt), ('Call the dentist', soon));
    expect(changed.isReminderSeen, isFalse);

    // On another day, the reminder starts again.
    final later = addDays(today, 5);
    expect(edit(call(soon), 'Call', date: later).remindAt, addDays(today, 4));
    // One that has come back is over.
    final over = edit(call(now), 'Call the dentist');
    expect((over.snoozedTo, over.isReminderSeen), (null, true));
  });

  test('the version in the app is the version in pubspec.yaml', () {
    final version = RegExp(
      r'^version: (\d+\.\d+\.\d+)\+\d+$',
      multiLine: true,
    ).firstMatch(File('pubspec.yaml').readAsStringSync())!;
    expect(version[1], appVersion);
  });

  test('an update makes the same file as the new version', () async {
    final folder = temporaryFolder();
    File file(String name) => File('${folder.path}/$name');

    Future<Uint8List> apply(Uint8List update, Uint8List to) async {
      file('update').writeAsBytesSync(update);
      file('old').writeAsBytesSync(to);
      await applyUpdate(
        oldApk: file('old').path,
        update: file('update').path,
        newApk: file('new').path,
      );
      return file('new').readAsBytesSync();
    }

    // In code that moves, the bytes that point to other code change all over.
    final code = Uint8List.fromList(oldApp);
    for (var i = 0; i < code.length; i += 40) {
      code[i] += 3;
    }
    for (final (name, now) in [
      ('the same', oldApp),
      ('nothing', Uint8List(0)),
      ('something new', someBytes(5000)),
      ('something more', newApp),
      ('something less', oldApp.sublist(70000, 200000)),
      (
        'another order',
        Uint8List.fromList([...oldApp.sublist(99999), ...oldApp.take(99999)]),
      ),
      ('other addresses', code),
      ('zeros', Uint8List(100000)),
    ]) {
      expect(await apply(makeUpdate(oldApp, now), oldApp), now, reason: name);
      final whole = makeUpdate(Uint8List(0), now);
      expect(await apply(whole, oldApp), now, reason: name);
    }
    expect(smallUpdate.length, lessThan(121000));
    expect(makeUpdate(oldApp, code).length, lessThan(1000));

    // Anything else would give an app that the phone can't install.
    await expectLater(
      apply(smallUpdate, someBytes(oldApp.length)),
      throwsFormatException,
    );
    await expectLater(
      apply(smallUpdate, oldApp.sublist(5)),
      throwsFormatException,
    );
    for (final length in [0, 30, 60, smallUpdate.length ~/ 2]) {
      await expectLater(
        apply(smallUpdate.sublist(0, length), oldApp),
        throwsFormatException,
        reason: '$length bytes',
      );
    }
    for (final i in [0, 35, 45, smallUpdate.length - 200]) {
      final damaged = Uint8List.fromList(smallUpdate)..[i] ^= 0xFF;
      await expectLater(
        apply(damaged, oldApp),
        throwsFormatException,
        reason: 'byte $i',
      );
    }
  });

  test('versions are compared by their numbers', () {
    expect(versionIn('v1.14.0'), '1.14.0');
    expect(versionIn('ToDos 1.14.10'), '1.14.10');
    expect(versionIn('v1.15'), '1.15.0');
    expect(versionIn('v2'), '2.0.0');
    expect(() => versionIn('latest'), throwsFormatException);

    expect(isNewer('1.15.0', '1.14.0'), isTrue);
    expect(isNewer('1.14.0', '1.14.0'), isFalse);
    expect(isNewer('1.9.0', '1.14.0'), isFalse);
    expect(isNewer('1.14.1', '1.14.0'), isTrue);
    expect(isNewer('1.14.10', '1.14.9'), isTrue);
    expect(isNewer('1.14.0', '1.14.1'), isFalse);
    expect(isNewer('2.0.0', '1.99.9'), isTrue);
    expect(isNewer('1.99.9', '2.0.0'), isFalse);
    expect(isNewer('1.14.0', '1'), isTrue);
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
    final late = Task(id: 0, title: '', date: DateTime(2026, 5, 9));
    expect(late.copyWith(isPinned: true).groupAt(now), TaskGroup.pinned);
    expect(
      late.copyWith(isPinned: true, isDone: true).groupAt(now),
      TaskGroup.done,
    );
  });

  test('pending tasks are sorted by deadline, with undated tasks last', () {
    final provider = TaskProvider()
      ..addTask('Undated')
      ..addTask('Later', date: DateTime(2030, 1, 2))
      ..addTask('Sooner', date: DateTime(2030, 1, 1));
    List<String> titles() => [for (final t in provider.pending) t.title];
    expect(titles(), ['Sooner', 'Later', 'Undated']);

    // Pinned tasks come before that, in the same order among themselves.
    provider
      ..setPinned(0, isPinned: true)
      ..setPinned(1, isPinned: true);
    expect(titles(), ['Later', 'Undated', 'Sooner']);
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
