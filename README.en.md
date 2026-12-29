<p align="center"><img src="docs/presentation-vague-en.jpg" width="100%" alt="A surfer on a wave, circled in red with Screen Pen: You circle it. It keeps going."></p>

<p align="center"><img src="docs/icon.png" width="96" alt="Screen Pen icon"></p>

<h1 align="center">Screen Pen</h1>

<p align="center"><b>Draw on your Mac screen, without stopping what runs under it.</b><br>
<a href="README.md">Lire en français</a></p>

A free and open source native Mac app: a small floating toolbar to draw over any screen, capture a zone and record the screen. The app underneath keeps the focus, so a video, a call or a demo keeps running while you annotate.

Built entirely with Claude Code, by an entrepreneur who does not code. Used every day for my demos and training sessions.

<p align="center"><a href="https://github.com/RomainLegeais444/screen-pen/releases/latest/download/Screen-Pen.dmg"><b>⬇ Download Screen Pen for Mac</b></a><br>
Free, macOS 15 or later, Apple silicon or Intel. <a href="#install">How to install it</a></p>

<p align="center"><img src="docs/demo.gif" width="100%" alt="Demo: pen, arrow, highlighter, rectangle, temporary stroke, text, undo and capture"></p>

<p align="center"><a href="docs/demo.mp4">Watch the demo in high definition (40 seconds)</a></p>

## What it does

<p align="center"><img src="docs/presentation-ici-en.png" width="100%" alt="Look here, circled in red with an arrow, and the Screen Pen toolbar"></p>

1. **Draw over anything**: pen, highlighter, line, arrow, rectangle, circle and text. Hold Shift for straight lines, squares and perfect circles.
2. **Point without leaving marks**: the temporary stroke fades out by itself, after two seconds by default (adjustable, see 12), like a laser pointer.
3. **Nothing gets interrupted**: the drawing layer never takes the focus, the video or demo underneath keeps running.
4. **Undo instead of erase**: ⌘Z removes the last stroke, the trash clears everything.
5. **Capture**: drag over a zone, or click once for the whole screen. A thumbnail shows up in the corner, the image is saved and copied to the clipboard.
6. **Record the screen with sound**: Mac audio is always recorded, your voice too when the microphone is on. Draw while it records, click the red timer on the toolbar to stop, the video lands in `~/Movies/Screen Pen`.
7. **Zoom in on a detail**: the magnifier follows the mouse, set beside it so the pointer hides nothing, and enlarges what is under it, drawings included (×1.5 to ×4, ⌃⌥ + scroll wheel). It shows in recordings, not in captures.
8. **Folded toolbar**: fold it down to your favorite tools, picked from the pencil icon menu.
9. **Show the pointer**: a coloured ring surrounds the mouse, to find it at a glance (⌃⌥H).
10. **Spotlight**: the screen darkens, except a circle around the mouse (⌃⌥P).
11. **Whiteboard**: a white background to draw or explain on a blank page (⌃⌥B). It turns off when you go back to the mouse, so clicks reach the apps underneath.
12. **Ink duration**: the laser stroke fades after 1, 2, 4 or 8 seconds, set in the pencil icon menu.

The toolbar never shows up in your captures or recordings.

<p>
<img src="docs/exemple-annotations.png" alt="An annotated dashboard: circled figure, highlighted line, arrow, text and rectangle" width="49%">
<img src="docs/exemple-loupe.png" alt="The round magnifier enlarges the circled figure" width="49%">
<img src="docs/exemple-enregistrement.png" alt="Recording in progress: red timer on the toolbar while a figure gets circled" width="49%">
<img src="docs/exemple-capture.png" alt="The capture thumbnail in the corner of the screen" width="49%">
<img src="docs/exemple-spotlight.png" alt="The screen darkens except around the mouse, circled by a red ring" width="49%">
<img src="docs/exemple-tableau.png" alt="A diagram drawn on the whiteboard" width="49%">
</p>

<p align="center"><img src="docs/toolbar.png" width="100%" alt="The full Screen Pen toolbar"></p>

A 2 MB app, 9 Swift files, no dependencies. 35 automated tests.

## Shortcuts

| Shortcut | Action |
|---|---|
| **⌃⌥D** | Draw, or go back to the mouse |
| **⌃⌥S** | Capture |
| **⌃⌥R** | Start or stop recording |
| **⌃⌥C** | Clear everything |
| **⌃⌥L** | Turn the magnifier on or off |
| **⌃⌥H** | Turn the cursor ring on or off |
| **⌃⌥P** | Turn the spotlight on or off (screen dimmed except around the mouse) |
| **⌃⌥B** | Turn the whiteboard on or off (Esc to leave) |
| **⌃⌥ + scroll wheel** | Change the magnifier zoom |
| **⌘Z** | Turn the magnifier off, otherwise undo the last stroke |
| **Esc** | Back to the mouse, turn off the magnifier, ring, spotlight and whiteboard |

⌘Z is only taken while you draw or the magnifier is on, Esc also while the ring, spotlight or whiteboard is on: the rest of the time, your other apps keep them. Shortcuts work on AZERTY and QWERTY keyboards.

## Install

<p align="center"><img src="docs/presentation-peinture-en.jpg" width="100%" alt="A white paint stroke pours out of a laptop screen: Draw on your screen."></p>

No Terminal, five steps.

1. **Download** [Screen-Pen.dmg](https://github.com/RomainLegeais444/screen-pen/releases/latest/download/Screen-Pen.dmg), then open it.
2. **Drag** Screen Pen onto the Applications folder next to it.
3. **Open** Screen Pen from Applications. macOS shows a warning and refuses: this is expected, click "Done" (not "Move to Trash").
4. **Allow it once**: Apple menu, System Settings, "Privacy & Security". Scroll down to "Security", click "Open Anyway", then type your Mac password. The button stays there for about an hour after step 3.
5. The toolbar appears: you are ready.

Why the warning? The app is free and has not gone through Apple's paid verification. Its code is public: read it here, or build it yourself (see below). [Apple's help on this step](https://support.apple.com/guide/mac-help/mh40616/mac).

**Update**: quit Screen Pen from the pencil icon, then repeat steps 1 to 4 and replace the old one. **Uninstall**: quit it and move it to the Trash.

On first use, macOS asks for the **Screen Recording** permission, and for the **Microphone** if you turn it on. There is no Dock icon: everything is set from the pencil icon in the menu bar (show or hide the toolbar, favorites, folders, launch at login, quit).

### Build it yourself (developers)

Requirements: macOS 15 or later, and Xcode 26 or later (for Swift 6 and the icon compiler).

```bash
git clone https://github.com/RomainLegeais444/screen-pen.git
cd screen-pen
./build.sh
open "/Applications/Screen Pen.app"
```

`./build.sh` compiles the app, signs it and installs it in Applications. `./build.sh --no-install` only builds it into `build/`. `./build.sh --dmg` makes the downloadable file.

## Good to know

1. **Nothing leaves your Mac**: the app has no network code. Captures go to `~/Pictures/Screen Pen`, recordings to `~/Movies/Screen Pen`, nothing else is stored.
2. **Sensitive screens**: copying captures to the clipboard can be turned off from the pencil icon menu.
3. **No keyboard permission**: shortcuts are registered one by one, with no Accessibility or Input Monitoring access. Nothing logs your keystrokes.
4. **Keep permissions between builds**: without a certificate, the app is signed ad hoc and macOS asks for Screen Recording again after each build. Create once, in Keychain Access, a self-signed "Code Signing" certificate named `Screen Pen Local Signing`: `build.sh` picks it up by itself.
5. **How it was built**: plain Swift and AppKit, ScreenCaptureKit for images and video, no Xcode project. This is the method I teach (in French): [claude-code-entrepreneur-fr](https://github.com/RomainLegeais444/claude-code-entrepreneur-fr).

## License

MIT. By Romain Legeais, Liberum Studio.
