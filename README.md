# Drift

Drift plays animated GIFs as desktop backgrounds. The Mac version is a native SwiftUI app; Windows and Linux share a PySide interface with platform-specific desktop placement.

## Build and run

Requirements: macOS 13 or later and Xcode Command Line Tools.

```sh
swift build -c release
swift run
```

Choose a GIF in the app. Use **Play** to resume it and the stop button to pause it. The image fills each screen while preserving its aspect ratio (cropped to fill).

To package the release executable as a basic `.app` bundle:

```sh
./package-app.sh
```

This creates `build/Drift.app`; drag it to Applications to keep it. This locally built app is unsigned, so macOS may ask you to approve opening it.

The app includes a custom Drift icon. To regenerate the native icon resource from its vector artwork, run `sh scripts/make-icon.sh` before packaging.

## Windows and Linux

The cross-platform desktop build is in `python/` and uses PySide6. Windows places the GIF behind desktop icons. Linux currently supports X11 sessions; Wayland does not provide a universal desktop-layer API, so animated wallpaper placement is not available there.

Tagged GitHub releases (`v*`) build and attach a Mac app ZIP, a Windows x64 ZIP, and a Linux x86_64 tarball. The Linux and Windows builds are packaged with PyInstaller.

## Notes

Drift decodes GIF frames locally with Apple's ImageIO framework. It does not upload or copy the selected GIF. The desktop-level window behavior can vary across macOS versions and Spaces; if the wallpaper disappears after a display or Space change, reopen Drift and press **Play**.
