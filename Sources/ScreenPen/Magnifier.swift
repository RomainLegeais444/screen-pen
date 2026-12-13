import AppKit
import ScreenCaptureKit

/// Calculs de la lentille, en points, origine en bas à gauche de l'écran (repère AppKit).
enum Lens {
    static let diameter: CGFloat = 240

    /// Centre du rond : en haut à droite du curseur, pour qu'il ne cache rien.
    /// Près d'un bord, il passe de l'autre côté ; il reste toujours dans l'écran.
    static func center(cursor: CGPoint, screen: CGRect, diameter: CGFloat) -> CGPoint {
        let radius = diameter / 2
        let offset = radius * 0.92
        var x = cursor.x + offset
        var y = cursor.y + offset
        if x + radius > screen.maxX { x = cursor.x - offset }
        if y + radius > screen.maxY { y = cursor.y - offset }
        x = max(screen.minX + radius, min(screen.maxX - radius, x))
        y = max(screen.minY + radius, min(screen.maxY - radius, y))
        return CGPoint(x: x, y: y)
    }

    /// Zone de l'écran montrée dans la lentille : centrée sur le curseur, gardée dans l'écran.
    static func sourceRect(cursor: CGPoint, screen: CGSize, diameter: CGFloat, zoom: CGFloat) -> CGRect {
        let side = min(diameter / max(zoom, 1), screen.width, screen.height)
        let x = max(0, min(screen.width - side, cursor.x - side / 2))
        let y = max(0, min(screen.height - side, cursor.y - side / 2))
        return CGRect(x: x, y: y, width: side, height: side)
    }

    /// Même zone en unités du calque (0 à 1). Sur Mac, ce repère part du bas, comme l'écran.
    static func contentsRect(source: CGRect, screen: CGSize) -> CGRect {
        CGRect(x: source.minX / screen.width,
               y: source.minY / screen.height,
               width: source.width / screen.width,
               height: source.height / screen.height)
    }
}

/// Loupe : un rond qui suit la souris et grossit ce qui est dessous, dessins compris.
/// Elle laisse passer les clics et apparaît dans les vidéos, pas dans les captures.
final class MagnifierController: NSObject, SCStreamOutput, SCStreamDelegate {
    private let state = AppState.shared
    private let panel: NSPanel
    private let imageLayer = CALayer()
    private let zoomLabel = CATextLayer()
    private var follower: Timer?
    private var stream: SCStream?
    private var streamScreen: NSScreen?
    private var generation = 0
    private var currentBuffer: CVPixelBuffer?
    private var scrollMonitors: [Any] = []
    private var scrollAccumulator: CGFloat = 0
    private var shownZoom: CGFloat = 0
    private var hideLabel: DispatchWorkItem?
    private let sampleQueue = DispatchQueue(label: "studio.liberum.screenpen.magnifier")

    var windowNumber: Int { panel.windowNumber }

    override init() {
        let size = Lens.diameter
        panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: size, height: size),
                        styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        super.init()
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.ignoresMouseEvents = true
        panel.level = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 3)
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false

        let view = NSView(frame: NSRect(x: 0, y: 0, width: size, height: size))
        view.wantsLayer = true
        let root = view.layer!
        root.cornerRadius = size / 2
        root.masksToBounds = true
        root.backgroundColor = NSColor(white: 0.11, alpha: 1).cgColor
        imageLayer.frame = root.bounds
        imageLayer.contentsGravity = .resize
        imageLayer.actions = ["contents": NSNull(), "contentsRect": NSNull()]
        root.addSublayer(imageLayer)
        let ring = CALayer()
        ring.frame = root.bounds
        ring.cornerRadius = size / 2
        ring.borderWidth = 3
        ring.borderColor = NSColor.white.cgColor
        root.addSublayer(ring)
        zoomLabel.fontSize = 13
        zoomLabel.font = NSFont.systemFont(ofSize: 13, weight: .semibold)
        zoomLabel.alignmentMode = .center
        zoomLabel.foregroundColor = NSColor.white.cgColor
        zoomLabel.backgroundColor = NSColor(white: 0.11, alpha: 0.85).cgColor
        zoomLabel.cornerRadius = 9
        zoomLabel.contentsScale = 2
        zoomLabel.frame = CGRect(x: size / 2 - 24, y: 14, width: 48, height: 20)
        zoomLabel.opacity = 0
        root.addSublayer(zoomLabel)
        panel.contentView = view
    }

    /// À appeler à chaque changement d'état : allume, éteint ou met à jour le zoom.
    func sync() {
        if state.magnifierOn, follower == nil { start() }
        if !state.magnifierOn, follower != nil { stop() }
        if state.magnifierOn, shownZoom != state.magnifierZoom {
            if shownZoom != 0 { flashZoom() }
            shownZoom = state.magnifierZoom
            follow()
        }
    }

    /// Écrans branchés ou débranchés : on repart sur l'écran sous la souris.
    func screensChanged() {
        guard follower != nil else { return }
        streamScreen = nil
        follow()
    }

    private func start() {
        shownZoom = state.magnifierZoom
        let timer = Timer(timeInterval: 1.0 / 60, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.follow() }
        }
        RunLoop.main.add(timer, forMode: .common)
        follower = timer
        installScrollMonitors()
        // Affiché mais transparent : il a ainsi un numéro de fenêtre à exclure du flux,
        // et il ne devient visible qu'avec la première image (jamais de disque noir).
        panel.alphaValue = 0
        panel.orderFrontRegardless()
        follow()
    }

    private func stop() {
        follower?.invalidate()
        follower = nil
        scrollMonitors.forEach(NSEvent.removeMonitor)
        scrollMonitors = []
        panel.orderOut(nil)
        generation += 1
        let old = stream
        stream = nil
        streamScreen = nil
        currentBuffer = nil
        imageLayer.contents = nil
        Task { try? await old?.stopCapture() }
    }

    private func follow() {
        let mouse = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { NSMouseInRect(mouse, $0.frame, false) }) ?? NSScreen.main else { return }
        if screen != streamScreen { startStream(on: screen) }
        let size = Lens.diameter
        let center = Lens.center(cursor: mouse, screen: screen.frame, diameter: size)
        panel.setFrame(NSRect(x: center.x - size / 2, y: center.y - size / 2, width: size, height: size), display: false)
        let local = CGPoint(x: mouse.x - screen.frame.minX, y: mouse.y - screen.frame.minY)
        let source = Lens.sourceRect(cursor: local, screen: screen.frame.size, diameter: size, zoom: state.magnifierZoom)
        imageLayer.contentsRect = Lens.contentsRect(source: source, screen: screen.frame.size)
    }

    // MARK: Flux de l'écran

    private func startStream(on screen: NSScreen) {
        streamScreen = screen
        panel.alphaValue = 0
        generation += 1
        let mine = generation
        let old = stream
        stream = nil
        currentBuffer = nil
        imageLayer.contents = nil
        guard CGPreflightScreenCaptureAccess() || CGRequestScreenCaptureAccess() else {
            state.magnifierOn = false
            return
        }
        Task { @MainActor in
            try? await old?.stopCapture()
            do {
                let (filter, display) = try await Capture.shared.filter(for: screen, alsoExcluding: [self.panel.windowNumber])
                let scale = screen.backingScaleFactor
                let config = SCStreamConfiguration()
                config.width = Int(CGFloat(display.width) * scale)
                config.height = Int(CGFloat(display.height) * scale)
                config.pixelFormat = kCVPixelFormatType_32BGRA
                config.minimumFrameInterval = CMTime(value: 1, timescale: 60)
                config.queueDepth = 5
                config.showsCursor = false
                let stream = SCStream(filter: filter, configuration: config, delegate: self)
                try stream.addStreamOutput(self, type: .screen, sampleHandlerQueue: self.sampleQueue)
                try await stream.startCapture()
                guard mine == self.generation else {
                    try? await stream.stopCapture()
                    return
                }
                self.stream = stream
            } catch {
                NSLog("Screen Pen : la loupe n'a pas pu démarrer : %@", String(describing: error))
                if mine == self.generation { self.state.magnifierOn = false }
            }
        }
    }

    func stream(_ stream: SCStream, didOutputSampleBuffer sampleBuffer: CMSampleBuffer, of type: SCStreamOutputType) {
        // Une image inchangée arrive sans tampon : on garde la précédente.
        guard type == .screen, let buffer = CMSampleBufferGetImageBuffer(sampleBuffer),
              let surface = CVPixelBufferGetIOSurface(buffer)?.takeUnretainedValue() else { return }
        DispatchQueue.main.async {
            guard self.stream === stream else { return }
            self.currentBuffer = buffer
            self.imageLayer.contents = surface
            if self.follower != nil { self.panel.alphaValue = 1 }
        }
    }

    func stream(_ stream: SCStream, didStopWithError error: Error) {
        DispatchQueue.main.async {
            guard self.stream === stream else { return }
            NSLog("Screen Pen : la loupe s'est arrêtée : %@", String(describing: error))
            self.state.magnifierOn = false
        }
    }

    // MARK: Zoom à la molette (⌃⌥ + molette)

    private func installScrollMonitors() {
        let handle: (NSEvent) -> Bool = { [weak self] event in
            guard let self, event.modifierFlags.contains([.control, .option]) else { return false }
            self.scrollAccumulator += event.scrollingDeltaY
            let step: CGFloat = event.hasPreciseScrollingDeltas ? 12 : 1
            if abs(self.scrollAccumulator) >= step {
                self.state.stepMagnifierZoom(up: self.scrollAccumulator > 0)
                self.scrollAccumulator = 0
            }
            return true
        }
        if let global = NSEvent.addGlobalMonitorForEvents(matching: .scrollWheel, handler: { _ = handle($0) }) {
            scrollMonitors.append(global)
        }
        if let local = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel, handler: { handle($0) ? nil : $0 }) {
            scrollMonitors.append(local)
        }
    }

    private func flashZoom() {
        zoomLabel.string = "×" + String(format: state.magnifierZoom == state.magnifierZoom.rounded() ? "%.0f" : "%.1f", state.magnifierZoom)
            .replacingOccurrences(of: ".", with: ",")
        zoomLabel.opacity = 1
        hideLabel?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.zoomLabel.opacity = 0 }
        hideLabel = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0, execute: work)
    }
}
