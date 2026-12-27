# ToDos

A simple, modern task manager built with Flutter and Provider.

![Welcome, Today, Week, and New task screens](docs/preview.png)

## Features

- **Today:** a pile of cards with the next task in front. Drag across its title to cross it out, or tap the check. Tap another card to bring it to the front.
- **Week:** how full each day is. Every block is a task: filled when it is done, outlined when it isn't, and red when it is overdue. Tap a day, or slide over the days, to see the tasks.
- **All:** every task, grouped into overdue, today, coming up, and no date. Finished tasks have their own side. Swipe left or tap the bin to delete a task, and tap **Undo** if you change your mind.
- **New task:** tap **+** on any tab, then write a title. The day and time are optional. Pull the dial to set the time in steps of 15 minutes. When you add a task from the Week tab, it starts on the day that is open there.

Tasks are kept in memory only, so the list is empty again each time the app restarts.

## Run the app

You need [Flutter](https://docs.flutter.dev/get-started/install) 3.50 or newer. Flutter 3.50.4 is known to work.

```bash
git clone https://github.com/Kortzyy/TaskManager.git
cd TaskManager
flutter pub get
flutter run
```

To choose a device, list them with `flutter devices`, then run for example `flutter run -d chrome`. You can only feel the vibrations on a real phone.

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
  models/           Task, and the groups used by the list
  providers/        TaskProvider, which holds the tasks and notifies the UI
  screens/          Welcome, Today, Week, All, and New task
  theme/            Colors, text styles, and the alignment grid
  utils/            Date labels and vibrations
  widgets/          Logo, dock, add key, task pile, day sheet, time dial, and their parts
assets/fonts/       Bricolage Grotesque font files
test/               Widget and logic tests
```

Buttons, pickers, and the other Material parts come from Flutter's [material_ui](https://pub.dev/packages/material_ui) package. In a new file, import `package:material_ui/material_ui.dart`, because `package:flutter/material.dart` is deprecated.

## Design rules

- **One column:** every screen sits in a `PageColumn`, and so does the `Dock` at the bottom. Words start on the left margin, and controls end on the right margin.
- **The + floats:** `AddKey` sits above the dock, in line with its right edge. Every page leaves room for it at its end, so it never hides the last task. On a wide screen it sits next to the dock instead.
- **Dark pages, violet accents:** pages are dark navy with an indigo light in the top-left corner. Violet is kept for buttons, checks, and whatever is open or selected.
- **Lit from above:** cards, keys, and the dock are drawn by `Surface`, with a bright rim at the top and a shadow below. A `KeyButton` goes down when you press it.
- **Crossing out:** `CrossOut` follows your finger and `StrikeText` draws the line. If you let go past halfway, the line finishes by itself.
- **Motion:** parts that you can interrupt move with a `Spring`, which carries on from where it is. Movements are skipped when the phone is set to reduce motion.

## Name and logo

- **Name:** people see **ToDos** on every platform. The Dart package is still called `task_manager`, and the app ID is still `com.example.task_manager`.
- **Logo in the app:** `AppLogo` draws it, so it is sharp at any size.
- **App icons:** these are pictures of the same drawing. On Android they are in `android/app/src/main/res/mipmap-*`, and the other platforms keep them in their own folder.
- **While the app starts:** the phone shows the logo on the navy of the pages. On Android that color is `app_background` in `values/colors.xml`.

## Vibrations

Every vibration comes from `Haptics` in `lib/utils/haptics.dart`, so the same action always feels the same.

| Method | When |
| --- | --- |
| `tick` | Another tab, day, or quarter of an hour goes by |
| `press` | A key goes down, or a drag has gone far enough to let go |
| `success` | A task is finished or saved |
| `remove` | A task is deleted |
| `error` | The title is missing |

They follow the touch feedback setting of the phone and need no permission. On Android, `success` and `error` need version 11 or newer.

## How the state works

`ChangeNotifierProvider` in `main.dart` shares one `TaskProvider` with the whole app.

- Screens that show tasks call `context.watch<TaskProvider>()`, so they rebuild when the tasks change.
- Buttons call `context.read<TaskProvider>()` to add, finish, delete, or restore a task without listening for changes.
- `TaskProvider` calls `notifyListeners()` after every change.

## Credits

The app uses the [Bricolage Grotesque](https://github.com/ateliertriay/bricolage) font under the [SIL Open Font License](assets/fonts/OFL.txt).
