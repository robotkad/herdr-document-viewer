import AppKit
import WebKit

/// Borderless window that can take the keyboard so the page scrolls with
/// arrows, space and Page Down.
final class PreviewWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

/// Renders an HTML file in a WebKit view placed over the body of the open
/// Herdr dialog, under the header Herdr draws. It follows the Herdr window and
/// hides when another app is in front.
final class ReportPreview: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private let file: URL
    private let overlayId: String
    private let pidFile: String
    private let widthShare: CGFloat
    private let heightShare: CGFloat
    private let headerHeight: CGFloat = 42
    private var window: PreviewWindow?
    private var browser: WKWebView?
    private var timer: Timer?
    private var lastFrame: NSRect = .zero
    private var zoom: CGFloat = 1
    private var previousApp: NSRunningApplication?
    private var closing = false
    private var ticks = 0

    init(file: URL, overlayId: String, pidFile: String, widthShare: CGFloat, heightShare: CGFloat, zoom: CGFloat) {
        self.file = file
        self.overlayId = overlayId
        self.pidFile = pidFile
        self.widthShare = widthShare
        self.heightShare = heightShare
        self.zoom = zoom
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        previousApp = NSRunningApplication.runningApplications(withBundleIdentifier: "dev.herdr.app").first

        let panel = PreviewWindow(contentRect: .zero, styleMask: [.borderless], backing: .buffered, defer: false)
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false
        panel.level = .floating
        panel.isReleasedWhenClosed = false
        panel.delegate = self
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]

        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        let web = WKWebView(frame: .zero, configuration: config)
        web.wantsLayer = true
        web.layer?.cornerRadius = 8
        web.layer?.masksToBounds = true
        web.layer?.maskedCorners = [.layerMinXMinYCorner, .layerMaxXMinYCorner]
        web.autoresizingMask = [.width, .height]
        panel.contentView = web
        browser = web
        web.loadFileURL(file, allowingReadAccessTo: file.deletingLastPathComponent())

        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, event.window === self.window else { return event }
            if event.keyCode == 53 {
                self.closePreview()
                return nil
            }
            if event.modifierFlags.contains(.command),
               event.charactersIgnoringModifiers?.lowercased() == "w" {
                self.closePreview()
                return nil
            }
            return event
        }

        window = panel
        ProcessInfo.processInfo.disableAutomaticTermination("HTML preview is open")
        track()
        let t = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in self?.track() }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    /// The Herdr window on screen, in CG coordinates (top-left origin).
    private func herdrBounds() -> CGRect? {
        let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
        var best: CGRect?
        for info in list {
            guard (info[kCGWindowOwnerName as String] as? String) == "Herdr",
                  (info[kCGWindowLayer as String] as? Int) == 0,
                  let b = info[kCGWindowBounds as String] as? [String: Any] else { continue }
            let x = (b["X"] as? NSNumber)?.doubleValue ?? 0
            let y = (b["Y"] as? NSNumber)?.doubleValue ?? 0
            let w = (b["Width"] as? NSNumber)?.doubleValue ?? 0
            let h = (b["Height"] as? NSNumber)?.doubleValue ?? 0
            guard w >= 300, h >= 200 else { continue }
            let r = CGRect(x: x, y: y, width: w, height: h)
            if best == nil || r.width * r.height > best!.width * best!.height {
                best = r
            }
        }
        return best
    }

    private func readZoom() {
        let env = ProcessInfo.processInfo.environment
        let home = env["HERDR_APP_HOME"] ?? (NSHomeDirectory() + "/.config/herdr-app")
        guard let data = FileManager.default.contents(atPath: home + "/settings.json"),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let z = obj["zoom"] as? NSNumber, z.doubleValue > 0 else { return }
        zoom = CGFloat(z.doubleValue)
    }

    private func debug(_ msg: String) {
        guard ProcessInfo.processInfo.environment["HERDR_PREVIEW_DEBUG"] != nil else { return }
        let line = "\(Date().timeIntervalSince1970) \(msg)\n"
        if let data = line.data(using: .utf8) {
            let path = "/tmp/herdr-preview-debug.log"
            if let h = FileHandle(forWritingAtPath: path) { h.seekToEndOfFile(); h.write(data); h.closeFile() }
            else { FileManager.default.createFile(atPath: path, contents: data) }
        }
    }

    private func track() {
        guard let panel = window else { return }
        ticks += 1
        if ticks % 10 == 0 { readZoom() }

        let front = NSWorkspace.shared.frontmostApplication
        let frontIsSelf = front?.processIdentifier == ProcessInfo.processInfo.processIdentifier
        let frontIsHerdr = front?.bundleIdentifier == "dev.herdr.app"

        guard let cg = herdrBounds(), frontIsSelf || frontIsHerdr else {
            debug("hide cg=\(String(describing: herdrBounds())) self=\(frontIsSelf) herdr=\(frontIsHerdr)")
            if panel.isVisible { panel.orderOut(nil) }
            return
        }

        let screenHeight = NSScreen.screens.first?.frame.height ?? 0
        let host = NSRect(x: cg.minX, y: screenHeight - cg.maxY, width: cg.width, height: cg.height)
        let dw = host.width * widthShare
        let dh = host.height * heightShare
        let dialog = NSRect(x: host.midX - dw / 2, y: host.midY - dh / 2, width: dw, height: dh)
        let contentTop = (1 + headerHeight) * zoom
        let inset: CGFloat = 1
        let top = dialog.maxY - contentTop
        let frame = NSRect(
            x: dialog.minX + inset,
            y: dialog.minY + inset,
            width: dw - 2 * inset,
            height: max(0, top - dialog.minY - inset)
        )
        if frame != lastFrame, frame.width > 0, frame.height > 0 {
            panel.setFrame(frame, display: true)
            lastFrame = frame
        }
        debug("cg=\(cg) frame=\(frame) visible=\(panel.isVisible) key=\(panel.isKeyWindow)")
        if !panel.isVisible {
            panel.makeKeyAndOrderFront(nil)
            if let web = browser { panel.makeFirstResponder(web) }
            NSApp.activate(ignoringOtherApps: true)
        }
    }

    private func closeOverlayInHerdr() {
        let env = ProcessInfo.processInfo.environment
        let bin = env["HERDR_APP_BIN"] ?? (NSHomeDirectory() + "/.local/bin/herdr-app")
        guard FileManager.default.isExecutableFile(atPath: bin) else { return }
        let task = Process()
        task.executableURL = URL(fileURLWithPath: bin)
        task.arguments = ["do", "overlay.close", "--id", overlayId]
        task.standardOutput = FileHandle.nullDevice
        task.standardError = FileHandle.nullDevice
        try? task.run()
    }

    private func cleanup() {
        if closing { return }
        closing = true
        timer?.invalidate()
        timer = nil
        try? FileManager.default.removeItem(atPath: pidFile)
        ProcessInfo.processInfo.enableAutomaticTermination("HTML preview is open")
        previousApp?.activate()
        NSApp.terminate(nil)
    }

    private func closePreview() {
        closeOverlayInHerdr()
        cleanup()
    }

    func windowWillClose(_ notification: Notification) {
        cleanup()
    }
}

let args = CommandLine.arguments
guard args.count == 5 else { exit(2) }
let file = URL(fileURLWithPath: args[1])
guard ["html", "htm"].contains(file.pathExtension.lowercased()),
      FileManager.default.isReadableFile(atPath: file.path),
      let zoom = Double(args[4]) else { exit(2) }

let application = NSApplication.shared
application.setActivationPolicy(.accessory)
let preview = ReportPreview(
    file: file,
    overlayId: args[2],
    pidFile: args[3],
    widthShare: 0.8,
    heightShare: 0.85,
    zoom: CGFloat(zoom)
)
application.delegate = preview
application.run()
