import SwiftUI

@main
struct PRBar: App {
    @NSApplicationDelegateAdaptor(StatusController.self) private var controller

    var body: some Scene {
        Settings { EmptyView() }
    }
}

@MainActor
final class StatusController: NSObject, NSApplicationDelegate {
    private let monitor = Monitor()
    private let panel = MenuPanel()
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private var polling: Task<Void, Never>?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        Assets.registerFonts()
        let content = Panel(monitor: monitor)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .onGeometryChange(for: CGSize.self, of: { $0.size }) { [weak self] size in
                guard let self, panel.isVisible else { return }
                positionPanel(size: size)
            }
        let host = NSHostingView(rootView: content)
        host.sizingOptions = [.intrinsicContentSize]
        panel.contentView = host
        item.button?.target = self
        item.button?.action = #selector(toggle)
        updateButton()
        scheduleRefresh()
    }

    @objc private func toggle() {
        if panel.isVisible {
            panel.orderOut(nil)
        } else if let content = panel.contentView {
            positionPanel(size: content.fittingSize)
            panel.makeKeyAndOrderFront(nil)
        }
    }

    private func positionPanel(size: CGSize) {
        guard let button = item.button, let bar = button.window, let screen = bar.screen else { return }
        let anchor = bar.convertToScreen(button.convert(button.bounds, to: nil))
        let bounds = screen.frame.insetBy(dx: 6, dy: 0)
        let x = min(max(anchor.midX - size.width / 2, bounds.minX), bounds.maxX - size.width)
        let frame = NSRect(x: x.rounded(), y: bar.frame.minY - 4 - size.height,
                           width: size.width, height: size.height)
        if panel.frame != frame { panel.setFrame(frame, display: true) }
    }

    private func updateButton() {
        withObservationTracking {
            let count = monitor.inbox?.count(.review) ?? 0
            let icon = monitor.failure == nil ? "git-pull-request" : "git-pull-request-closed"
            item.button?.image = Assets.icon(icon, size: 15)
            item.button?.title = count > 0 ? " \(count)" : ""
            item.button?.imagePosition = count > 0 ? .imageLeading : .imageOnly
            item.button?.setAccessibilityLabel("Pull requests, \(count) para revisar")
        } onChange: { [weak self] in
            Task { @MainActor in self?.updateButton() }
        }
    }

    private func scheduleRefresh() {
        polling?.cancel()
        let minutes = withObservationTracking {
            monitor.minutes
        } onChange: { [weak self] in
            Task { @MainActor in self?.scheduleRefresh() }
        }
        polling = Task { [monitor] in
            while !Task.isCancelled {
                monitor.refresh()
                do { try await Task.sleep(for: .seconds(minutes * 60)) }
                catch { break }
            }
        }
    }
}

// The panel has no system padding. SwiftUI draws the entire visible surface.
private final class MenuPanel: NSPanel {
    init() {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered, defer: false)
        backgroundColor = .clear
        isOpaque = false
        hasShadow = true
        animationBehavior = .none
        level = .popUpMenu
        collectionBehavior = [.moveToActiveSpace, .fullScreenAuxiliary]
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
    }

    override var canBecomeKey: Bool { true }

    override func resignKey() {
        super.resignKey()
        orderOut(nil)
    }

    override func cancelOperation(_ sender: Any?) {
        orderOut(nil)
    }
}
