# Manual test checklist

The parts `swift test` cannot reach. Run it on macOS 27 (the supported and tested version; the package builds on macOS 14 and later) with the built-in trackpad, and for the display steps, with two monitors. Start from a fresh clone.

## Build and first run

- [ ] From a fresh clone, follow only the README: `xcode-select --install` (if needed), then (optional) `./scripts/make-signing-cert.sh` (enter your login password when asked, and again at each build when `codesign` asks for the key, then click Allow, not Always Allow), `./scripts/build-app.sh` and `./scripts/install.sh`. OpenGestures.app appears in `~/Applications` and opens.
- [ ] The first-run screen explains Accessibility in one sentence and has a button that opens System Settings › Privacy & Security › Accessibility.
- [ ] Grant the permission. The screen changes to granted without restarting the app.
- [ ] A menu bar icon appears. Its menu has enable/pause, Settings… and Quit.

## Default gestures

Open three windows, two of them from different apps (say Safari, Notes and Terminal). Focus each in turn so they have a recent-use order.

- [ ] Swipe left with 4 fingers. The window you came from comes to the front, including when it belongs to another app.
- [ ] Swipe left again, slowly and quickly. Each swipe goes one window further back, through all open windows, and wraps around.
- [ ] Swipe right. It walks the other way, starting from the least recently used window.
- [ ] Mid-walk, click a window yourself. The walk ends, and the next left swipe goes back to the window the walk had reached, before your click.
- [ ] Swipe right with 4 fingers from a fresh start. The least recently used window comes to the front.
- [ ] Put a window on another Space and repeat. It is brought forward too.
- [ ] With two monitors, focus a window and hold ⌘ while swiping left with 4 fingers. The window moves to the previous display (the one to the left, wrapping around). It stays on screen and keeps its size, shrunk only if the new display is smaller.
- [ ] Hold ⌘ and swipe right with 4 fingers. The window moves to the next display.
- [ ] Make a window fill its screen, then move it. It fills the new screen.

## Actions

Add a binding for each in the settings window, with any gesture you like, and fire it.

- [ ] Keyboard shortcut: for example ⌘⇧4 opens the screenshot selection.
- [ ] Open app: opens or focuses the app.
- [ ] Open URL: the page opens in the default browser.
- [ ] Open file: the file opens in its default app.
- [ ] Run shell script: `touch /tmp/og-test` creates the file.
- [ ] Run AppleScript: `display notification "hi"` shows a notification.
- [ ] Run a Shortcut: a shortcut from the Shortcuts app runs.
- [ ] Media and system keys: play/pause, volume up and down, brightness up and down, Mission Control, App Exposé, Launchpad, show desktop each work.
- [ ] Mouse click: left, right and middle click land at the cursor.
- [ ] Move cursor to next display moves the pointer.
- [ ] Window layouts: maximize, center, both halves, top and bottom halves and the four quarters place the focused window correctly.
- [ ] Restore by repeating: apply a layout (say left half) to a window, then fire the same layout again. The window returns to its earlier size and position.
- [ ] Restore by dragging: apply a layout, then drag the window by its title bar. It regains its earlier size under the cursor.
- [ ] Snapped window: apply a layout to a Terminal window (it snaps to its character grid) and fire it again. It restores instead of re-applying.
- [ ] Adjust: an edge slide changes volume or brightness while you move, and stops when you lift.
- [ ] Each remaining gesture type (tap, pinch, rotate, TipTap, edge swipe, corner tap) triggers a binding.
- [ ] Force click: bind a 3-finger force click to ⌘⇥. A hard press with three fingers switches to the previous app, a normal 3-finger click does not, and a binding for a 3-finger tap does not fire as well.
- [ ] Corner force click: bind a bottom-right corner force click. A hard press with one finger in that corner fires it; a hard press in the middle does not, and a corner tap binding for the same corner does not fire as well.

## Modifiers and per-app bindings

- [ ] A binding with ⌘ does not fire without ⌘, and the binding without modifiers does not fire with ⌘ held.
- [ ] Add a binding for a gesture limited to one app. It fires with that app in front and does nothing elsewhere.
- [ ] Add a global binding for the same gesture and modifiers. The app binding fires in its app, the global one fires everywhere else.

## Config file

- [ ] `~/.config/opengestures/config.json` exists after first run and contains the default gestures, the ideas among them switched off.
- [ ] Open the file in a text editor, change a binding's action, and save. Within 2 seconds the new action runs, with no restart.
- [ ] Change a binding in the settings window. The file changes to match.
- [ ] Save broken JSON. The UI reports the error, the previous bindings keep working, and the file is not overwritten.
- [ ] Fix the file. The error clears and the new content applies.
- [ ] Set `XDG_CONFIG_HOME` to another folder, launch the app, and confirm it uses `$XDG_CONFIG_HOME/opengestures/config.json`.
- [ ] Copy the file to a fresh user account's `~/.config/opengestures/` and launch the app there. All bindings are restored.
- [ ] Replace the file with a symlink to a file elsewhere. Edits in the window and in the editor still work, and the link remains.

## Approval of actions from outside

- [ ] Add a shell-script binding in the settings window and fire it. It runs and no dialog appears.
- [ ] In a text editor, add a binding with a `shellScript` (for example `touch /tmp/og-test`) and save. A dialog lists it in full. Click Not now: the gesture does nothing, the row says "Waiting for approval", and the Gestures pane shows a banner with Review.
- [ ] Click Review… and Allow. The gesture works. Quit and relaunch: it still works, with no dialog.
- [ ] Change the script text in the editor. The dialog appears again for the new text.
- [ ] Add a plain window action in the editor. It works at once with no dialog.
- [ ] Put a script binding in the file with `"enabled": false`, then switch it on in the Gestures pane. The dialog appears with the full script, and the gesture does nothing until you click Allow.
- [ ] Put a script of more than 400 characters, followed by a second script binding, in the file. The dialog shows both scripts completely, scrolling if needed.
- [ ] Open a default binding in the editor and click Save without changing anything. Its name is still there in `config.json`. Change the name field and Save: the new name is stored.

## Settings window

- [ ] ⌘, opens it.
- [ ] Every pane fits without scrolling at the default size.
- [ ] Add a binding by choosing a gesture (or performing it), modifiers and an action.
- [ ] Bindings are grouped under Global and per app. Remove and disable work.
- [ ] Looks right in light mode and in dark mode.
- [ ] Advanced tuning is collapsed by default.
- [ ] The launch at login toggle works: log out and in, and the app starts.
- [ ] The menu bar icon can be hidden and shown again.
- [ ] Open the settings window: a second process, `OpenGestures --settings-helper`, shows it. Close the window and that process is gone; the menu bar app stays at its idle footprint (~20 MB) in Activity Monitor. Open it again: a new helper starts, on the last pane.

## Conflict warning

- [ ] In System Settings › Trackpad › More Gestures, set Swipe between full-screen apps to 4 fingers. With the default bindings enabled, OpenGestures shows a warning, and its button opens Trackpad settings.
- [ ] Turn the macOS gesture off or move it to 3 fingers. The warning goes away.
- [ ] Add a 5-finger swipe binding with macOS 4-finger swipes on. The warning mentions that macOS reacts to 5 fingers too.
- [ ] OpenGestures never changed a system setting.

## Permissions and sleep

- [ ] The Permissions pane has a collapsed "Stopped working after a rebuild?" help that opens by itself while access is missing, lists the remove-and-add steps, and its button opens Accessibility settings.
- [ ] Remove OpenGestures from the Accessibility list. The app shows it is missing, and gestures that need it do nothing.
- [ ] Add it back. It recovers without a restart.
- [ ] Put the Mac to sleep and wake it. Gestures work again.
- [ ] Connect a Magic Trackpad after launch. Gestures work on it.

## Rebuild

- [ ] Rebuild and reinstall with the default ad-hoc signature. If gestures stop, removing and re-adding the app in Accessibility restores them, as the README says.
- [ ] With the "OpenGestures Local Dev" certificate from `make-signing-cert.sh`, run `./scripts/build-app.sh` and `./scripts/install.sh` again. The Accessibility grant is kept and gestures work without re-adding the app.
- [ ] Run `./scripts/make-signing-cert.sh` a second time. It reports the certificate exists and creates no duplicate.
- [ ] Run `./scripts/install.sh` while the app is running. It quits, is replaced, and relaunches.

## Hardened runtime and uninstall

- [ ] `codesign -dvv build/OpenGestures.app` shows `flags=0x10000(runtime)`, and the built app starts and logs "engine started".
- [ ] Each `build-app.sh` run with the local certificate asks for your login password. Click Allow.
- [ ] `./scripts/remove-signing-cert.sh` removes the certificate; run it twice, the second run says nothing is left.
- [ ] `./scripts/uninstall.sh` quits the app, resets Accessibility, moves the app to the Trash, and asks before deleting the config folder and the certificate. Answering N keeps both.
- [ ] After the uninstall, OpenGestures is gone from the Accessibility list and from the login items.

## Idle load

- [ ] With no fingers on the trackpad, watch OpenGestures in Activity Monitor for one minute. CPU stays below 1%.

## 1.0 additions

New gestures and places

- [ ] Title bar: with the pointer on the empty part of a Finder or Safari title bar, 2-finger swipe left/right gives a half, up maximizes, down restores (after a snap) or minimizes, pinch out goes full screen. It acts on the window under the pointer even when another window is in front.
- [ ] Over Safari's tab strip, a 2-finger swipe still scrolls the tabs and nothing snaps.
- [ ] Chains: swipe left on a title bar, keep the fingers down, then up: top-left quarter, with a haptic tick. Same with 5 fingers anywhere (right, then down: bottom-right quarter).
- [ ] Dock: swipe up on an app's icon brings all its windows forward, including minimized ones; swipe down hides it, also when it is the front app.
- [ ] Menu bar (switch the idea on): 2-finger swipe left/right on an empty part of the menu bar walks windows; over a status icon nothing happens.
- [ ] Double tap, hold, 3-finger click, force swipe: bind one each and fire it; the single tap / plain force click still fires at once when no double tap / force swipe is bound for the same fingers.
- [ ] Screenshots: 5-finger click takes a screenshot, 5-finger force click starts a selection.

Polish

- [ ] In Safari with history, fast 4-finger swipes never go back a page; 2-finger scrolling right after feels normal.
- [ ] Edge slide for volume: the pointer stays where it was and moves again after lifting.
- [ ] Feedback: a label near the pointer names the action, then fades. Off in General: no label.
- [ ] Type in a text field and tap with 3 fingers within half a second: nothing. A second later: middle click.

Settings window

- [ ] Sidebar categories with counts; each row's drawing moves; ideas are dimmed with their switch off.
- [ ] Switching on "Next tab" (TipTap) while "Next track" (TipTap) is on asks to switch the other off.
- [ ] Editor: every token opens its menu and changes the drawing; "And Then…" adds a step; Perform It Instead draws your fingers live and fills in the gesture; Show Details shows the form.
- [ ] Light and dark, window resized small and large: nothing clipped.
- [ ] Welcome (About › Show Welcome…): the showcase cycles, the try-it step draws your fingers.

Updates and migration

- [ ] A 0.x config loads unchanged; the new gestures are present but off; What's New lists them once (not at login).
- [ ] General › Check Now shows "latest version" or the new version with Install.
- [ ] Install from an older CI build to a newer one keeps the Accessibility grant (once two CI releases exist).
- [ ] After a build signed differently (for example your own build to the download), OpenGestures shows the Turn Accessibility on again guide and closes it the moment access works.

## Full screen, TipTap and delete (2026-11-29)

- [ ] Put Safari in full screen. Pinch in with two fingers: it leaves full screen. Outside full screen the same pinch does nothing.
- [ ] In full screen, swipe left and right with five fingers: macOS moves to the desktop on the right and on the left. Outside full screen the swipes still snap halves.
- [ ] Play a YouTube video in a browser, pause it, then TipTap right with the pointer over Finder: Music skips to the next track (macOS asks once to let OpenGestures control Music).
- [ ] TipTap right with the pointer over a Safari or Brave window: next tab, even when that window was in the background.
- [ ] Swipe down with two fingers on a full-screen window's title bar (Restore size, or minimize): it leaves full screen.
- [ ] Delete a gesture from the editor and from the row's menu: both ask first.
- [ ] Make a gesture with a layout action: it appears under Window Layout and under Your Gestures.

## Two-finger TipTap (2026-11-29)

- [ ] Rest two fingers for a moment, tap with a third to their right: Music skips to the next song. Left: previous. Between them: play or pause.
- [ ] Do it several times without lifting the two resting fingers: each tap counts.
- [ ] With three-finger drag on: the tap doesn't click whatever is under the pointer.
- [ ] A quick three-finger tap is still a middle click.
- [ ] Over Safari, rest one finger and tap beside it: next or previous tab.
