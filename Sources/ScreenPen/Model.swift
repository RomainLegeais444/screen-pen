import AppKit

enum Tool: String, CaseIterable {
    case cursor, pen, highlighter, laser, line, arrow, rect, ellipse, text, capture
    /// Pas un outil de dessin : le bouton allume ou éteint la loupe, par-dessus l'outil choisi.
    case magnifier
}

struct Shape {
    enum Kind { case stroke, line, arrow, rect, ellipse, text }

    var kind: Kind
    var points: [CGPoint]
    var color: NSColor
    var width: CGFloat
    var alpha: CGFloat = 1
    var text: String = ""
    /// Trait temporaire : date à laquelle la forme a fini de s'effacer.
    var expiresAt: Date?

    var font: NSFont { .systemFont(ofSize: 14 + width * 2.5, weight: .semibold) }

    var rect: CGRect {
        guard points.count >= 2 else { return .zero }
        let a = points[0], b = points[1]
        return CGRect(x: min(a.x, b.x), y: min(a.y, b.y), width: abs(a.x - b.x), height: abs(a.y - b.y))
    }

    var textBounds: CGRect {
        let size = (text as NSString).size(withAttributes: [.font: font])
        return CGRect(origin: points.first ?? .zero, size: size)
    }

    func path() -> NSBezierPath {
        let p = NSBezierPath()
        switch kind {
        case .stroke:
            guard let first = points.first else { return p }
            p.move(to: first)
            if points.count < 3 {
                p.line(to: points.last ?? first)
            } else {
                for i in 1..<(points.count - 1) {
                    let mid = CGPoint(x: (points[i].x + points[i + 1].x) / 2, y: (points[i].y + points[i + 1].y) / 2)
                    p.curve(to: mid, controlPoint: points[i])
                }
                p.line(to: points[points.count - 1])
            }
        case .line, .arrow:
            guard points.count >= 2 else { return p }
            let a = points[0], b = points[1]
            p.move(to: a)
            p.line(to: b)
            if kind == .arrow, hypot(b.x - a.x, b.y - a.y) > 4 {
                let angle = atan2(b.y - a.y, b.x - a.x)
                let head = max(16, width * 4)
                for delta in [CGFloat.pi - 0.45, CGFloat.pi + 0.45] {
                    p.move(to: b)
                    p.line(to: CGPoint(x: b.x + head * cos(angle + delta), y: b.y + head * sin(angle + delta)))
                }
            }
        case .rect:
            p.appendRoundedRect(rect, xRadius: 3, yRadius: 3)
        case .ellipse:
            p.appendOval(in: rect)
        case .text:
            p.appendRect(textBounds)
        }
        return p
    }
}

/// État partagé entre le bandeau et les calques de dessin.
final class AppState {
    static let shared = AppState()

    static let palette: [(name: String, color: NSColor)] = [
        ("Rouge", NSColor(srgbRed: 1.00, green: 0.23, blue: 0.19, alpha: 1)),
        ("Orange", NSColor(srgbRed: 1.00, green: 0.58, blue: 0.00, alpha: 1)),
        ("Jaune", NSColor(srgbRed: 1.00, green: 0.84, blue: 0.04, alpha: 1)),
        ("Vert", NSColor(srgbRed: 0.19, green: 0.82, blue: 0.35, alpha: 1)),
        ("Bleu", NSColor(srgbRed: 0.04, green: 0.52, blue: 1.00, alpha: 1)),
        ("Blanc", .white),
        ("Noir", .black),
    ]
    static let widths: [CGFloat] = [3, 6, 10]

    var tool: Tool = .cursor {
        didSet {
            guard tool != oldValue else { return }
            if tool == .capture { toolBeforeCapture = oldValue }
            if tool != .cursor, tool != .capture { lastDrawTool = tool }
            // Mode souris : le tableau blanc (opaque) s'éteint, sinon les clics passeraient à l'aveugle aux applis cachées.
            if tool == .cursor { boardOn = false }
            notify()
        }
    }
    private(set) var toolBeforeCapture: Tool = .cursor
    private(set) var lastDrawTool: Tool = .pen

    var color: NSColor = AppState.palette[0].color { didSet { notify() } }
    var width: CGFloat = AppState.widths[1] { didSet { notify() } }
    var micOn: Bool = UserDefaults.standard.bool(forKey: "micOn") {
        didSet { UserDefaults.standard.set(micOn, forKey: "micOn"); notify() }
    }
    /// Copier chaque capture dans le presse-papiers (oui par défaut ; à couper pour les écrans sensibles).
    var copyCaptures: Bool = UserDefaults.standard.object(forKey: "copyCaptures") as? Bool ?? true {
        didSet { UserDefaults.standard.set(copyCaptures, forKey: "copyCaptures"); notify() }
    }
    /// Loupe : lentille ronde qui suit la souris (jamais mémorisée allumée).
    var magnifierOn = false { didSet { if magnifierOn != oldValue { notify() } } }
    static let magnifierZooms: [CGFloat] = [1.5, 2, 3, 4]
    var magnifierZoom: CGFloat = {
        let saved = CGFloat(UserDefaults.standard.double(forKey: "magnifierZoom"))
        return AppState.magnifierZooms.contains(saved) ? saved : 2
    }() {
        didSet { UserDefaults.standard.set(Double(magnifierZoom), forKey: "magnifierZoom"); notify() }
    }

    /// Mise en évidence du curseur : anneau autour de la souris, sur tous les écrans.
    var haloOn = false { didSet { if haloOn != oldValue { notify() } } }
    /// Spotlight : l'écran du curseur s'assombrit, sauf un cercle autour de la souris.
    var spotlightOn = false { didSet { if spotlightOn != oldValue { notify() } } }
    /// Tableau blanc : fond blanc uni sur tous les écrans, le dessin reste par-dessus.
    var boardOn = false { didSet { if boardOn != oldValue { notify() } } }

    private var boardOpenedFromMouse = false

    /// Allume ou éteint le tableau blanc. Ouvert depuis le mode souris, il passe en dessin, puis rend la souris en se fermant.
    func toggleBoard() {
        if boardOn {
            boardOn = false
            if boardOpenedFromMouse { tool = .cursor }
        } else {
            boardOpenedFromMouse = tool == .cursor
            boardOn = true
            if tool == .cursor { tool = lastDrawTool }
        }
    }

    /// Durées de l'encre qui s'efface (secondes), réglables dans le menu de la barre des menus.
    static let fadeDelays: [TimeInterval] = [1, 2, 4, 8]
    var fadeDelay: TimeInterval = {
        let saved = UserDefaults.standard.double(forKey: "fadeDelay")
        return AppState.fadeDelays.contains(saved) ? saved : 2
    }() {
        didSet { UserDefaults.standard.set(fadeDelay, forKey: "fadeDelay"); notify() }
    }

    /// Échap n'est pris aux autres applis que s'il a quelque chose à éteindre.
    var needsEscape: Bool { tool != .cursor || magnifierOn || boardOn || haloOn || spotlightOn }

    /// Échap : éteint la loupe, l'anneau, le spotlight et le tableau blanc, puis repasse en mode souris.
    func escape() {
        magnifierOn = false
        haloOn = false
        spotlightOn = false
        boardOn = false
        tool = .cursor
    }

    /// ⌘Z n'est pris aux autres applis qu'en mode dessin ou loupe allumée.
    var needsUndoKey: Bool { tool != .cursor || magnifierOn }

    /// ⌘Z : éteint d'abord la loupe, sinon annule le dernier tracé.
    func commandZ() {
        if magnifierOn { magnifierOn = false } else { undo() }
    }

    /// Zoom suivant ou précédent, sans sortir des niveaux prévus.
    func stepMagnifierZoom(up: Bool) {
        let zooms = AppState.magnifierZooms
        let index = zooms.firstIndex(of: magnifierZoom) ?? 1
        magnifierZoom = zooms[max(0, min(zooms.count - 1, index + (up ? 1 : -1)))]
    }

    var isRecording = false {
        didSet {
            guard isRecording != oldValue else { return }
            recordingStartedAt = isRecording ? Date() : nil
            notify()
        }
    }
    /// Début de l'enregistrement en cours, pour le minuteur.
    private(set) var recordingStartedAt: Date?

    /// Calques dans l'ordre où ils ont reçu une forme, pour l'annulation.
    var history: [CanvasView] = []

    private var listeners: [() -> Void] = []
    func onChange(_ listener: @escaping () -> Void) { listeners.append(listener) }
    private func notify() { listeners.forEach { $0() } }

    func undo() {
        while let canvas = history.popLast() {
            if canvas.removeLastShape() { return }
        }
    }
}
