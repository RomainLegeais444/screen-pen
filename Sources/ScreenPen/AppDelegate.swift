import AppKit
import Carbon.HIToolbox
import ServiceManagement

/// Fenêtre transparente plein écran qui porte le calque de dessin.
final class OverlayPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let state = AppState.shared
    private var toolbar: ToolbarPanel!
    private var overlays: [OverlayPanel] = []
    private var statusItem: NSStatusItem!
    private let magnifier = MagnifierController()

    private enum Key: UInt32 { case draw = 1, undo, clear, capture, record, escape, magnifier, halo, spotlight, board }

    private var pointerTimer: Timer?
    private var lastMouse = NSPoint(x: -1, y: -1)

    func applicationDidFinishLaunching(_ notification: Notification) {
        toolbar = ToolbarPanel()
        toolbar.onClear = { [weak self] in self?.clearAll() }
        toolbar.onRecord = { [weak self] in self?.toggleRecording() }
        if !toolbar.setFrameUsingName("ScreenPenToolbar") { placeToolbarByDefault() }
        toolbar.setFrameAutosaveName("ScreenPenToolbar")
        toolbar.applyCompact() // la taille enregistrée peut dater de l'autre mode
        keepToolbarOnScreen()
        toolbar.orderFrontRegardless()

        Capture.shared.excludedWindowNumbers = { [weak self] in
            guard let toolbar = self?.toolbar else { return [] }
            return [toolbar.windowNumber]
        }
        Capture.shared.excludedFromScreenshots = { [weak self] in
            guard let magnifier = self?.magnifier else { return [] }
            return [magnifier.windowNumber]
        }

        rebuildOverlays()
        NotificationCenter.default.addObserver(self, selector: #selector(screensChanged),
                                               name: NSApplication.didChangeScreenParametersNotification, object: nil)
        state.onChange { [weak self] in self?.applyTool(); self?.magnifier.sync(); self?.syncPointer() }
        setUpStatusItem()
        setUpHotKeys()
    }

    // MARK: Calques

    @objc private func screensChanged() {
        rebuildOverlays()
        keepToolbarOnScreen()
        magnifier.screensChanged()
    }

    private func rebuildOverlays() {
        overlays.forEach { $0.close() }
        state.history.removeAll()
        overlays = NSScreen.screens.map { screen in
            let panel = OverlayPanel(contentRect: screen.frame, styleMask: [.borderless, .nonactivatingPanel],
                                     backing: .buffered, defer: false)
            panel.isOpaque = false
            panel.backgroundColor = .clear
            panel.hasShadow = false
            panel.level = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 1)
            panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
            panel.hidesOnDeactivate = false
            panel.isReleasedWhenClosed = false
            panel.becomesKeyOnlyIfNeeded = true
            panel.contentView = CanvasView(frame: NSRect(origin: .zero, size: screen.frame.size))
            panel.setFrame(screen.frame, display: true)
            panel.ignoresMouseEvents = state.tool == .cursor
            panel.orderFrontRegardless()
            return panel
        }
        toolbar.orderFrontRegardless()
    }

    private var canvases: [CanvasView] { overlays.compactMap { $0.contentView as? CanvasView } }

    /// Halo et spotlight suivent la souris : on redessine les calques seulement quand elle bouge.
    private func syncPointer() {
        if state.haloOn || state.spotlightOn {
            if pointerTimer == nil {
                let timer = Timer(timeInterval: 1.0 / 60, repeats: true) { [weak self] _ in
                    MainActor.assumeIsolated { self?.pointerTick() }
                }
                RunLoop.main.add(timer, forMode: .common)
                pointerTimer = timer
            }
        } else {
            pointerTimer?.invalidate()
            pointerTimer = nil
        }
        canvases.forEach { $0.needsDisplay = true }
    }

    private func pointerTick() {
        let mouse = NSEvent.mouseLocation
        guard mouse != lastMouse else { return }
        lastMouse = mouse
        canvases.forEach { $0.needsDisplay = true }
    }

    private func applyTool() {
        let passThrough = state.tool == .cursor
        for panel in overlays { panel.ignoresMouseEvents = passThrough }
        canvases.forEach { $0.commitText() }
        // Échap n'est pris que s'il a quelque chose à éteindre (dessin ou loupe).
        if state.needsEscape {
            HotKeys.shared.register(id: Key.escape.rawValue, key: kVK_Escape, modifiers: 0) { [weak self] in
                self?.state.escape()
            }
        } else {
            HotKeys.shared.unregister(id: Key.escape.rawValue)
        }
        // ⌘Z n'est pris qu'en mode dessin ou loupe allumée : il éteint la loupe, sinon il annule.
        if state.needsUndoKey {
            let z = HotKeys.keyCode(for: "z", fallback: kVK_ANSI_Z)
            HotKeys.shared.register(id: Key.undo.rawValue, key: z, modifiers: cmdKey) { [weak self] in
                self?.state.commandZ()
            }
        } else {
            HotKeys.shared.unregister(id: Key.undo.rawValue)
        }
    }

    private func clearAll() {
        canvases.forEach { $0.clear() }
        state.history.removeAll()
    }

    private func toggleRecording() {
        guard let screen = toolbar.screen ?? NSScreen.main else { return }
        Capture.shared.toggleRecording(screen: screen)
    }

    // MARK: Bandeau

    private func placeToolbarByDefault() {
        guard let visible = NSScreen.main?.visibleFrame else { return }
        toolbar.setFrameOrigin(NSPoint(x: visible.midX - toolbar.frame.width / 2, y: visible.minY + 60))
    }

    private func keepToolbarOnScreen() {
        let onScreen = NSScreen.screens.contains { $0.visibleFrame.intersects(toolbar.frame.insetBy(dx: 40, dy: 10)) }
        if !onScreen { placeToolbarByDefault() }
    }

    // MARK: Raccourcis

    private func setUpHotKeys() {
        let mods = controlKey | optionKey
        let keys = HotKeys.shared
        keys.register(id: Key.draw.rawValue, key: kVK_ANSI_D, modifiers: mods) { [weak self] in
            guard let state = self?.state else { return }
            state.tool = state.tool == .cursor ? state.lastDrawTool : .cursor
        }
        keys.register(id: Key.clear.rawValue, key: kVK_ANSI_C, modifiers: mods) { [weak self] in self?.clearAll() }
        keys.register(id: Key.capture.rawValue, key: kVK_ANSI_S, modifiers: mods) { [weak self] in self?.state.tool = .capture }
        keys.register(id: Key.record.rawValue, key: kVK_ANSI_R, modifiers: mods) { [weak self] in self?.toggleRecording() }
        keys.register(id: Key.magnifier.rawValue, key: kVK_ANSI_L, modifiers: mods) { [weak self] in self?.state.magnifierOn.toggle() }
        keys.register(id: Key.halo.rawValue, key: kVK_ANSI_H, modifiers: mods) { [weak self] in self?.state.haloOn.toggle() }
        keys.register(id: Key.spotlight.rawValue, key: kVK_ANSI_P, modifiers: mods) { [weak self] in self?.state.spotlightOn.toggle() }
        keys.register(id: Key.board.rawValue, key: kVK_ANSI_B, modifiers: mods) { [weak self] in self?.state.toggleBoard() }
    }

    // MARK: Menu de la barre des menus

    private func setUpStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = NSImage(systemSymbolName: "pencil.tip.crop.circle", accessibilityDescription: "Screen Pen")
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        add(menu, toolbar.isVisible ? "Masquer le bandeau" : "Afficher le bandeau", #selector(toggleToolbar))
        add(menu, "Replacer le bandeau au centre", #selector(recenterToolbar))
        let favorites = NSMenu()
        let chosen = Set(ToolbarPanel.compactTools)
        for tool in ToolbarPanel.favoriteChoices {
            let item = add(favorites, Self.toolName(tool), #selector(toggleFavorite(_:)))
            item.representedObject = tool.rawValue
            item.state = chosen.contains(tool) ? .on : .off
        }
        let favoritesItem = NSMenuItem(title: "Favoris du bandeau réduit", action: nil, keyEquivalent: "")
        favoritesItem.submenu = favorites
        menu.addItem(favoritesItem)
        // Toujours accessibles, même quand le bandeau réduit cache leurs boutons.
        add(menu, "Curseur en évidence (⌃⌥H)", #selector(toggleHalo)).state = state.haloOn ? .on : .off
        add(menu, "Spotlight (⌃⌥P)", #selector(toggleSpotlight)).state = state.spotlightOn ? .on : .off
        add(menu, "Tableau blanc (⌃⌥B)", #selector(toggleBoard)).state = state.boardOn ? .on : .off
        let zooms = NSMenu()
        for zoom in AppState.magnifierZooms {
            let item = add(zooms, "×" + String(format: zoom == zoom.rounded() ? "%.0f" : "%.1f", zoom).replacingOccurrences(of: ".", with: ","), #selector(pickZoom(_:)))
            item.representedObject = Double(zoom)
            item.state = zoom == state.magnifierZoom ? .on : .off
        }
        let zoomItem = NSMenuItem(title: "Zoom de la loupe", action: nil, keyEquivalent: "")
        zoomItem.submenu = zooms
        menu.addItem(zoomItem)
        let fades = NSMenu()
        for delay in AppState.fadeDelays {
            let item = add(fades, "\(Int(delay)) s", #selector(pickFade(_:)))
            item.representedObject = delay
            item.state = delay == state.fadeDelay ? .on : .off
        }
        let fadeItem = NSMenuItem(title: "Durée de l'encre qui s'efface", action: nil, keyEquivalent: "")
        fadeItem.submenu = fades
        menu.addItem(fadeItem)
        menu.addItem(.separator())
        add(menu, "Ouvrir le dossier des captures", #selector(openCaptures))
        add(menu, "Ouvrir le dossier des vidéos", #selector(openVideos))
        let copy = add(menu, "Copier les captures dans le presse-papiers", #selector(toggleCopyCaptures))
        copy.state = state.copyCaptures ? .on : .off
        menu.addItem(.separator())
        let login = add(menu, "Lancer à l'ouverture du Mac", #selector(toggleLogin))
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off
        menu.addItem(.separator())
        add(menu, "Quitter Screen Pen", #selector(quit))
    }

    @discardableResult
    private func add(_ menu: NSMenu, _ title: String, _ action: Selector) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        menu.addItem(item)
        return item
    }

    @objc private func toggleToolbar() {
        if toolbar.isVisible {
            state.tool = .cursor
            toolbar.orderOut(nil)
        } else {
            toolbar.orderFrontRegardless()
        }
    }

    @objc private func toggleHalo() { state.haloOn.toggle() }
    @objc private func toggleSpotlight() { state.spotlightOn.toggle() }
    @objc private func toggleBoard() { state.toggleBoard() }

    @objc private func toggleCopyCaptures() { state.copyCaptures.toggle() }

    @objc private func toggleFavorite(_ sender: NSMenuItem) {
        guard let name = sender.representedObject as? String, let tool = Tool(rawValue: name) else { return }
        toolbar.setFavorite(tool, sender.state != .on)
    }

    @objc private func pickZoom(_ sender: NSMenuItem) {
        guard let zoom = sender.representedObject as? Double else { return }
        state.magnifierZoom = CGFloat(zoom)
    }

    @objc private func pickFade(_ sender: NSMenuItem) {
        guard let delay = sender.representedObject as? Double else { return }
        state.fadeDelay = delay
    }

    private static func toolName(_ tool: Tool) -> String {
        switch tool {
        case .cursor: return "Souris"
        case .pen: return "Stylo"
        case .highlighter: return "Surligneur"
        case .laser: return "Encre qui s'efface"
        case .line: return "Ligne"
        case .arrow: return "Flèche"
        case .rect: return "Cadre"
        case .ellipse: return "Cercle"
        case .text: return "Texte"
        case .magnifier: return "Loupe"
        case .capture: return "Capture"
        }
    }

    @objc private func recenterToolbar() {
        placeToolbarByDefault()
        toolbar.orderFrontRegardless()
    }

    @objc private func openCaptures() { open(.picturesDirectory) }
    @objc private func openVideos() { open(.moviesDirectory) }

    private func open(_ folder: FileManager.SearchPathDirectory) {
        guard let base = FileManager.default.urls(for: folder, in: .userDomainMask).first else { return }
        let dir = base.appendingPathComponent("Screen Pen", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        NSWorkspace.shared.open(dir)
    }

    @objc private func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            NSLog("Screen Pen : lancement à l'ouverture impossible : %@", String(describing: error))
            let alert = NSAlert()
            alert.messageText = "Réglage impossible"
            alert.informativeText = "Screen Pen doit être dans le dossier Applications pour se lancer à l'ouverture du Mac.\n\(error.localizedDescription)"
            alert.runModal()
        }
    }

    @objc private func quit() {
        if state.isRecording, let screen = toolbar.screen ?? NSScreen.main {
            // Ferme proprement la vidéo en cours avant de quitter.
            Capture.shared.toggleRecording(screen: screen)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { NSApp.terminate(nil) }
        } else {
            NSApp.terminate(nil)
        }
    }
}
