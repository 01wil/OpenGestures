# OpenGestures

<p align="center"><img src="Resources/AppIcon-1024.png" width="128" alt="OpenGestures icon"></p>

<p align="center"><b>Your trackpad can do far more than macOS lets it.</b><br>
Snap windows from their title bar. Switch windows without looking. Press harder for a screenshot. Skip a song without leaving what you're doing. Free and open source.</p>

<p align="center"><a href="https://github.com/01wil/OpenGestures/releases/latest/download/OpenGestures.zip"><b>Download OpenGestures</b></a> · macOS 14 or later · <a href="#install">How to install</a></p>

<table>
<tr>
<td align="center" width="25%"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/images/gestures/titlebar-quarter-dark.gif"><img src="docs/images/gestures/titlebar-quarter-light.gif" width="180" alt="On a title bar: left, then up for a quarter"></picture><br><sub>On a title bar: left, then up for a quarter</sub></td>
<td align="center" width="25%"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/images/gestures/swipe-4-left-dark.gif"><img src="docs/images/gestures/swipe-4-left-light.gif" width="180" alt="4 fingers left: next window"></picture><br><sub>4 fingers left: next window</sub></td>
<td align="center" width="25%"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/images/gestures/five-finger-quarter-dark.gif"><img src="docs/images/gestures/five-finger-quarter-light.gif" width="180" alt="5 fingers right, then down: a quarter"></picture><br><sub>5 fingers right, then down: a quarter</sub></td>
<td align="center" width="25%"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/images/gestures/tiptap-dark.gif"><img src="docs/images/gestures/tiptap-light.gif" width="180" alt="Two fingers rest, a third taps beside them: next track"></picture><br><sub>Rest two, tap beside: next track</sub></td>
</tr>
<tr>
<td align="center" width="25%"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/images/gestures/tap-3-dark.gif"><img src="docs/images/gestures/tap-3-light.gif" width="180" alt="3-finger tap: middle click"></picture><br><sub>3-finger tap: middle click</sub></td>
<td align="center" width="25%"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/images/gestures/edge-slide-dark.gif"><img src="docs/images/gestures/edge-slide-light.gif" width="180" alt="Slide along the edge: volume"></picture><br><sub>Slide along the edge: volume</sub></td>
<td align="center" width="25%"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/images/gestures/force-click-3-dark.gif"><img src="docs/images/gestures/force-click-3-light.gif" width="180" alt="Press harder with several fingers"></picture><br><sub>Press harder with several fingers</sub></td>
<td align="center" width="25%"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/images/gestures/corner-force-click-dark.gif"><img src="docs/images/gestures/corner-force-click-light.gif" width="180" alt="Force click a corner"></picture><br><sub>Force click a corner</sub></td>
</tr>
</table>

## What it does

**Windows snap from their title bar.** Point at any window's title bar and swipe with two fingers: left or right for a half, up to fill the screen, down to put it back. Keep your fingers down and swipe on to reach a quarter. It works on windows in the background too.

**Switch without looking.** Four fingers right take you back to the window you just left, and every further swipe goes one window further back, across apps and Spaces. Hold ⌘ and the window moves to your other display instead.

**Two motions, one gesture.** Five fingers right snap a window to the right half; keep them down and swipe on, and it lands in the bottom-right quarter. A small tick on the trackpad tells you the second step counted.

**Full screen, in and out.** Pinch out on a title bar for full screen, pinch in anywhere to leave it. While in full screen, five fingers move between desktops.

**Music that does what you meant.** Rest two fingers and tap beside them with a third: right for the next song, left for the previous, between them to play or pause. It goes straight to Music, even when a video in your browser played last. Over a browser window, rest one finger and tap beside it to switch tabs.

**The Dock and the menu bar join in.** Swipe up on a Dock icon to bring all of that app's windows forward, down to hide it, pinch in to quit it. Two fingers on the menu bar switch windows.

**Press harder.** A five-finger click takes a screenshot, a five-finger force click lets you pick the area. Force clicks work with one to five fingers and in each corner of the trackpad.

**Plus the small daily things.** Slide a finger up the right edge for volume, the left edge for brightness. Tap with three fingers for a middle click that opens links in a new tab.

All of this works the moment you install it. Every gesture can be switched off or made to do something else: a keyboard shortcut, an app, a Shortcut, a script.

<p align="center"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/images/settings-dark.png"><img src="docs/images/settings-light.png" width="720" alt="The settings window: gestures grouped by purpose, each with a moving drawing of the gesture"></picture></p>

Every gesture in the settings window has a small drawing that moves the way your fingers do, grouped by what it's for. A few more come set up but switched off, as ideas: switching to the previous app with a three-finger force click, closing and reopening tabs with three fingers, lock and sleep on the top corners.

<p align="center"><picture><source media="(prefers-color-scheme: dark)" srcset="docs/images/editor-dark.png"><img src="docs/images/editor-light.png" width="520" alt="The gesture editor reads as a sentence: When I swipe left with 2 fingers, then up, on a title bar in all apps, top-left quarter"></picture></p>

To change a gesture, you edit a sentence, and every part of it is a menu. Or click Perform It Instead and just do the gesture: the drawing shows your real fingers and the sentence fills itself in.

### Small things that matter

- Gestures don't leak. While three or more fingers are on the trackpad, apps don't also scroll or go back a page.
- The pointer stays put while you slide along an edge.
- Taps right after you type are ignored, so a resting hand doesn't set them off.
- When two gestures would share a trigger, switching one on offers to switch the other off.
- Clashes with macOS's own gestures are marked next to the gesture, with a button to the right setting. OpenGestures never changes your system settings.
- Updates keep your gestures. New gestures in an update arrive switched off and are shown once.
- If you like, a small label near the pointer names what just ran (General › Show what ran).
- Feel it: Show Details › Feedback type picks one of 15 trackpad haptic feedback presets for a gesture (Very Light through Triple Strong and the click presets); None is silent.

## Install

1. [Download OpenGestures](https://github.com/01wil/OpenGestures/releases/latest/download/OpenGestures.zip), open the zip and drag OpenGestures into your Applications folder.
2. Open it. macOS says it can't check the app for malicious software, because it is not notarized by Apple (that needs a paid developer account). Click Done, open System Settings › Privacy & Security, scroll down and click Open Anyway next to OpenGestures. You do this once.
3. The welcome window asks for Accessibility access. Click Allow Access and switch OpenGestures on. The status updates live.

The app checks GitHub for a new version once a day and installs it with one click when you say so. You can turn the check off in General.

If you'd rather build it yourself, see [Build from source](#build-from-source).

## Requirements

- macOS 14 or later. It is developed and tested on macOS 27 on Apple Silicon; older versions are built for but not tested.
- A trackpad, built-in or Magic Trackpad. Force clicks need a Force Touch trackpad (most MacBooks from 2015 on, and the Magic Trackpad 2 and later). Magic Mouse is not supported.

## Changelog

1.0.0 (2026-11-29)

- Settings redesigned: gestures grouped by purpose in a sidebar, each with a drawing that moves; an editor that reads as a sentence, shows your real fingers while you perform a gesture, and has Show Details for everything else; a welcome window you can try gestures in.
- Places: gestures on a window's title bar, a Dock icon, the menu bar, or while in full screen. Title-bar gestures act on the window under the pointer. Gestures limited to an app follow the window under the pointer.
- Chains: a second motion without lifting is its own gesture ("and then"), with a haptic tick.
- New gestures: TipTap with two resting fingers (tap left, right or between them), force click with 1 to 5 fingers, force click in a corner, force click then swipe, double tap, hold, and clicks with 3 to 5 fingers.
- New actions: minimize, restore size or minimize, close, full screen, leave full screen, hide app, hide other apps, quit app, switch to the previous app, show the app's windows, bring all its windows forward, desktop on the left or right, lock screen, sleep, screenshot and screenshot of a selection. Play, next and previous track can go straight to Music or Spotify instead of whatever played last.
- New defaults: title-bar snapping with quarters, five-finger quarters, middle click, Dock and menu bar gestures, screenshots, a pinch to leave full screen and five-finger swipes between desktops in full screen, TipTap with two fingers for Music and with one for browser tabs, plus ideas that ship switched off. If you used 0.x, the new ones are added switched off and listed once in What's New; nothing you had changes.
- Apps no longer react to gestures of three or more fingers (no more page back on a four-finger swipe), and the pointer stays still during edge slides.
- Settings: sensitivity, corner size, an optional label near the pointer that names what ran, ignore taps while typing, and update checks.
- Updates: downloads from GitHub Releases, signed by OpenGestures and checked before installing. Moving from a build you made yourself to the download asks for Accessibility once more.
- Fix: with the menu bar icon hidden, the settings window no longer opens at login.
- The settings window shows up in Command-Tab and window switchers while it's open.

0.1.0 (2026-11-21)

- First release.

## Supported gestures

Each gesture has an id, which is how it appears in the config file.

```
swipe.<2-5>.<left|right|up|down>      swipe with 2 to 5 fingers
tap.<1-5>                             tap with 1 to 5 fingers
doubletap.<1-5>                       two taps in quick succession
hold.<2-5>                            rest fingers without moving for half a second
click.<3-5>                           a normal click with 3 to 5 fingers
forceclick.<1-5>                      press harder than a click
cornerforceclick.<topleft|topright|bottomleft|bottomright>
forceswipe.<1-5>.<left|right|up|down> force click, then swipe while pressing
pinch.<2-5>.<in|out>                  pinch with 2 to 5 fingers
rotate.<cw|ccw>                       two-finger rotate
tiptap.<left|right>                   one finger rests, another taps beside it
tiptap.2.<left|middle|right>          two fingers rest, a third taps beside them or between them
edgeswipe.<left|right|top|bottom>     one finger swipes in from an edge
cornertap.<topleft|topright|bottomleft|bottomright>
edgeslide.<left|right|top|bottom>     one finger slides along an edge (continuous)
```

A binding can add:

- `modifiers`: keys to hold, any of `cmd`, `shift`, `ctrl`, `opt`. The same gesture with different keys is a different trigger.
- `apps`: bundle identifiers the binding is limited to. It counts when the window under the pointer belongs to one of them, or, with no window under the pointer, the front app.
- `place`: `titleBar`, `dock`, `menuBar` or `fullScreen`. For the first three the pointer must be there when the gesture starts; `fullScreen` means the front window is in full screen.
- `after`: another gesture id. The binding is the second step of a chain and fires when its gesture follows that one without the fingers lifting.
- `haptic`: one of the trackpad's built-in feedback presets: `veryLight`, `light`, `strong`, `lightThenStrong`, `doubleStrong`, `doubleLight`, `springLight`, `springStrong`, `tripleStrong`, `tripleLight`, `light2`, `normalClick`, `forceClick`, `silentNormalClick` or `silentForceClick`. Played when the binding runs; leave it out for no feedback.

The most specific binding wins: a place beats anywhere, then an app beats all apps.

An edge slide reports a value while you move, so it pairs with the adjust action (volume or brightness). Every other gesture fires once. A tap only waits to see whether a double tap follows when a double tap with the same fingers is bound, and a force click only waits for a force swipe when one is bound.

Force clicks follow the "Click" pressure setting in System Settings › Trackpad. The normal click under a force click still happens. A one-finger force click is also what macOS uses for Look Up, so two or more fingers work best. Corners for force clicks reach a little further into the trackpad than for taps, because a hard press lands further in; General › Corner size sets both.

## Supported actions

Windows and apps

- previousWindow, nextWindow: walk through windows in most recently used order, see below
- previousDisplay, nextDisplay: move the window to the neighbouring display, keeping its size and relative position
- windowLayout: maximize, center, leftHalf, rightHalf, topHalf, bottomHalf, topLeft, topRight, bottomLeft, bottomRight
- window: minimize, restoreOrMinimize, close, fullScreen, exitFullScreen, hideApp, hideOthers, quitApp, previousApp, showAppWindows, bringAppForward. On a title bar they act on that window, on a Dock icon on that app, otherwise on the front window and app.
- cursorToNextDisplay

Keyboard, media and system

- keyboardShortcut: press a key combination, for example ⌘⇧T
- systemKey: playPause, nextTrack, previousTrack, volumeUp, volumeDown, mute, brightnessUp, brightnessDown, missionControl, appExpose, launchpad, showDesktop, desktopLeft, desktopRight, lockScreen, sleep, screenshot, screenshotSelection
- playback: playPause, nextTrack or previousTrack sent to one app (`bundleID` `com.apple.Music` or `com.spotify.client`), so it reaches that app even when something else played last. macOS asks once to allow it
- adjust: volume or brightness, for edge slides
- mouseClick: left, right or middle click at the cursor

Open and run

- openApp (bundle identifier), openURL, openFile
- shellScript (runs through `/bin/zsh -lc`), appleScript, shortcut (from the Shortcuts app, by name)

### Walking through windows

The first previous-window gesture takes you back to the window you came from. Keep swiping and you go further back through all your windows, one per swipe, however slowly you swipe. Next-window walks the other way, starting from the least recently used window, and both wrap around. The walk ends when you pick a window yourself, by clicking it or switching with the keyboard. From then on the order starts fresh: the window you walked to counts as used, then the one you picked.

### Restoring a window after a layout

Run the same layout again on a window that is already in that layout, and it goes back to the size and position it had before. Dragging a laid-out window by its title bar also restores its size under the cursor. Windows that round their size, such as a snapped Terminal window, restore the same way.

## Configuration

The settings window and the config file are two views of the same data. Changes in the window are written to the file, and edits you make in a text editor are picked up within a moment.

The file is `~/.config/opengestures/config.json`, or `$XDG_CONFIG_HOME/opengestures/config.json` when that is set. It is plain JSON with a schema version, so it works well in a dotfiles repo, and a symlink into that repo is fine. To set up a new Mac, copy the file over before you first launch the app.

If you save a file that is not valid, the app shows the error and keeps running with the last valid configuration. It never overwrites a file it could not read. Saving from the settings window rewrites the file in its canonical form, so keys it does not know are dropped.

A binding looks like this:

```json
{
  "action" : { "layout" : "topLeft", "type" : "windowLayout" },
  "after" : "swipe.2.left",
  "apps" : [ ],
  "enabled" : true,
  "gesture" : "swipe.2.up",
  "id" : "0FE5E700-0000-4000-8000-000000000014",
  "modifiers" : [ ],
  "place" : "titleBar"
}
```

`offered` at the top of the file lists the shipped gestures this config has already been given, so an update adds each new one once and one you deleted stays deleted.

## Conflicts with macOS gestures

macOS uses some of the same gestures. By default its 4-finger swipes switch between Spaces and full-screen apps, which clashes with the default window switching, and it also reacts to 5 fingers when its 4-finger swipes are on. Its 5-finger pinch for Launchpad and Show Desktop can trip on any 5-finger gesture, and a 3-finger tap is Look Up. When an enabled gesture overlaps a macOS gesture that is switched on, OpenGestures marks it with a warning that says which one, with a button that opens Trackpad settings. OpenGestures reads those settings and never changes them.

## Build from source

Install the Command Line Tools (`xcode-select --install`), then:

```
git clone https://github.com/01wil/OpenGestures.git
cd OpenGestures
./scripts/build-app.sh
./scripts/install.sh
```

The build prints compiler and linker warnings; they are harmless. `swift test` runs the tests, no trackpad needed.

macOS ties the Accessibility grant to the app's signature. A build without a certificate is signed ad hoc, gets a new signature every time, and loses the grant on every rebuild: remove OpenGestures from the Accessibility list with the minus button and add it again. To avoid that, run `./scripts/make-signing-cert.sh` once; it creates a self-signed "OpenGestures Local Dev" certificate in your login keychain that `build-app.sh` then uses. macOS asks for your password to trust it and on each build. Click Allow, not Always Allow. You can sign with any other identity with `OG_SIGN_IDENTITY="Your Identity" ./scripts/build-app.sh`.

## Uninstall

If you downloaded the app: quit it from the menu bar, move it to the Trash, remove it from System Settings › Privacy & Security › Accessibility, and delete `~/.config/opengestures` if you don't want to keep your gestures. From a source checkout, a script does all of that:

```
./scripts/uninstall.sh
```

It quits the app, resets its Accessibility permission, moves `~/Applications/OpenGestures.app` to the Trash and unregisters it from Launch Services. Removing the app also removes its login item. The script asks before it deletes `~/.config/opengestures` and before it removes the signing certificate. `--all` answers yes to both. It touches nothing else. To remove only the certificate, run `./scripts/remove-signing-cert.sh`.

## Security

- Releases are built by GitHub Actions from a tag, in a protected environment that needs the maintainer's approval. The app is signed with one self-signed OpenGestures Release certificate, so macOS keeps the Accessibility grant across updates, and the archive carries an Ed25519 signature. The in-app updater installs only archives with a valid signature for that exact version, containing exactly one OpenGestures.app with the same identifier, a newer version and an intact code signature. Release archives also carry a GitHub build provenance attestation (`gh attestation verify OpenGestures.zip --repo 01wil/OpenGestures`).
- `config.json` is executable. A `shellScript` or `appleScript` action runs with your user rights, and the app's Accessibility permission comes along. So shell script, AppleScript, Shortcut, file and URL actions only run after you approved them. What you set up in the settings window is approved by doing it. When one arrives any other way, for example from a dotfiles `git pull`, OpenGestures shows it in full and keeps it disabled until you click Allow. A program running as you could still edit the approvals file, so keep the config at mode 0600 and read the diff before you pull a shared config.
- It reads touches through Apple's private MultitouchSupport framework. Private APIs can change in any macOS update.

To report a vulnerability, see [SECURITY.md](SECURITY.md).

## Privacy

OpenGestures collects no telemetry. Its only network access is the update check: once a day, if Check for updates is on, it asks GitHub for the latest release, sending no identifier beyond what any web request carries (your IP address reaches GitHub). Downloads happen only when you click Install. It needs one permission, Accessibility, to move and focus windows and to send the key presses and clicks your gestures ask for. With Ignore taps while typing on, it notes when a key was pressed, never which. It does not log or store what you do on the trackpad.

## How it works

OpenGestures reads raw touches from the trackpad through Apple's private MultitouchSupport framework, the same source other gesture tools use. A recognizer turns those touches into gestures, the config decides which binding applies, and an action runs. Because the framework is private, a macOS update can break it. If gestures stop working after an update, please open an issue. See [ARCHITECTURE.md](ARCHITECTURE.md) for the details.

## Credits

Window switching and moving windows between displays are adapted from [Vorssaint](https://github.com/vorssaint/vorssaint-utils), which is GPL-3.0-or-later. OpenGestures is inspired by tools like BetterTouchTool. It is an independent project and is not affiliated with or endorsed by them.

## Contributing

Bug reports, fixtures of gestures that misbehave, and pull requests are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md).

## License

GPL-3.0-or-later. See [LICENSE](LICENSE).
