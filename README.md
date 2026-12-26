# Task Manager

A simple, modern task manager built with Flutter and Provider.

![Welcome, Today, and Week screens](docs/preview.png)

## Features

- **Today:** the one task to do next, in large type, and what comes after it. The bar at the top fills up as you finish today's tasks.
- **All:** every task, grouped into overdue, today, coming up, no date, and done. Swipe left or tap the bin to delete a task, and tap **Undo** if you change your mind.
- **Week:** seven days on one page. Tap a day to open it and see its tasks by time.
- **New task:** a title, with an optional date and time. When you add a task from the Week tab, it starts on the day that is open there.

Tasks are kept in memory only, so the list is empty again each time the app restarts.

## Run the app

You need [Flutter](https://docs.flutter.dev/get-started/install) with Dart 3.11 or newer. Flutter 3.41.2 and 3.50.4 are known to work.

```bash
git clone https://github.com/Kortzyy/TaskManager.git
cd TaskManager
flutter pub get
flutter run
```

To choose a device, list them with `flutter devices`, then run for example `flutter run -d chrome`.

If VS Code shows hundreds of errors such as `Undefined name 'Colors'`, run `flutter pub get`, then press Ctrl+Shift+P and choose **Dart: Restart Analysis Server**.

## Check your changes

```bash
flutter analyze
flutter test
```

On newer Flutter versions, `flutter analyze` also lists notices that `package:flutter/material.dart` is deprecated. They don't stop the app from running.

## Project structure

```
lib/
  main.dart         Starts the app and provides TaskProvider to every screen
  models/           Task, and the groups used by the list
  providers/        TaskProvider, which holds the tasks and notifies the UI
  screens/          Welcome, Today, All, Week, and New task
  theme/            Colors, text styles, and the alignment grid
  utils/            Date labels
  widgets/          Backdrop, page column, ruled sheet, buttons, and task rows
assets/fonts/       Bricolage Grotesque font files
test/               Widget and logic tests
```

## Design rules

- **One column:** every screen sits in a `PageColumn`. Words start on its left margin, and controls end on its right margin.
- **Dark pages, violet accents:** pages are dark navy with an indigo light in the top-left corner. Violet is kept for buttons, checks, and whatever is open or selected.
- **Ruled lines:** in a `RuledSheet`, the height of every row is a multiple of `pitch`, so the text stands on the lines.
- **Crossing out:** a finished task fades, and a violet line is drawn through it with `CrossOutText`.

## How the state works

`ChangeNotifierProvider` in `main.dart` shares one `TaskProvider` with the whole app.

- Screens that show tasks call `context.watch<TaskProvider>()`, so they rebuild when the tasks change.
- Buttons call `context.read<TaskProvider>()` to add, finish, delete, or restore a task without listening for changes.
- `TaskProvider` calls `notifyListeners()` after every change.

## Credits

The app uses the [Bricolage Grotesque](https://github.com/ateliertriay/bricolage) font under the [SIL Open Font License](assets/fonts/OFL.txt).
