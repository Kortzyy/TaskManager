# ToDos

A simple, modern task manager built with Flutter and Provider.

<!-- The video is an upload on GitHub, because a README doesn't play a video from the repository. To change it, drag the new one into the text box of a new issue, and put the link that you get there on the next line. -->
https://github.com/user-attachments/assets/ad37a90d-0da3-4666-a2a6-401943f8340b

## Features

<a href="https://github.com/Kortzyy/TaskManager/releases/latest"><img src="docs/poster.jpg" alt="The poster of ToDos. Someday is crossed out, and below it is Today. Tap the poster to get the Android app." width="320" align="right"></a>

- **Today:** a pile of cards with the next task in front. Drag across its title to cross it out, or tap the check. Tap another card to bring it to the front.
- **Week:** how full each day is. Every block is a task: filled when it is done, outlined when it isn't, and red when it is overdue. Tap a day, or slide over the days, to see the tasks.
- **All:** every task, grouped into pinned, overdue, today, coming up, and no date. Finished tasks have their own side. The search bar looks in titles, notes, and steps. Swipe left or tap the bin to delete a task, and tap **Undo** if you change your mind.
- **New task:** tap **+** on Today, Week, or All, then give the task a title, with a note below it if you like. Enter goes from the title to the note, and starts a new line there. The day and time are optional too. Pull the dial to set the time in steps of 15 minutes. When you add a task from the Week tab, it starts on the day that is open there. If you go back before you save, the app asks before it throws away what you have typed.
- **Checklist:** split a big task into small steps. On the page of a task, tap **Add a checklist** and write one step on each line, or paste a whole list. Then tap a step to tick it off, wherever you see the task. The task itself stays open until you finish it.
- **Repeat:** a task with a date can come back every day, every week, or every month. When you finish it, the next one is in the list right away, with all its steps open again. If you miss it, the next one takes its place when it is due.
- **Edit and pin:** tap the pencil of a task to change anything about it. Tap its pin to keep it first on every tab until it is done.
- **Notifications:** your phone reminds you before a task is due, even when the app is closed. Under **Reminder**, choose whether that is one day, one hour, or 10 minutes before, on time, or not at all. If that moment is over already, the reminder comes on time. Tap **Done** on the reminder to finish the task, or **Snooze 1 hour** if you want it to come back later. The bell in the upper right shows how many reminders are new. Tap it to see what is due within a day and what is overdue. If the bell has an exclamation mark, your phone can block the reminders, and that page helps you fix it.
- **Widget:** the tasks of today on your home screen, together with the ones that are overdue. Tap a circle to finish a task without opening the app, or **+** to add one. To put it there, press and hold an empty place on your home screen, tap **Widgets**, and look for **ToDos**.
- **Backup:** on the **More** tab, **Save a backup** puts all tasks in a file. You choose where, for example in Google Drive. **Restore a backup** brings them back, also on another phone.
- **More:** the last tab also has the light mode, what the app is, who made it, its version, and **Check for updates**. If there is a newer version, the same button updates the app. It downloads only what has changed, which is usually a few MB.

![The Today and Week screens in dark mode, and the All and New task screens in light mode](docs/preview.png)

On Android, the app saves your tasks and the light mode on the phone. If you remove the app, they go with it, so save a backup first. On other platforms they last until you close the app, and there are no reminders outside the app, no widget, and no backups.

The app goes online only when you tap **Check for updates** or the button that updates it. It asks GitHub for the last release, and sends nothing about your tasks. A backup goes only to the place that you choose.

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

## Release a new version

GitHub builds and publishes the app by itself. For every new version:

1. Raise the version in two places: `version` in `pubspec.yaml`, for example `1.18.0+28`, and `appVersion` in `lib/utils/app_version.dart`, for example `1.18.0`. `flutter test` checks that they match.
2. Write what is new in `docs/release-notes.md`. This becomes the page of the release, with the version filled in.
3. Push to `main`.

`.github/workflows/release.yml` then runs the tests, builds `ToDos.apk`, makes the small updates for it, and publishes everything as the latest [release](https://github.com/Kortzyy/TaskManager/releases), where **Check for updates** finds it. You can follow it on the [Actions](https://github.com/Kortzyy/TaskManager/actions) page. If a step fails, nothing is published. A push without a new version doesn't publish anything either. If you push again before it is done, GitHub stops and starts again with the newer push, so only that one is published.

The workflow builds with the Flutter version in `FLUTTER_VERSION`. When you upgrade Flutter on your computer, change it there too.

Which number to raise in a version like `1.15.3+19`:

| Number | When it goes up |
| --- | --- |
| **1**.15.3 | The app changes completely. The two numbers after it start at 0 again. |
| 1.**15**.3 | A new series of features starts. The number after it starts at 0 again. |
| 1.15.**3** | The next feature of that series is added, or something is fixed. |
| +**19** | Every time, by one. Android refuses an update with a lower number than the installed app. |

### How the app updates itself

A release has these files:

| File | What it is for |
| --- | --- |
| `ToDos.apk` | The whole app, for people who don't have it yet. It is only for real phones. On an emulator, use `flutter run`. |
| `from-1.16.0.update` | Turns version 1.16.0 into the new one. There is a file like this for each of the last five versions, starting with 1.16.0. |
| `whole-app.update` | The whole app, packed into half the size. It is for everyone who has another version. |

`tool/make_update.dart` compares the APKs of two versions and writes down only what is different. On the phone, `applyUpdate` in `lib/utils/update_file.dart` makes the new APK out of the one that is installed, and checks that it is exactly the same as `ToDos.apk`. Then Android asks if it may install it.

- **Keep the old releases.** The small updates are made from their `ToDos.apk`. If you delete one, people with that version download the whole app once.
- **An app that you install from your computer** is not the same as the one on GitHub, even with the same version. So its first update has the whole app in it, and the ones after that are small.

### The signing key

Android only installs an update that is signed with the same key as the installed app. This app uses the debug key of the computer that made the first releases: the file `.android\debug.keystore` in the home folder. GitHub has a copy of it in the secret `SIGNING_KEY`.

- **Keep a copy of the file in a safe place.** Without it, people have to remove the app before they can install a newer version.
- **Never share the file or add it to the repository.** Anyone who has it can make an update that phones accept.

To set the secret again, copy the key in PowerShell, then paste it on the [secrets page](https://github.com/Kortzyy/TaskManager/settings/secrets/actions):

```powershell
[Convert]::ToBase64String([IO.File]::ReadAllBytes("$HOME\.android\debug.keystore")) | Set-Clipboard
```

### Try the update button

To see it without waiting for a newer release, let the app think that it is an older version:

```bash
flutter run --dart-define=APP_VERSION=1.0.0
```

This really replaces the app on your phone with the one from the last release. Android only does that if the number after the **+** in your `pubspec.yaml` isn't higher than the one of that release.

### Google Play

Google Play doesn't allow apps to update themselves from anywhere else. Before you publish there, let the button open the page of the app on Google Play instead, and take `REQUEST_INSTALL_PACKAGES` out of `AndroidManifest.xml`.

It also has rules for two permissions in that file that keep the reminders on time: `USE_EXACT_ALARM` is for alarm clocks and calendars, and `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS` is for apps that can't work without it. Google can ask you to replace them.

## Project structure

```
lib/
  main.dart         Starts the app and provides the tasks and settings to every screen
  models/           Task, the groups used by the list, and the backup
  providers/        TaskProvider holds the tasks, SettingsProvider the light mode, and
                    RemindersProvider what can block the reminders
  screens/          Welcome, Today, Week, All, More, Notifications, and the page that
                    adds and edits tasks
  theme/            Colors and surfaces for both modes, text styles, and the alignment grid
  utils/            Date labels, vibrations, the version, the updates, and calls to the phone
  widgets/          Logo, dock, bell, add key, search field, task pile, task row, checklist,
                    day sheet, time dial, and their parts
android/app/src/main/kotlin/
                    The Android side of utils/phone.dart: the reminders, the widget, the
                    tasks that both of them show, and the files of a backup
android/app/src/main/res/
                    How the widget looks, and the icons of the app
assets/fonts/       Bricolage Grotesque font files
docs/               The pictures on this page, and the text of a release
test/               Widget and logic tests
tool/               Makes the small updates of a release
.github/workflows/  Publishes a release after a push with a new version
```

Buttons, pickers, and the other Material parts come from Flutter's [material_ui](https://pub.dev/packages/material_ui) package. In a new file, import `package:material_ui/material_ui.dart`, because `package:flutter/material.dart` is deprecated.

## Design rules

- **One column:** every screen sits in a `PageColumn`, and so does the `Dock` at the bottom. Words start on the left margin, and controls end on the right margin.
- **The + floats:** on Today, Week, and All, `AddKey` sits above the dock, in line with its right edge. Every page leaves room for it at its end, so it never hides the last task. On a wide screen it sits next to the dock instead.
- **The logo and the bell:** every tab starts with a `PageTitle` that has the logo on its left and a `BellKey` on its right, so both are always in the same place.
- **Buttons of a task:** `TaskButtons` has the pin, the pencil, and the bin, in this order. In a list they are in the lower right of the row, below the check.
- **Dark and light:** a widget takes its colors from `context.colors`, its cards and keys from `context.surfaces`, and its text styles from `context.text`. Then it fits both modes. Dark is the default.
- **Violet accents:** violet is kept for buttons, checks, and whatever is open or selected. It is the same in both modes, and the words on a violet button are always white.
- **Lit from above:** cards, keys, and the dock are drawn by `Surface`, with a thin rim at the top and a shadow below. A `KeyButton` goes down when you press it.
- **Crossing out:** `CrossOut` follows your finger and `StrikeText` draws the line. If you let go past halfway, the line finishes by itself.
- **Motion:** parts that you can interrupt move with a `Spring`, which carries on from where it is. Movements are skipped when the phone is set to reduce motion.

## Name and logo

- **Name:** people see **ToDos** on every platform. The Dart package is still called `task_manager`, and the app ID is still `com.example.task_manager`.
- **Logo in the app:** `AppLogo` draws it, so it is sharp at any size.
- **App icons:** these are pictures of the same drawing. On Android they are in `android/app/src/main/res/mipmap-*`, and the other platforms keep them in their own folder.
- **While the app starts:** the phone shows the logo on dark navy, in light mode too. On Android that color is `app_background` in `values/colors.xml`.

## Vibrations

Every vibration comes from `Haptics` in `lib/utils/haptics.dart`, so the same action always feels the same.

| Method | When |
| --- | --- |
| `tick` | Another tab, day, or quarter of an hour goes by |
| `press` | A key goes down, a task is pinned, or a drag has gone far enough to let go |
| `success` | A task is finished or saved, a backup is saved or restored, the update check has an answer, or an update is ready |
| `remove` | A task is deleted |
| `error` | The title is missing, or a backup, the update check, or an update has failed |

They follow the touch feedback setting of the phone and need no permission. On Android, `success` and `error` need version 11 or newer.

## How the state works

`MultiProvider` in `main.dart` shares one `TaskProvider`, one `SettingsProvider`, and one `RemindersProvider` with the whole app.

- Screens that show tasks call `context.watch<TaskProvider>()`, so they rebuild when the tasks change.
- Buttons call `context.read<TaskProvider>()` to add, edit, pin, finish, delete, or restore a task without listening for changes.
- `Task.inOrder` is the order of every list: pinned tasks first, and then the nearest deadline.
- After every change, `TaskProvider` calls `notifyListeners()`, saves the tasks, and lets the phone bring the reminders and the widget up to date.

## How the reminders work

`Task.remindAt` is the moment of a reminder. The page of a task lets you choose how long before the task is due that is. If you don't, it is one day before, or on time for a daily task. For a task without a time, everything counts from 9:00 AM. If the moment is over when you save the task, the reminder comes on time instead. `Reminders.kt` asks Android to wake it up for the next one, shows it, and then asks for the one after that. It does the same after the phone restarts. It finds the tasks where the app has saved them, with `Tasks.kt`.

- **Permission:** Android asks for it when you save the first task that needs a reminder. If you refuse, the page behind the bell has a **Turn on** button.
- **Changes:** if you move a task to another day, its reminder moves with it.
- **Done and Snooze:** these buttons work while the app is closed. `Tasks.kt` changes the saved tasks for them, the same way as for the widget. A snooze is part of the task, so the page behind the bell knows about it too. It ends when you move the task to another time.
- **Repeat:** a task that repeats keeps reminding you on its next dates, even if you never open the app or finish it.
- **Timing:** the app asks for the exact minute. Only on Android 12, the settings can forbid that, and then a reminder can come an hour late.
- **Alarm clock:** some phones hold back even a reminder with an exact minute, such as [OPPO](https://github.com/OpenTodoApp/OpenTodo/pull/3824) and [OnePlus](https://github.com/juev/lists/issues/207) phones with Android 16. So on the brands in `STRICT_MAKERS`, the app sets it as an alarm clock, which [Android never moves](https://developer.android.com/develop/background-work/services/alarms). It still comes as a notification, without the sound of an alarm. The phone can show a small clock in its status bar while a reminder is waiting. Any other phone gets the same after it was late once.
- **Battery:** a phone can hold back a closed app to save its battery. The second time that you save a task with a reminder, the phone asks to let the app run in the background. If you refuse, the page behind the bell can ask again.
- **Auto launch:** the same brands can stop an app that you swipe away, and then its reminders are gone. The bell has an exclamation mark for that, and the page behind it opens the settings, where you turn on **Allow auto launch**, **Autostart**, or whatever that brand calls it. The app can't see that switch, so the mark goes away once you have been there. It comes back when the phone has stopped the app, which only Android 15 and newer can tell, or when a reminder was late.
- **Force stop:** after a **Force stop** in the settings, no phone reminds you until you open the app again. `flutter run` does the same to the app when you end it with `q` or Ctrl+C.
- **Try it:** add a task for today, tap **Any time**, and choose a time that is a few minutes from now. Then swipe the app away. Its reminder comes at that time.

## How the widget works

A widget is a part of the home screen, so Flutter can't draw it. `TodayWidget.kt` does that, with the layouts in `android/app/src/main/res/layout`. It shows as many tasks as there is room for, and says how many more there are.

- **Finishing a task:** `Tasks.kt` changes the saved tasks, also while the app is closed. If the app is running, it gets the new list right away. What `Tasks.kt` and `Task.kt` do has to be the same as in `lib/providers/task_provider.dart` and `lib/models/task.dart`.
- **Second thoughts:** a finished task keeps its place for five seconds, and one more tap on its circle brings it back. After that, it moves to the end of the list.
- **Up to date:** the widget is drawn again after every change in the app, at midnight, and when a task becomes overdue.
- **Colors:** it follows the light mode of the app, and not the one of the phone.
- **Picture:** `widget_preview.webp` is what people see in the list of widgets.

## How a task repeats

There is only one open task of a series. When you finish it, it goes to **Done** as a task like any other, and `Task.next` takes its place. **Undo** takes that one away again.

- **Missed:** `Task.atNow` moves a task to its next date when the next reminder comes. Once the day of the task is over, it is enough that the next one is due within a day, unless you have snoozed the task. So a daily task that you miss for a week is in the list once, for today.
- **The 31st:** a monthly task is due on the last day of a shorter month, and on the 31st again after that.

## How the backups work

`Backup` in `lib/models/backup.dart` turns all tasks into one text in JSON. `FileChooser.kt` lets Android ask you for a place, and writes the text there. So the app needs no permission for files, and it only sees the one that you choose.

- **Restoring:** the tasks of the backup replace all tasks in the app. If there are any, the app asks first, and **Undo** brings them back.
- **Newer versions:** a backup says which version has made it. An older app doesn't restore it, because it would lose what it doesn't know about yet.

## Credits

The app uses the [Bricolage Grotesque](https://github.com/ateliertriay/bricolage) font under the [SIL Open Font License](assets/fonts/OFL.txt).
