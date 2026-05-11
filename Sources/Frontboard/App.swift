import SwiftUI
import AppKit
import KeyboardShortcuts

extension KeyboardShortcuts.Name {
    static let removeBackground = Self("removeBackground", default: .init(.b, modifiers: [.control, .option, .command]))
}

@main
enum FrontboardMain {
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.run()
    }
}

enum IconState { case idle, processing, success, failure }

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private let remover = BackgroundRemover()
    private var isProcessing = false
    private var pulseTimer: Timer?
    private var pulsePhase = 0
    private var revertTask: Task<Void, Never>?
    private var settingsWindow: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        setIcon(.idle)

        let menu = NSMenu()
        let runItem = NSMenuItem(title: "Remove Background from Clipboard", action: #selector(runFromMenu), keyEquivalent: "")
        runItem.target = self
        menu.addItem(runItem)
        menu.addItem(.separator())
        let settingsItem = NSMenuItem(title: "Settings…", action: #selector(openSettings), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(settingsItem)
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Quit Frontboard", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        statusItem.menu = menu

        KeyboardShortcuts.onKeyUp(for: .removeBackground) { [weak self] in
            self?.run()
        }
    }

    private func setIcon(_ state: IconState) {
        guard let button = statusItem.button else { return }
        pulseTimer?.invalidate()
        pulseTimer = nil
        button.alphaValue = 1.0

        switch state {
        case .idle:
            button.image = NSImage(systemSymbolName: "square.slash.fill", accessibilityDescription: "Frontboard")
        case .processing:
            button.image = NSImage(systemSymbolName: "square.slash.fill", accessibilityDescription: "Frontboard – working")
            pulsePhase = 0
            pulseTimer = Timer.scheduledTimer(withTimeInterval: 0.08, repeats: true) { [weak self] _ in
                guard let self, let button = self.statusItem.button else { return }
                self.pulsePhase = (self.pulsePhase + 1) % 30
                let t = Double(self.pulsePhase) / 30.0
                button.alphaValue = 0.4 + 0.6 * (0.5 - 0.5 * cos(2 * .pi * t))
            }
        case .success:
            button.image = NSImage(systemSymbolName: "checkmark.circle.fill", accessibilityDescription: "Frontboard – done")
        case .failure:
            button.image = NSImage(systemSymbolName: "xmark.circle.fill", accessibilityDescription: "Frontboard – failed")
        }
    }

    private func flash(_ state: IconState, then revertAfter: Duration = .milliseconds(900)) {
        setIcon(state)
        revertTask?.cancel()
        revertTask = Task { [weak self] in
            try? await Task.sleep(for: revertAfter)
            if Task.isCancelled { return }
            await MainActor.run { self?.setIcon(.idle) }
        }
    }

    @objc private func runFromMenu() { run() }

    @objc private func openSettings() {
        if settingsWindow == nil {
            let hosting = NSHostingController(rootView: SettingsView())
            let window = NSWindow(contentViewController: hosting)
            window.title = "Frontboard Settings"
            window.styleMask = [.titled, .closable]
            window.isReleasedWhenClosed = false
            window.center()
            settingsWindow = window
        }
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.makeKeyAndOrderFront(nil)
        settingsWindow?.orderFrontRegardless()
    }

    private func run() {
        guard !isProcessing else { return }
        guard let image = readImageFromPasteboard() else {
            flash(.failure)
            return
        }
        isProcessing = true
        revertTask?.cancel()
        setIcon(.processing)

        Task.detached(priority: .userInitiated) { [weak self] in
            let result = await self?.remover.remove(image: image)
            await MainActor.run {
                guard let self else { return }
                self.isProcessing = false
                if let result {
                    writeImageToPasteboard(result)
                    self.flash(.success)
                } else {
                    self.flash(.failure)
                }
            }
        }
    }

}

private func readImageFromPasteboard() -> NSImage? {
    let pb = NSPasteboard.general
    if let image = NSImage(pasteboard: pb) { return image }
    if let data = pb.data(forType: .tiff), let img = NSImage(data: data) { return img }
    if let data = pb.data(forType: .png), let img = NSImage(data: data) { return img }
    if let urls = pb.readObjects(forClasses: [NSURL.self]) as? [URL],
       let url = urls.first,
       let img = NSImage(contentsOf: url) {
        return img
    }
    return nil
}

private func writeImageToPasteboard(_ image: NSImage) {
    guard let tiff = image.tiffRepresentation,
          let rep = NSBitmapImageRep(data: tiff),
          let png = rep.representation(using: .png, properties: [:]) else { return }
    let pb = NSPasteboard.general
    pb.clearContents()
    pb.setData(png, forType: .png)
    pb.setData(tiff, forType: .tiff)
}
