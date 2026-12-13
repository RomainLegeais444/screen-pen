<p align="center"><img src="docs/icon.png" width="128" alt="Screen Pen icon"></p>

<h1 align="center">Screen Pen</h1>

<p align="center">Draw on your Mac screen without stopping what is running under it.<br>A small floating toolbar to annotate, capture and record, for demos, calls and tutorials.</p>

<p align="center"><img src="docs/toolbar.png" width="634" alt="The Screen Pen toolbar"></p>

## What it does

- **Draw over anything**: pen, highlighter, line, arrow, rectangle, circle and text. Hold Shift for straight lines, squares and perfect circles.
- **Temporary stroke**: a laser-like stroke that fades out by itself after two seconds.
- **Nothing gets interrupted**: the app under the drawing keeps the focus, so a video, a call or a live demo keeps running while you draw.
- **Undo instead of erase**: ⌘Z removes the last stroke, the trash clears everything.
- **Capture**: drag a zone, or click once for the whole screen. A thumbnail shows up in the corner, the image is saved and copied to the clipboard.
- **Record the screen**: with or without your microphone, Mac sound included, with a timer on the toolbar.
- **Folded mode**: fold the toolbar down to your favorite tools, picked from the menu bar icon.
- The toolbar never shows up in your captures or recordings.

## Shortcuts

| Shortcut | Action |
|---|---|
| ⌃⌥D | Draw, or go back to the mouse |
| ⌃⌥S | Capture |
| ⌃⌥R | Start or stop recording |
| ⌃⌥C | Clear all drawings |
| ⌘Z | Undo the last stroke (while drawing) |
| Esc | Back to the mouse |

⌘Z and Esc are only taken while you draw, so other apps keep them the rest of the time. Shortcuts work on AZERTY and QWERTY keyboards.

## Install

Requirements: macOS 15 or later, and Xcode 26 or later (for Swift 6 and the icon compiler).

```bash
git clone https://github.com/romainliberium/screen-pen.git
cd screen-pen
./build.sh
open "/Applications/Screen Pen.app"
```

`./build.sh` compiles the app, signs it and installs it in `/Applications`. Use `./build.sh --no-install` to only build it into `build/`.

The first time you capture or record, macOS asks for the **Screen Recording** permission, and for the **Microphone** if it is on. There is no Dock icon: the pencil icon in the menu bar holds the settings (show or hide the toolbar, favorites, folders, launch at login, quit).

### Keeping permissions between builds

Without a signing certificate, the app is signed ad hoc and macOS asks for the Screen Recording permission again after each build. To avoid that, create a self-signed code signing certificate named `Screen Pen Local Signing` in Keychain Access (Certificate Assistant, then Create a Certificate, type Code Signing). `build.sh` uses it automatically when it exists.

## Privacy

- No network code: Screen Pen never connects to the internet and sends nothing anywhere.
- Captures go to `~/Pictures/Screen Pen`, recordings to `~/Movies/Screen Pen`. Nothing else is stored.
- Copying captures to the clipboard can be turned off from the menu bar icon, for sensitive screens.
- Global shortcuts are registered one by one: no Accessibility or Input Monitoring permission, no keyboard logging.
- The app is signed with the hardened runtime, so other processes cannot inject code into it.

## Build from source

Plain Swift Package, AppKit only, no dependencies and no Xcode project. Screen capture and recording use ScreenCaptureKit.

```bash
swift test
```

| File | Role |
|---|---|
| `Sources/ScreenPen/Model.swift` | Tools, shapes, shared state |
| `Sources/ScreenPen/CanvasView.swift` | Drawing, text, zone selection |
| `Sources/ScreenPen/Toolbar.swift` | The toolbar, folded mode, timer |
| `Sources/ScreenPen/Capture.swift` | Capture and recording |
| `Sources/ScreenPen/Thumbnail.swift` | Capture thumbnail |
| `Sources/ScreenPen/AppDelegate.swift` | Overlays, shortcuts, menu bar |
| `Sources/ScreenPen/HotKeys.swift` | Global shortcuts |

## License

MIT, see [LICENSE](LICENSE). Made by Liberum Studio.
