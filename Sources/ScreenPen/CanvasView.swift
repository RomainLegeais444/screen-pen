import AppKit

/// Calque transparent posé sur un écran : reçoit la souris en mode dessin.
final class CanvasView: NSView, NSTextFieldDelegate {
    private let state = AppState.shared
    private(set) var shapes: [Shape] = []
    private var current: Shape?
    private var selection: CGRect?
    private var selectionStart: CGPoint?
    private var editor: NSTextField?
    private var fadeTimer: Timer?

    private static let fadeDuration: TimeInterval = 0.6
    private static let spotlightRadius: CGFloat = 90
    private static let haloRadius: CGFloat = 26

    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .crosshair) }

    // MARK: Actions venues du bandeau

    func clear() {
        cancelText()
        shapes.removeAll()
        current = nil
        needsDisplay = true
    }

    @discardableResult
    func removeLastShape() -> Bool {
        // Les traits temporaires s'effacent seuls : l'annulation ne les touche pas.
        guard let index = shapes.lastIndex(where: { $0.expiresAt == nil }) else { return false }
        shapes.remove(at: index)
        needsDisplay = true
        return true
    }

    // MARK: Souris

    override func mouseDown(with event: NSEvent) {
        let p = convert(event.locationInWindow, from: nil)
        let wasEditing = editor != nil
        commitText()
        switch state.tool {
        case .cursor, .magnifier:
            return
        case .text:
            if !wasEditing { beginText(at: p) }
        case .capture:
            selectionStart = p
            selection = CGRect(origin: p, size: .zero)
        case .pen:
            current = Shape(kind: .stroke, points: [p], color: state.color, width: state.width)
        case .highlighter:
            current = Shape(kind: .stroke, points: [p], color: state.color, width: state.width * 4, alpha: 0.35)
        case .laser:
            current = Shape(kind: .stroke, points: [p], color: state.color, width: state.width)
        case .line:
            current = Shape(kind: .line, points: [p, p], color: state.color, width: state.width)
        case .arrow:
            current = Shape(kind: .arrow, points: [p, p], color: state.color, width: state.width)
        case .rect:
            current = Shape(kind: .rect, points: [p, p], color: state.color, width: state.width)
        case .ellipse:
            current = Shape(kind: .ellipse, points: [p, p], color: state.color, width: state.width)
        }
        needsDisplay = true
    }

    override func mouseDragged(with event: NSEvent) {
        let p = convert(event.locationInWindow, from: nil)
        if let start = selectionStart {
            selection = CGRect(x: min(start.x, p.x), y: min(start.y, p.y), width: abs(p.x - start.x), height: abs(p.y - start.y))
            needsDisplay = true
            return
        }
        guard var shape = current else { return }
        if shape.kind == .stroke {
            shape.points.append(p)
        } else {
            shape.points[1] = event.modifierFlags.contains(.shift) ? constrain(p, from: shape.points[0], kind: shape.kind) : p
        }
        current = shape
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        if selectionStart != nil { finishCapture(); return }
        guard var shape = current else { return }
        current = nil
        if state.tool == .laser {
            shape.expiresAt = Date().addingTimeInterval(state.fadeDelay + Self.fadeDuration)
            startFading()
        } else {
            state.history.append(self)
        }
        shapes.append(shape)
        needsDisplay = true
    }

    /// Maj enfoncée : ligne droite horizontale ou verticale, carré, cercle parfait.
    private func constrain(_ p: CGPoint, from a: CGPoint, kind: Shape.Kind) -> CGPoint {
        let dx = p.x - a.x, dy = p.y - a.y
        switch kind {
        case .line, .arrow:
            return abs(dx) > abs(dy) ? CGPoint(x: p.x, y: a.y) : CGPoint(x: a.x, y: p.y)
        default:
            let side = max(abs(dx), abs(dy))
            return CGPoint(x: a.x + (dx < 0 ? -side : side), y: a.y + (dy < 0 ? -side : side))
        }
    }

    // MARK: Capture d'une zone

    private func finishCapture() {
        let rect = selection ?? .zero
        selection = nil
        selectionStart = nil
        needsDisplay = true
        displayIfNeeded()
        state.tool = state.toolBeforeCapture
        guard let screen = window?.screen else { return }
        let zone: CGRect? = (rect.width > 8 && rect.height > 8) ? rect : nil
        // Laisse le temps au cadre de sélection de disparaître de l'écran.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            Capture.shared.screenshot(screen: screen, rect: zone)
        }
    }

    // MARK: Texte

    private func beginText(at p: CGPoint) {
        let probe = Shape(kind: .text, points: [p], color: state.color, width: state.width)
        let height = ceil(probe.font.ascender - probe.font.descender) + 6
        let field = NSTextField(frame: NSRect(x: p.x, y: p.y - height / 2, width: max(120, bounds.maxX - p.x - 8), height: height))
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.font = probe.font
        field.textColor = state.color
        field.delegate = self
        field.cell?.usesSingleLineMode = true
        addSubview(field)
        editor = field
        window?.makeKey()
        window?.makeFirstResponder(field)
    }

    func commitText() {
        guard let field = editor else { return }
        editor = nil
        let text = field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        let origin = CGPoint(x: field.frame.minX + 2, y: field.frame.minY + 3)
        let font = field.font
        let color = field.textColor ?? state.color
        field.removeFromSuperview()
        guard !text.isEmpty, let font else { return }
        let width = (font.pointSize - 14) / 2.5
        shapes.append(Shape(kind: .text, points: [origin], color: color, width: width, text: text))
        state.history.append(self)
        needsDisplay = true
    }

    private func cancelText() {
        editor?.removeFromSuperview()
        editor = nil
    }

    func controlTextDidEndEditing(_ obj: Notification) { commitText() }

    // MARK: Trait temporaire

    private func startFading() {
        guard fadeTimer == nil else { return }
        let timer = Timer(timeInterval: 1.0 / 30, repeats: true) { [weak self] _ in self?.fadeTick() }
        RunLoop.main.add(timer, forMode: .common)
        fadeTimer = timer
    }

    private func fadeTick() {
        let now = Date()
        shapes.removeAll { ($0.expiresAt ?? .distantFuture) <= now }
        needsDisplay = true
        if !shapes.contains(where: { $0.expiresAt != nil }) {
            fadeTimer?.invalidate()
            fadeTimer = nil
        }
    }

    // MARK: Rendu

    /// Position de la souris dans ce calque, ou nil si elle est sur un autre écran.
    private func pointerInView() -> CGPoint? {
        guard let window else { return nil }
        let p = convert(window.convertPoint(fromScreen: NSEvent.mouseLocation), from: nil)
        return bounds.contains(p) ? p : nil
    }

    override func draw(_ dirtyRect: NSRect) {
        // Tableau blanc : fond uni sous tout le reste, pour que le dessin ressorte.
        if state.boardOn {
            NSColor.white.setFill()
            bounds.fill()
        }
        // Spotlight : sous les tracés, pour qu'ils restent vifs dans la zone éclairée.
        if state.spotlightOn, let p = pointerInView() {
            let r = Self.spotlightRadius
            let hole = NSBezierPath(rect: bounds)
            hole.appendOval(in: CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r))
            hole.windingRule = .evenOdd
            NSColor.black.withAlphaComponent(0.55).setFill()
            hole.fill()
        }
        for shape in shapes { render(shape) }
        if let current { render(current) }
        // Mise en évidence du curseur : au-dessus de tout, pour se voir même sur une capture en cours.
        if state.haloOn, let p = pointerInView() {
            let r = Self.haloRadius
            let ring = NSBezierPath(ovalIn: CGRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r))
            state.color.withAlphaComponent(0.22).setFill()
            ring.fill()
            ring.lineWidth = 4
            state.color.setStroke()
            ring.stroke()
        }
        if let selection, selection.width > 1, selection.height > 1 {
            let path = NSBezierPath(rect: selection.insetBy(dx: 0.5, dy: 0.5))
            NSColor.black.withAlphaComponent(0.5).setStroke()
            path.lineWidth = 3
            path.stroke()
            NSColor.white.setStroke()
            path.lineWidth = 1.5
            path.setLineDash([6, 4], count: 2, phase: 0)
            path.stroke()
        }
    }

    private func render(_ shape: Shape) {
        var alpha = shape.alpha
        if let expiry = shape.expiresAt {
            alpha *= CGFloat(max(0, min(1, expiry.timeIntervalSinceNow / Self.fadeDuration)))
        }
        let color = shape.color.withAlphaComponent(alpha)
        if shape.kind == .text {
            let shadow = NSShadow()
            shadow.shadowColor = NSColor.black.withAlphaComponent(0.45 * alpha)
            shadow.shadowBlurRadius = 3
            shadow.shadowOffset = NSSize(width: 0, height: -1)
            (shape.text as NSString).draw(at: shape.points[0], withAttributes: [.font: shape.font, .foregroundColor: color, .shadow: shadow])
            return
        }
        let path = shape.path()
        path.lineWidth = shape.width
        path.lineCapStyle = .round
        path.lineJoinStyle = .round
        color.setStroke()
        path.stroke()
    }
}
