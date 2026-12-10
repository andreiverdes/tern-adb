# ADB Commands for Tern

A Tern plugin that brings [ADB Idea](https://github.com/pbreault/adb-idea) to Tern: uninstall, kill, start,
restart and clear the data of your Android app, from the command palette or one popup.

- **⌃⇧A** opens the ADB Operations popup: `1. ADB Uninstall App` … `6. ADB Clear App Data and Restart`. Type
  the number, press ↵.
- **⌘K** and type `ADB`: every operation is a palette row in the **ADB Commands** group.

| Command | Runs |
| --- | --- |
| ADB Uninstall App | `adb uninstall <app>` |
| ADB Kill App | `am force-stop <app>` |
| ADB Start App | `am start` on the app's launcher activity |
| ADB Restart App | Kill, then Start |
| ADB Clear App Data | `pm clear <app>` |
| ADB Clear App Data and Restart | Clear, then Start |
| ADB Choose App… | Picks the app again for this project |

## Which device and app

- **Device**: the connected one; with several, it asks, the last one you chose first.
- **App**: from the focused pane's directory, the nearest Gradle root (`settings.gradle(.kts)`), then the
  `applicationId` of its application module (the root or a direct subdirectory). Installed variants of it
  count too (`com.example.app.debug`); when several are installed it asks once and remembers per project.
  Outside a Gradle project it asks from the device's installed apps.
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
