# QuietFacet

[简体中文](README.md) · English

QuietFacet is a native macOS utility for Apple silicon Macs. It brings screenshots, Finder shortcuts, and display controls into one app. The app and Finder extension are written in Swift, and the app uses AppKit. Screenshot processing and text recognition run locally.

[Download for macOS (Apple silicon)](https://github.com/chp-dev-ai/quietfacet/releases/latest) · [All releases](https://github.com/chp-dev-ai/quietfacet/releases)

## Why QuietFacet

After switching to a MacBook as my main development machine, I wanted to adjust the brightness and volume of the Lenovo all-in-one I used as an external display, create files from the Finder context menu, open Terminal in the current folder, and take screenshots. I had been using BetterDisplay, NewFile, Shortcul, and eqMac for these tasks. I built QuietFacet to keep the actions I use every day in one lightweight app.

## Features

- **Screenshots.** Set shortcuts for Capture Region, Capture Window, full-screen capture, Fixed Size, the previous region, and Timed Capture. In the editor, add annotations, recognize Chinese or English text on-device, pin the image, or save it as PNG. The checkmark copies the finished image. Start a scrolling capture from the editor when the action is available.
- **Finder shortcuts.** Enable the QuietFacet Finder extension to create plain text, Markdown, Word, Excel, or PowerPoint files from the context menu in supported folders. You can also open Terminal in the target folder or copy its path. In Finder settings, preview the menu and choose which actions and templates appear.
- **External display brightness and volume.** Enable brightness key control for a compatible external display to dim it with F1 and brighten it with F2. Adjust volume using the panel slider or supported volume media keys. Compatible DDC/CI connections offer hardware volume control. The optional audio component provides software volume control for compatible displays.
- **External display HiDPI and display modes.** Set and remember a HiDPI preference for each external display, and switch resolutions and refresh rates. Connection color modes, ICC color profiles, HDR, and temporal dithering controls are available on supported configurations. Availability depends on the display, connection, and macOS version. See the [display configuration design](doc/design/display-configuration.md) and [hardware verification notes](doc/verification/macos-27.md).
- **Main window and menu bar.** Settings has Capture, Finder, Displays, and General pages. Choose the interface language, appearance, launch-at-login behavior, and what happens after a capture. Use the menu bar to adjust brightness, volume, and resolution. Global shortcuts remain available after you close Settings.

## Screenshots

The [interactive prototype](doc/design/interaction-prototype.html) uses sample data to demonstrate the four settings pages, screenshot editing, Finder shortcuts, and menu bar display controls. Jump to the [menu bar panel](doc/design/interaction-prototype.html#quick-menu), [screenshot editor](doc/design/interaction-prototype.html#quick-capture), or [Open in Terminal](doc/design/interaction-prototype.html#finder-terminal).

<details>
<summary>View the two design figures from the current AppKit build (Chinese)</summary>

![General settings with the four-page sidebar and app version](doc/design/settings.png)

![Region capture and markup, Finder preferences, and menu bar display controls](doc/design/workflows.png)

</details>

The main window’s Displays page shows F1/F2 brightness controls, the volume slider, resolution, and HiDPI options for an external display.

![QuietFacet Displays page in English, showing external display brightness, volume, and HiDPI controls](doc/images/main-window-en.png)

The screenshot editor uses the current AppKit interface with a sample canvas.

![Screenshot editor with a selection, style controls, and the action toolbar](doc/images/capture-editor-en.png)

Right-click an empty area in Finder and open **New File** to choose a template. The screenshot shows Plain Text, Markdown, Word, Excel, and PowerPoint in a temporary folder.

![English Finder context menu with the New File submenu expanded](doc/images/finder-context-menu-en.png)

The expanded menu bar panel shows controls for the selected display.

![English display control panel with brightness, volume, resolution, refresh rate, and color controls](doc/images/display-controls-en.png)

## Build and run from source

You need an Apple silicon Mac running macOS 27 or later and either Command Line Tools or Xcode 27 with Swift 6.4 and the macOS 27 SDK. The project uses Swift Package Manager and Swift 6 language mode.

From the repository root:

```sh
./Scripts/build-app.sh
open .build/Products/QuietFacet.app
```

The script builds an arm64 Release app with an embedded Finder Sync extension and a bundled audio component installer. It uses ad hoc signing by default. Grant screen recording access when macOS prompts you to do so. To use the Finder context menu, enable the QuietFacet Finder extension in System Settings.

## Tests and CI

With the full Xcode toolchain:

```sh
swift test --disable-xctest
```

With Command Line Tools, load the Swift Testing macro plug-in explicitly:

```sh
swift test --disable-xctest -Xswiftc -load-plugin-library \
  -Xswiftc "$(xcode-select -p)/usr/lib/swift/host/plugins/testing/libTestingMacros.dylib"
```

The [GitHub Actions workflow](.github/workflows/ci.yml) runs Swift tests, packages the app, and verifies nested signatures on an arm64 `xcode-27` runner with Xcode 27.2. The hosted runner skips two Vision OCR integration tests, which still run with the local commands above. Follow the [hardware verification notes](doc/verification/macos-27.md) for screen recording permissions, Finder menus, physical shortcuts, external display compatibility, and distribution signing.

## GitHub Releases

Successful CI runs build and verify an arm64 macOS DMG. Download `QuietFacet-<version>-local.dmg` from the run's Actions artifacts, open it, and drag QuietFacet into Applications.

Pushing a `vMAJOR.MINOR.PATCH` tag that matches the app version creates a GitHub release with the DMG attached. These builds use ad hoc signing and have yet to be notarized by Apple. To build the same kind of installer locally, run `./Scripts/package-release.sh --local-dmg`. See the [release verification notes](doc/verification/release.md) for distribution details.

## Project documentation

- [Requirements](doc/requirements.md) and [design figure notes](doc/design/prompts.md)
- [Logic design](doc/design/logic-design.md) and [implementation design](doc/design/development-design.md)
- [Development plan](doc/development-plan.md) and [release verification](doc/verification/release.md)
