# Task Manager

A simple, modern task manager built with Flutter and Provider.

![Welcome, home, and calendar screens](docs/preview.png)

## Features

- **Home:** your next task, plus how many tasks are done, due today, overdue, and still to do. Tap a number to see those tasks.
- **Tasks:** the full list, with filters. Tap the circle to finish a task. Swipe left or tap the bin to delete it, and tap **Undo** if you change your mind.
- **Calendar:** a month view that marks the days with unfinished tasks, and a timeline of the day you select.
- **New task:** a title, with an optional date and time.

Tasks are kept in memory only, so the list is empty again each time the app restarts.

## Run the app

You need [Flutter](https://docs.flutter.dev/get-started/install) with Dart 3.11 or newer. Flutter 3.41.2 is known to work.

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

## Project structure

```
lib/
  main.dart         Starts the app and provides TaskProvider to every screen
  models/           Task, and the filters used by the lists
  providers/        TaskProvider, which holds the tasks and notifies the UI
  screens/          Welcome, home, tasks, calendar, and new task
  theme/            Colors and the app theme
  utils/            Date labels
  widgets/          Cards, checkbox, backdrop, and the welcome artwork
assets/fonts/       Urbanist font files
test/               Widget and logic tests
```

## How the state works

`ChangeNotifierProvider` in `main.dart` shares one `TaskProvider` with the whole app.

- Screens that show tasks call `context.watch<TaskProvider>()`, so they rebuild when the tasks change.
- Buttons call `context.read<TaskProvider>()` to add, finish, delete, or restore a task without listening for changes.
- `TaskProvider` calls `notifyListeners()` after every change.

## Credits

The app uses the [Urbanist](https://github.com/coreyhu/Urbanist) font under the [SIL Open Font License](assets/fonts/OFL.txt).
