import AppKit
import SwiftUI
import ImageIO
import UniformTypeIdentifiers

@main
struct DriftApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var model = WallpaperModel()

    var body: some Scene {
        WindowGroup {
            ContentView(model: model)
                .frame(minWidth: 620, minHeight: 500)
        }
        .windowResizability(.contentSize)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
    }
}

@MainActor
final class WallpaperModel: ObservableObject {
    @Published var selectedURL: URL?
    @Published var isRunning = false
    @Published var status = "Choose a GIF to get started"
    private let manager = WallpaperWindows()

    func chooseGIF() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.gif]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.message = "Choose an animated GIF for your desktop"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        selectedURL = url
        status = url.lastPathComponent
        start()
    }

    func start() {
        guard let url = selectedURL else { chooseGIF(); return }
        manager.show(url: url)
        isRunning = true
        status = "Animated wallpaper is running"
    }

    func stop() {
        manager.hide()
        isRunning = false
        status = "Wallpaper paused"
    }
}

struct ContentView: View {
    @ObservedObject var model: WallpaperModel

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.08, green: 0.11, blue: 0.19), Color(red: 0.16, green: 0.12, blue: 0.25)], startPoint: .topLeading, endPoint: .bottomTrailing)
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 12) {
                    Image(systemName: "sparkles.tv")
                        .font(.system(size: 25, weight: .medium))
                        .foregroundStyle(Color.cyan)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Drift").font(.system(size: 24, weight: .semibold, design: .rounded))
                        Text("A little motion for your desktop").font(.subheadline).foregroundStyle(.white.opacity(0.65))
                    }
                    Spacer()
                    Circle().fill(model.isRunning ? .green : .gray.opacity(0.6)).frame(width: 8, height: 8)
                    Text(model.isRunning ? "LIVE" : "PAUSED").font(.caption.weight(.bold)).tracking(1.1).foregroundStyle(.white.opacity(0.8))
                }
                .padding(.bottom, 24)

                ZStack {
                    RoundedRectangle(cornerRadius: 16).fill(Color.black.opacity(0.32))
                    VStack(spacing: 12) {
                        Image(systemName: model.isRunning ? "play.rectangle.fill" : "photo.on.rectangle.angled")
                            .font(.system(size: 40, weight: .light)).foregroundStyle(Color.cyan.opacity(0.9))
                        Text(model.selectedURL?.lastPathComponent ?? "Your desktop, in motion")
                            .font(.headline).lineLimit(1)
                        Text(model.isRunning ? "Your GIF is playing behind the desktop icons." : "Pick an animated GIF and Drift will place it behind your desktop icons.")
                            .font(.subheadline).foregroundStyle(.white.opacity(0.65)).multilineTextAlignment(.center)
                            .frame(maxWidth: 390)
                    }
                    .padding(28)
                }
                .frame(height: 220)

                HStack(spacing: 10) {
                    Label(model.status, systemImage: model.isRunning ? "waveform" : "info.circle")
                        .font(.caption).foregroundStyle(.white.opacity(0.65)).lineLimit(1)
                    Spacer()
                }
                .padding(.top, 14).padding(.bottom, 22)

                HStack(spacing: 12) {
                    Button(action: model.chooseGIF) {
                        Label("Choose GIF", systemImage: "plus").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(DriftButtonStyle(primary: true))
                    Button(action: model.start) {
                        Label("Play", systemImage: "play.fill").frame(maxWidth: .infinity)
                    }
                    .buttonStyle(DriftButtonStyle(primary: false)).disabled(model.selectedURL == nil)
                    Button(action: model.stop) {
                        Image(systemName: "stop.fill").frame(width: 48)
                    }
                    .buttonStyle(DriftButtonStyle(primary: false)).help("Pause animated wallpaper")
                }

                HStack(spacing: 8) {
                    Image(systemName: "lightbulb").foregroundStyle(.yellow)
                    Text("Tip: use a wide, high-resolution GIF for the best fit.")
                        .foregroundStyle(.white.opacity(0.55))
                    Spacer()
                    Text("GIF support · All displays").foregroundStyle(.white.opacity(0.4))
                }
                .font(.caption).padding(.top, 20)
            }
            .padding(28)
        }
        .preferredColorScheme(.dark)
    }
}

struct DriftButtonStyle: ButtonStyle {
    var primary: Bool
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .semibold))
            .padding(.vertical, 12)
            .foregroundStyle(primary ? Color.black : Color.white)
            .background(primary ? Color.cyan : Color.white.opacity(0.1), in: RoundedRectangle(cornerRadius: 10))
            .opacity(configuration.isPressed ? 0.75 : 1)
    }
}

@MainActor
final class WallpaperWindows {
    private var windows: [NSWindow] = []

    func show(url: URL) {
        hide()
        for screen in NSScreen.screens {
            let view = AnimatedGIFView(frame: NSRect(origin: .zero, size: screen.frame.size))
            view.load(url: url)
            let window = NSWindow(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false, screen: screen)
            window.isOpaque = true
            window.backgroundColor = .black
            window.hasShadow = false
            window.ignoresMouseEvents = true
            window.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopWindow)) - 1)
            window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
            window.contentView = view
            window.orderBack(nil)
            windows.append(window)
        }
    }

    func hide() {
        windows.forEach {
            ($0.contentView as? AnimatedGIFView)?.stop()
            $0.orderOut(nil)
        }
        windows.removeAll()
    }
}

@MainActor
final class AnimatedGIFView: NSView {
    private var frames: [CGImage] = []
    private var durations: [TimeInterval] = []
    private var frameIndex = 0
    private var timer: Timer?

    func load(url: URL) {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return }
        let count = CGImageSourceGetCount(source)
        for index in 0..<count {
            guard let image = CGImageSourceCreateImageAtIndex(source, index, nil) else { continue }
            frames.append(image)
            let props = CGImageSourceCopyPropertiesAtIndex(source, index, nil) as? [CFString: Any]
            let gif = props?[kCGImagePropertyGIFDictionary] as? [CFString: Any]
            let delay = (gif?[kCGImagePropertyGIFUnclampedDelayTime] as? NSNumber)?.doubleValue
                ?? (gif?[kCGImagePropertyGIFDelayTime] as? NSNumber)?.doubleValue ?? 0.1
            durations.append(max(delay, 0.02))
        }
        needsDisplay = true
        scheduleNextFrame()
    }

    override func draw(_ dirtyRect: NSRect) {
        guard !frames.isEmpty else { NSColor.black.setFill(); dirtyRect.fill(); return }
        let image = frames[min(frameIndex, frames.count - 1)]
        let sourceSize = NSSize(width: image.width, height: image.height)
        let scale = max(bounds.width / sourceSize.width, bounds.height / sourceSize.height)
        let target = NSRect(x: (bounds.width - sourceSize.width * scale) / 2,
                            y: (bounds.height - sourceSize.height * scale) / 2,
                            width: sourceSize.width * scale, height: sourceSize.height * scale)
        NSGraphicsContext.current?.cgContext.interpolationQuality = .high
        NSGraphicsContext.current?.cgContext.draw(image, in: target)
    }

    private func scheduleNextFrame() {
        guard frames.count > 1 else { return }
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: durations[frameIndex], repeats: false) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.frameIndex = (self.frameIndex + 1) % self.frames.count
                self.needsDisplay = true
                self.scheduleNextFrame()
            }
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }
}
