# Security policy

## Supported versions

Only the latest release gets fixes. Releases are on GitHub Releases; you can also build from source.

## Reporting a vulnerability

Use GitHub private vulnerability reporting: open the Security tab of [github.com/01wil/OpenGestures](https://github.com/01wil/OpenGestures) and choose "Report a vulnerability". Please do not open a public issue for a security problem. I will answer as soon as I can, but this is a spare-time project, so I can't promise a deadline.

## Threat model

- The config file can run code. `~/.config/opengestures/config.json` can hold shell scripts and AppleScript that run as your user, with OpenGestures' Accessibility permission. Keep it at mode 0600 and review changes from shared configs.
- Because of that, a shell script, AppleScript, Shortcut, file or URL action does not run until you approved that exact action on that exact gesture, modifier keys and apps. Moving it to another gesture or making it global asks again. What you change in the gesture editor counts as approved. Switching a gesture on does not. Anything that arrives any other way (a text editor, `git pull`, a copied file) is shown in a dialog and stays disabled until you click Allow. The dialog shows every waiting action in full, with invisible and text-direction characters written out as escapes such as `\u{202E}`. The approvals are hashes in `~/Library/Application Support/OpenGestures/approved.json` (folder mode 0700), never in the config. Approvals for gestures that no longer exist are dropped when the app saves the config. This protects you from a dotfiles or shared config changing under you. It does not protect against a program running as you: it can edit the approvals file too.
- No telemetry. The only network access is the update check: at most once a day, if Check for updates is on, a GET to `api.github.com/repos/01wil/OpenGestures/releases/latest` with the User-Agent `OpenGestures` and no other identifier, and the download when you click Install.
- The update channel. Releases are built by GitHub Actions in a protected `release` environment that needs the maintainer's approval, signed with one self-signed "OpenGestures Release" certificate (its leaf hash is pinned in the workflow) and packaged with an Ed25519 signature over `OpenGestures <version>\n<sha256 of the zip>\n`. The updater accepts only HTTPS URLs on GitHub's hosts, checks that signature against the public key built into the running app before unpacking, refuses anything but exactly one `OpenGestures.app` with the same bundle identifier and a newer version, and verifies its code signature before swapping it in. Release notes are shown as plain text. An attacker who controls the GitHub repository but not the Ed25519 key cannot get an update installed. A leaked key cannot be revoked (the certificate is self-signed); the remedy is a new key in a release signed by the old one, after which every user grants Accessibility once more.
- The build is signed with the hardened runtime. For builds from source, the optional local signing certificate is self-signed and trusted for your user only. Its private key stays in your login keychain and is not pre-authorised for `codesign`, so each build asks for your password.
- While a gesture of three or more fingers is bound and on the trackpad, an active event tap drops scroll, zoom and page-swipe events so apps don't react too. It is switched off the rest of the time, so ordinary scrolling never passes through OpenGestures. With Ignore taps while typing on, a key-down monitor records when a key was pressed, never which.
- The app reads touches through Apple's private MultitouchSupport framework, which a macOS update can change.
- Out of scope: an attacker who already runs code as you, or who has physical access to an unlocked Mac.
