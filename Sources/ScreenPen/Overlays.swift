import AppKit

/// Fenêtre transparente plein écran qui porte le calque de dessin.
final class OverlayPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

/// Un calque de dessin par écran.
final class Overlays {
    struct Display: Equatable {
        let id: CGDirectDisplayID
        let frame: NSRect
    }

    private(set) var panels: [(id: CGDirectDisplayID, panel: OverlayPanel)] = []
    var canvases: [CanvasView] { panels.compactMap { $0.panel.contentView as? CanvasView } }

    static func connectedDisplays() -> [Display] {
        NSScreen.screens.map { screen in
            let id = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID
            return Display(id: id ?? 0, frame: screen.frame)
        }
    }

    /// macOS signale « l'écran a changé » même quand aucun écran n'a bougé : on garde donc le calque
    /// de chaque écran encore là, avec ses dessins, et on ne crée ou ne ferme que ce qui a changé.
    func sync(with displays: [Display]) {
        guard !displays.isEmpty else { return } // écrans en veille : ils reviennent avec leurs dessins
        let previous = panels
        panels = displays.map { display in
            guard let panel = previous.first(where: { $0.id == display.id })?.panel else {
                return (display.id, Self.makePanel(frame: display.frame))
            }
            if panel.frame != display.frame { panel.setFrame(display.frame, display: true) }
            return (display.id, panel)
        }
        for (id, panel) in previous where !displays.contains(where: { $0.id == id }) { panel.close() }
        let kept = canvases
        AppState.shared.history.removeAll { canvas in !kept.contains { $0 === canvas } }
    }

    private static func makePanel(frame: NSRect) -> OverlayPanel {
        let panel = OverlayPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel],
                                 backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 1)
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.becomesKeyOnlyIfNeeded = true
        panel.contentView = CanvasView(frame: NSRect(origin: .zero, size: frame.size))
        panel.setFrame(frame, display: true)
        return panel
    }
}
