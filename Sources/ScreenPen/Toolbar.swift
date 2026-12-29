import AppKit

/// Bouton du bandeau : pictogramme SF Symbols, fond bleu quand l'outil est actif.
final class BarButton: NSButton {
    private var handler: () -> Void = {}
    var isActive = false { didSet { refresh() } }
    var tint: NSColor = .white { didSet { refresh() } }

    convenience init(symbol: String, tip: String, handler: @escaping () -> Void) {
        self.init(frame: NSRect(x: 0, y: 0, width: 32, height: 32))
        self.handler = handler
        isBordered = false
        imagePosition = .imageOnly
        wantsLayer = true
        layer?.cornerRadius = 8
        toolTip = tip
        target = self
        action = #selector(fire)
        setSymbol(symbol)
        widthAnchor.constraint(equalToConstant: 32).isActive = true
        heightAnchor.constraint(equalToConstant: 32).isActive = true
        refresh()
    }

    func setSymbol(_ name: String) {
        let config = NSImage.SymbolConfiguration(pointSize: 15, weight: .medium)
        image = NSImage(systemSymbolName: name, accessibilityDescription: toolTip)?.withSymbolConfiguration(config)
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }

    @objc private func fire() { handler() }

    private func refresh() {
        layer?.backgroundColor = isActive ? NSColor(srgbRed: 0.16, green: 0.52, blue: 1, alpha: 1).cgColor : NSColor.clear.cgColor
        contentTintColor = isActive ? .white : tint
    }
}

/// Poignée : zone sans bouton par laquelle on attrape le bandeau.
final class GripView: NSView {
    override var intrinsicContentSize: NSSize { NSSize(width: 14, height: 32) }
    override var mouseDownCanMoveWindow: Bool { true }
    override func draw(_ dirtyRect: NSRect) {
        NSColor.white.withAlphaComponent(0.35).setFill()
        for column in 0..<2 {
            for row in 0..<3 {
                let x = bounds.midX - 4 + CGFloat(column) * 5
                let y = bounds.midY - 6.5 + CGFloat(row) * 5
                NSBezierPath(ovalIn: NSRect(x: x, y: y, width: 3, height: 3)).fill()
            }
        }
    }
}

final class ToolbarPanel: NSPanel {
    private let state = AppState.shared
    private var toolButtons: [Tool: BarButton] = [:]
    private var colorButton: BarButton!
    private var widthButton: BarButton!
    private var micButton: BarButton!
    private var recordButton: BarButton!
    private var haloButton: BarButton!
    /// Bouton et son nom dessous (style C), par outil, pour les masquer en mode réduit.
    private var wrappers: [Tool: NSView] = [:]
    /// Noms sous les boutons : cachés en mode réduit, pour garder un bandeau d'icônes.
    private var nameLabels: [NSView] = []
    private var spotlightButton: BarButton!
    private var boardButton: BarButton!
    private var foldButton: BarButton!
    private(set) var timerLabel: TimerLabel!
    private var ticker: Timer?
    private var stack: NSStackView!
    /// Vues masquées quand le bandeau est réduit.
    private var extraViews: [NSView] = []

    /// Toutes les vues du bandeau, dans l'ordre d'affichage.
    private var allViews: [NSView] = []

    /// Outils proposés comme favoris, dans l'ordre du bandeau.
    static let favoriteChoices: [Tool] = [.cursor, .pen, .highlighter, .laser, .line, .arrow, .rect, .ellipse, .text, .magnifier, .capture]
    static let defaultCompactTools: [Tool] = [.cursor, .pen, .arrow, .rect, .capture]

    /// Outils qui restent visibles dans le bandeau réduit (choisis dans le menu, mémorisés).
    static var compactTools: [Tool] {
        get {
            guard let names = UserDefaults.standard.stringArray(forKey: "compactTools") else { return defaultCompactTools }
            let tools = names.compactMap(Tool.init(rawValue:))
            return tools.isEmpty ? defaultCompactTools : tools
        }
        set { UserDefaults.standard.set(newValue.map(\.rawValue), forKey: "compactTools") }
    }

    /// Ajoute ou retire un favori ; il en reste toujours au moins un.
    func setFavorite(_ tool: Tool, _ on: Bool) {
        var set = Set(Self.compactTools)
        if on { set.insert(tool) } else if set.count > 1 { set.remove(tool) }
        Self.compactTools = Self.favoriteChoices.filter(set.contains)
        updateExtraViews()
        applyCompact()
    }

    private func updateExtraViews() {
        extraViews.forEach { $0.isHidden = false }
        let keep = Set(Self.compactTools.compactMap { wrappers[$0] }.map(ObjectIdentifier.init))
        // Le minuteur reste visible même bandeau réduit : il sert aussi à arrêter l'enregistrement.
        extraViews = allViews.filter { !($0 is GripView) && $0 !== foldButton && $0 !== timerLabel && !keep.contains(ObjectIdentifier($0)) }
    }

    private(set) var isCompact = UserDefaults.standard.bool(forKey: "toolbarCompact")

    var onClear: () -> Void = {}
    var onRecord: () -> Void = {}

    init() {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 600, height: 44),
                   styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        level = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 2)
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        isMovableByWindowBackground = true
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        becomesKeyOnlyIfNeeded = true
        build()
        state.onChange { [weak self] in self?.refresh() }
        refresh()
    }

    override var canBecomeKey: Bool { false }

    private func build() {
        let tools: [(Tool, String, String)] = [
            (.cursor, "cursorarrow", "Souris : l'écran réagit normalement (Échap)"),
            (.pen, "pencil.tip", "Stylo (⌃⌥D)"),
            (.highlighter, "highlighter", "Surligneur"),
            (.laser, "wand.and.stars", "Encre qui s'efface : le trait disparaît seul (durée dans le menu de la barre)"),
            (.line, "line.diagonal", "Ligne, pour souligner (Maj : bien droite)"),
            (.arrow, "arrow.up.right", "Flèche"),
            (.rect, "rectangle", "Cadre (Maj : carré)"),
            (.ellipse, "circle", "Cercle (Maj : rond parfait)"),
            (.text, "textformat", "Texte : clique, écris, Entrée"),
        ]

        var views: [NSView] = [GripView()]
        for (tool, symbol, tip) in tools {
            let button = BarButton(symbol: symbol, tip: tip) { [weak self] in self?.select(tool) }
            toolButtons[tool] = button
            let wrapper = labeled(button, Self.toolLabel(tool))
            wrappers[tool] = wrapper
            views.append(wrapper)
        }
        views.append(separator())

        colorButton = BarButton(symbol: "circle.fill", tip: "Couleur") { [weak self] in self?.showColors() }
        widthButton = BarButton(symbol: "lineweight", tip: "Épaisseur") { [weak self] in self?.cycleWidth() }
        let undo = BarButton(symbol: "arrow.uturn.backward", tip: "Annuler le dernier tracé (⌘Z en mode dessin)") { AppState.shared.undo() }
        let clear = BarButton(symbol: "trash", tip: "Tout effacer (⌃⌥C)") { [weak self] in self?.onClear() }
        views += [colorButton, widthButton, undo, clear, separator()]

        let magnifier = BarButton(symbol: "plus.magnifyingglass", tip: "Loupe : suit la souris, ⌃⌥ + molette pour zoomer (⌃⌥L)") { [weak self] in self?.toggleMagnifier() }
        toolButtons[.magnifier] = magnifier
        let magnifierWrap = labeled(magnifier, Self.toolLabel(.magnifier))
        wrappers[.magnifier] = magnifierWrap
        haloButton = BarButton(symbol: "circle.dashed", tip: "Curseur en évidence : anneau autour de la souris (⌃⌥H, Échap pour éteindre)") { AppState.shared.haloOn.toggle() }
        spotlightButton = BarButton(symbol: "flashlight.on.fill", tip: "Spotlight : assombrit l'écran sauf autour de la souris (⌃⌥P, Échap pour éteindre)") { AppState.shared.spotlightOn.toggle() }
        boardButton = BarButton(symbol: "rectangle.fill", tip: "Tableau blanc : écran blanc pour écrire (⌃⌥B, Échap pour sortir)") { AppState.shared.toggleBoard() }
        let capture = BarButton(symbol: "camera.viewfinder", tip: "Capture : trace une zone, ou clique pour tout l'écran (⌃⌥S)") { [weak self] in self?.select(.capture) }
        toolButtons[.capture] = capture
        let captureWrap = labeled(capture, Self.toolLabel(.capture))
        wrappers[.capture] = captureWrap
        micButton = BarButton(symbol: "mic.slash.fill", tip: "Micro") { AppState.shared.micOn.toggle() }
        recordButton = BarButton(symbol: "record.circle", tip: "Enregistrer l'écran (⌃⌥R)") { [weak self] in self?.onRecord() }
        foldButton = BarButton(symbol: "chevron.left", tip: "") { [weak self] in self?.toggleCompact() }
        timerLabel = TimerLabel { [weak self] in self?.onRecord() }
        let haloWrap = labeled(haloButton, "Curseur")
        let spotWrap = labeled(spotlightButton, "Spotlight")
        let boardWrap = labeled(boardButton, "Tableau")
        views += [magnifierWrap, haloWrap, spotWrap, boardWrap, captureWrap, labeled(micButton, "Micro"), labeled(recordButton, "Enregistrer"), timerLabel, foldButton]

        allViews = views
        updateExtraViews()

        stack = NSStackView(views: views)
        stack.orientation = .horizontal
        stack.spacing = 2
        stack.edgeInsets = NSEdgeInsets(top: 6, left: 8, bottom: 6, right: 8)

        let background = NSView()
        background.wantsLayer = true
        background.layer?.backgroundColor = NSColor(white: 0.11, alpha: 1).cgColor
        background.layer?.cornerRadius = 14
        background.layer?.borderWidth = 1
        background.layer?.borderColor = NSColor.white.withAlphaComponent(0.10).cgColor
        background.addSubview(stack)
        stack.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: background.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: background.trailingAnchor),
            stack.topAnchor.constraint(equalTo: background.topAnchor),
            stack.bottomAnchor.constraint(equalTo: background.bottomAnchor),
        ])
        contentView = background
        applyCompact()
    }

    func toggleCompact() {
        isCompact.toggle()
        UserDefaults.standard.set(isCompact, forKey: "toolbarCompact")
        applyCompact()
    }

    /// Masque ou montre les boutons secondaires, puis ajuste la largeur en gardant le coin haut gauche en place.
    func applyCompact() {
        extraViews.forEach { $0.isHidden = isCompact }
        nameLabels.forEach { $0.isHidden = isCompact }
        foldButton.setSymbol(isCompact ? "chevron.right" : "chevron.left")
        foldButton.toolTip = isCompact ? "Ouvrir tous les outils" : "Réduire le bandeau"
        foldButton.tint = NSColor.white.withAlphaComponent(0.6)
        stack.layoutSubtreeIfNeeded()
        let size = stack.fittingSize
        let topLeft = NSPoint(x: frame.minX, y: frame.maxY)
        var newFrame = NSRect(x: topLeft.x, y: topLeft.y - size.height, width: size.width, height: size.height)
        // Le bandeau s'élargit vers la droite : s'il sort de l'écran, on le décale vers la gauche.
        if let visible = (screen ?? NSScreen.main)?.visibleFrame, newFrame.maxX > visible.maxX {
            newFrame.origin.x = max(visible.minX, visible.maxX - newFrame.width)
        }
        setFrame(newFrame, display: true)
        // Un outil actif dont le bouton est masqué ne se verrait plus : on repasse en mode souris.
        if isCompact, state.tool != .cursor, !Self.compactTools.contains(state.tool) {
            state.tool = .cursor
        }
    }

    /// Nom de l'outil affiché sous son bouton (style C : le nom reste lisible sans survol).
    static func toolLabel(_ tool: Tool) -> String {
        switch tool {
        case .cursor: return "Souris"
        case .pen: return "Stylo"
        case .highlighter: return "Surligneur"
        case .laser: return "Encre"
        case .line: return "Ligne"
        case .arrow: return "Flèche"
        case .rect: return "Cadre"
        case .ellipse: return "Cercle"
        case .text: return "Texte"
        case .magnifier: return "Loupe"
        case .capture: return "Capture"
        }
    }

    /// Bouton posé au-dessus de son nom : une seule vue pour le bandeau et son mode réduit.
    private func labeled(_ button: BarButton, _ name: String) -> NSView {
        let label = NSTextField(labelWithString: name)
        label.font = .systemFont(ofSize: 13)
        label.textColor = NSColor.white.withAlphaComponent(0.75)
        label.alignment = .center
        nameLabels.append(label)
        let stack = NSStackView(views: [button, label])
        stack.orientation = .vertical
        stack.alignment = .centerX
        stack.spacing = 1
        return stack
    }

    private func separator() -> NSView {
        let line = NSView()
        line.wantsLayer = true
        line.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.15).cgColor
        line.widthAnchor.constraint(equalToConstant: 1).isActive = true
        line.heightAnchor.constraint(equalToConstant: 20).isActive = true
        let box = NSStackView(views: [line])
        box.edgeInsets = NSEdgeInsets(top: 0, left: 5, bottom: 0, right: 5)
        return box
    }

    func toggleMagnifier() { state.magnifierOn.toggle() }

    /// Recliquer sur l'outil actif repasse en mode souris.
    private func select(_ tool: Tool) {
        state.tool = (state.tool == tool && tool != .cursor) ? (tool == .capture ? state.toolBeforeCapture : .cursor) : tool
    }

    private func cycleWidth() {
        let widths = AppState.widths
        let index = widths.firstIndex(of: state.width) ?? 0
        state.width = widths[(index + 1) % widths.count]
    }

    private func showColors() {
        let menu = NSMenu()
        for (index, entry) in AppState.palette.enumerated() {
            let item = NSMenuItem(title: entry.name, action: #selector(pickColor(_:)), keyEquivalent: "")
            item.target = self
            item.tag = index
            item.image = swatch(entry.color)
            item.state = entry.color == state.color ? .on : .off
            menu.addItem(item)
        }
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: -4), in: colorButton)
    }

    @objc private func pickColor(_ sender: NSMenuItem) {
        state.color = AppState.palette[sender.tag].color
    }

    private func swatch(_ color: NSColor) -> NSImage {
        NSImage(size: NSSize(width: 14, height: 14), flipped: false) { rect in
            let circle = NSBezierPath(ovalIn: rect.insetBy(dx: 1, dy: 1))
            color.setFill()
            circle.fill()
            NSColor.gray.setStroke()
            circle.lineWidth = 0.5
            circle.stroke()
            return true
        }
    }

    private func refresh() {
        for (tool, button) in toolButtons { button.isActive = tool == .magnifier ? state.magnifierOn : state.tool == tool }
        haloButton.isActive = state.haloOn
        spotlightButton.isActive = state.spotlightOn
        boardButton.isActive = state.boardOn
        colorButton.tint = state.color
        let widthIndex = (AppState.widths.firstIndex(of: state.width) ?? 0) + 1
        widthButton.toolTip = "Épaisseur : \(widthIndex) sur \(AppState.widths.count) (clique pour changer)"
        micButton.setSymbol(state.micOn ? "mic.fill" : "mic.slash.fill")
        micButton.tint = state.micOn ? .white : NSColor.white.withAlphaComponent(0.45)
        micButton.toolTip = state.micOn ? "Micro allumé pour l'enregistrement" : "Micro éteint pour l'enregistrement"
        recordButton.setSymbol(state.isRecording ? "stop.circle.fill" : "record.circle")
        recordButton.tint = NSColor(srgbRed: 1, green: 0.27, blue: 0.23, alpha: 1)
        recordButton.toolTip = state.isRecording ? "Arrêter l'enregistrement (⌃⌥R)" : "Enregistrer l'écran (⌃⌥R)"
        refreshTimer()
    }

    /// Montre le minuteur pendant l'enregistrement et le fait avancer chaque demi-seconde.
    private func refreshTimer() {
        let recording = state.isRecording
        if recording, ticker == nil {
            let timer = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.updateTimerText() }
            }
            RunLoop.main.add(timer, forMode: .common)
            ticker = timer
        } else if !recording {
            ticker?.invalidate()
            ticker = nil
        }
        updateTimerText()
        if timerLabel.isHidden == recording {
            timerLabel.isHidden = !recording
            applyCompact()
        }
    }

    private func updateTimerText() {
        let elapsed = state.recordingStartedAt.map { Date().timeIntervalSince($0) } ?? 0
        timerLabel.stringValue = TimerLabel.format(elapsed)
    }
}

/// Compteur rouge affiché pendant l'enregistrement ; un clic arrête l'enregistrement.
final class TimerLabel: NSTextField {
    private let onClick: () -> Void

    init(action: @escaping () -> Void) {
        self.onClick = action
        super.init(frame: .zero)
        isEditable = false
        isSelectable = false
        isBordered = false
        drawsBackground = false
        alignment = .center
        font = .monospacedDigitSystemFont(ofSize: 13, weight: .semibold)
        textColor = NSColor(srgbRed: 1, green: 0.27, blue: 0.23, alpha: 1)
        toolTip = "Durée de l'enregistrement (clique pour arrêter)"
        stringValue = TimerLabel.format(0)
        isHidden = true
        widthAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) non utilisé") }

    override func mouseDown(with event: NSEvent) { onClick() }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .pointingHand) }

    /// 0:07, 12:34, puis 1:02:03 au-delà d'une heure.
    static func format(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds))
        let h = total / 3600, m = (total % 3600) / 60, s = total % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%d:%02d", m, s)
    }
}
