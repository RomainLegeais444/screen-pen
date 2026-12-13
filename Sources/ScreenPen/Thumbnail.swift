import AppKit

/// Vignette affichée quelques secondes après une capture, comme celle de macOS.
/// Un clic ouvre le fichier ; elle disparaît seule et n'apparaît jamais dans les captures suivantes.
final class ThumbnailPanel: NSPanel {
    private(set) static var current: ThumbnailPanel?

    static let maxSize = CGSize(width: 240, height: 170)
    static let margin: CGFloat = 20
    static let visibleDuration: TimeInterval = 4

    private var fileURL: URL?
    private var dismissWork: DispatchWorkItem?

    /// Taille de la vignette : l'image entière, réduite pour tenir dans `maxSize`, jamais agrandie au-delà.
    static func fittedSize(for imageSize: CGSize) -> CGSize {
        guard imageSize.width > 0, imageSize.height > 0 else { return CGSize(width: 80, height: 60) }
        let scale = min(maxSize.width / imageSize.width, maxSize.height / imageSize.height, 1)
        return CGSize(width: max(48, (imageSize.width * scale).rounded()), height: max(36, (imageSize.height * scale).rounded()))
    }

    static func show(image: NSImage, fileURL: URL, on screen: NSScreen) {
        current?.close()
        let size = fittedSize(for: image.size)
        let visible = screen.visibleFrame
        let frame = NSRect(x: visible.maxX - size.width - margin, y: visible.minY + margin, width: size.width, height: size.height)
        let panel = ThumbnailPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.fileURL = fileURL
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 2)
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false

        let view = ThumbnailView(frame: NSRect(origin: .zero, size: size))
        view.wantsLayer = true
        view.layer?.contents = image
        view.layer?.contentsGravity = .resizeAspect
        view.layer?.backgroundColor = NSColor.black.cgColor
        view.layer?.cornerRadius = 8
        view.layer?.masksToBounds = true
        view.layer?.borderWidth = 1
        view.layer?.borderColor = NSColor.white.withAlphaComponent(0.35).cgColor
        view.toolTip = "Clique pour ouvrir la capture"
        view.onClick = { [weak panel] in panel?.openFile() }
        panel.contentView = view

        panel.alphaValue = 0
        panel.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { $0.duration = 0.2; panel.animator().alphaValue = 1 }
        current = panel

        let work = DispatchWorkItem { [weak panel] in panel?.fadeOut() }
        panel.dismissWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + visibleDuration, execute: work)
    }

    override var canBecomeKey: Bool { false }

    private func openFile() {
        if let fileURL { NSWorkspace.shared.open(fileURL) }
        dismissWork?.cancel()
        close()
    }

    private func fadeOut() {
        NSAnimationContext.runAnimationGroup({ $0.duration = 0.35; animator().alphaValue = 0 }, completionHandler: { [weak self] in
            self?.close()
        })
    }

    override func close() {
        dismissWork?.cancel()
        super.close()
        if ThumbnailPanel.current === self { ThumbnailPanel.current = nil }
    }
}

private final class ThumbnailView: NSView {
    var onClick: () -> Void = {}
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseUp(with event: NSEvent) { onClick() }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .pointingHand) }
}
