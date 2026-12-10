# ADB Commands for Tern

A Tern plugin that brings [ADB Idea](https://github.com/pbreault/adb-idea) to Tern: uninstall, kill, start,
restart and clear the data of your Android app, from the command palette or one popup.

- **⌃⇧A, then 1–6** runs an operation straight away: ⌃⇧A 6 clears the app's data and restarts it.
- **⌃⇧A ⌃⇧A** opens the ADB Operations popup: `1. ADB Uninstall App` … `6. ADB Clear App Data and Restart`.
  Type the number, press ↵.
- **⌘K** and type `ADB`: every operation is a palette row in the **ADB Commands** group.

| Key | Command | Runs |
| --- | --- | --- |
| ⌃⇧A 1 | ADB Uninstall App | `adb uninstall <app>` |
| ⌃⇧A 2 | ADB Kill App | `am force-stop <app>` |
| ⌃⇧A 3 | ADB Start App | `am start` on the app's launcher activity |
| ⌃⇧A 4 | ADB Restart App | Kill, then Start |
| ⌃⇧A 5 | ADB Clear App Data | `pm clear <app>` |
| ⌃⇧A 6 | ADB Clear App Data and Restart | Clear, then Start |
| | ADB Choose App for This Tab… | Picks the app this tab's commands use |

## Which device and app

- **Device**: the connected one; with several, it asks, the last one you chose first.
- **App**, per tab: the app chosen for the tab (**ADB Choose App for This Tab…**, or any choice made in it);
  else the one last chosen in the tab's project; else, from the focused pane's directory, the nearest Gradle
  root (`settings.gradle(.kts)`), then the `applicationId` of its application module (the root or a direct
  subdirectory). Installed variants count too (`com.example.app.debug`); when several are installed it asks.
  Outside a Gradle project it asks from the device's installed apps. The popup's field shows the tab's app;
  closing the tab forgets it.
- **adb**: `$ANDROID_HOME`, `$ANDROID_SDK_ROOT` or `~/Library/Android/sdk`'s `platform-tools/adb`, else
  `adb` on the `PATH`.

## Requirements

- Tern 0.9.43 or later.
- The Android SDK platform-tools (from Android Studio).

## Install

```sh
tern plugin install github.com/andreiverdes/tern-adb
```

Bind any one operation in `settings.json`:

```json
{ "keybinds": { "ctrl+alt+r": "plugin.adb.restart" } }
```

Action names: `plugin.adb.popup`, `uninstall`, `kill`, `start`, `restart`, `clear`, `clear-restart`,
`choose-app`, each after `plugin.adb.`.

## License

MIT
