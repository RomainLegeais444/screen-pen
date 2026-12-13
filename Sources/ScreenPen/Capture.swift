import AppKit
import AVFoundation
import ScreenCaptureKit

/// Capture d'image et enregistrement vidéo de l'écran (ScreenCaptureKit).
final class Capture: NSObject, SCStreamDelegate, SCStreamOutput, SCRecordingOutputDelegate {
    static let shared = Capture()

    /// Fenêtres à ne jamais filmer ni capturer (le bandeau).
    var excludedWindowNumbers: () -> [Int] = { [] }
    /// Fenêtres absentes des images mais visibles dans les vidéos (la loupe).
    var excludedFromScreenshots: () -> [Int] = { [] }

    private var stream: SCStream?
    private var recordingOutput: SCRecordingOutput?
    private var recordingURL: URL?
    private let sampleQueue = DispatchQueue(label: "studio.liberum.screenpen.samples")

    // MARK: Image

    func screenshot(screen: NSScreen, rect: CGRect?) {
        guard ensureScreenAccess() else { return }
        Task { @MainActor in
            do {
                let (filter, _) = try await self.filter(for: screen, alsoExcluding: self.excludedFromScreenshots())
                let scale = screen.backingScaleFactor
                let zone = rect ?? CGRect(origin: .zero, size: screen.frame.size)
                let config = SCStreamConfiguration()
                // sourceRect : points, origine en haut à gauche de l'écran.
                config.sourceRect = CGRect(x: zone.minX, y: screen.frame.height - zone.maxY, width: zone.width, height: zone.height)
                config.width = Int(zone.width * scale)
                config.height = Int(zone.height * scale)
                config.showsCursor = false
                let image = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config)
                let rep = NSBitmapImageRep(cgImage: image)
                guard let png = rep.representation(using: .png, properties: [:]) else {
                    throw NSError(domain: "ScreenPen", code: 1, userInfo: [NSLocalizedDescriptionKey: "Conversion PNG impossible."])
                }
                let url = try self.outputURL(folder: .picturesDirectory, prefix: "Capture", ext: "png")
                try png.write(to: url)
                let picture = NSImage(cgImage: image, size: zone.size)
                if AppState.shared.copyCaptures {
                    let pasteboard = NSPasteboard.general
                    pasteboard.clearContents()
                    pasteboard.writeObjects([picture])
                }
                NSSound(named: "Tink")?.play()
                ThumbnailPanel.show(image: picture, fileURL: url, on: screen)
                NSLog("Screen Pen : capture enregistrée %@", url.path)
            } catch {
                self.report("La capture a échoué", error)
            }
        }
    }

    // MARK: Vidéo

    func toggleRecording(screen: NSScreen) {
        if stream != nil { stopRecording() } else { startRecording(screen: screen) }
    }

    private func startRecording(screen: NSScreen) {
        guard ensureScreenAccess() else { return }
        let wantsMic = AppState.shared.micOn
        Task { @MainActor in
            do {
                var mic = wantsMic
                if mic, !(await AVCaptureDevice.requestAccess(for: .audio)) {
                    mic = false
                    AppState.shared.micOn = false
                    self.alert("Micro refusé", "L'enregistrement démarre sans micro. Pour l'autoriser : Réglages Système, Confidentialité et sécurité, Micro, Screen Pen.")
                }
                let (filter, display) = try await self.filter(for: screen)
                let scale = screen.backingScaleFactor
                let config = SCStreamConfiguration()
                config.width = Int(CGFloat(display.width) * scale)
                config.height = Int(CGFloat(display.height) * scale)
                config.minimumFrameInterval = CMTime(value: 1, timescale: 60)
                config.showsCursor = true
                config.capturesAudio = true
                config.excludesCurrentProcessAudio = true
                config.captureMicrophone = mic

                let url = try self.outputURL(folder: .moviesDirectory, prefix: "Enregistrement", ext: "mp4")
                let outputConfig = SCRecordingOutputConfiguration()
                outputConfig.outputURL = url
                outputConfig.outputFileType = .mp4
                let output = SCRecordingOutput(configuration: outputConfig, delegate: self)

                let stream = SCStream(filter: filter, configuration: config, delegate: self)
                try stream.addStreamOutput(self, type: .screen, sampleHandlerQueue: self.sampleQueue)
                try stream.addRecordingOutput(output)
                try await stream.startCapture()

                self.stream = stream
                self.recordingOutput = output
                self.recordingURL = url
                AppState.shared.isRecording = true
            } catch {
                self.cleanUp()
                self.report("L'enregistrement n'a pas pu démarrer", error)
            }
        }
    }

    private func stopRecording() {
        guard let stream else { return }
        let url = recordingURL
        Task { @MainActor in
            do {
                try await stream.stopCapture()
                if let url, FileManager.default.fileExists(atPath: url.path) {
                    NSWorkspace.shared.activateFileViewerSelecting([url])
                }
            } catch {
                self.report("L'arrêt de l'enregistrement a échoué", error)
            }
            self.cleanUp()
        }
    }

    private func cleanUp() {
        stream = nil
        recordingOutput = nil
        recordingURL = nil
        AppState.shared.isRecording = false
    }

    // Flux interrompu par le système (écran débranché, permission retirée…).
    func stream(_ stream: SCStream, didStopWithError error: Error) {
        DispatchQueue.main.async {
            guard self.stream === stream else { return }
            self.cleanUp()
            self.report("L'enregistrement s'est arrêté", error)
        }
    }

    func recordingOutput(_ recordingOutput: SCRecordingOutput, didFailWithError error: Error) {
        DispatchQueue.main.async {
            guard self.recordingOutput === recordingOutput else { return }
            let stream = self.stream
            self.cleanUp()
            Task { try? await stream?.stopCapture() }
            self.report("L'écriture de la vidéo a échoué", error)
        }
    }

    // Les images passent par SCRecordingOutput ; cette sortie ne sert qu'à garder le flux actif.
    func stream(_ stream: SCStream, didOutputSampleBuffer sampleBuffer: CMSampleBuffer, of type: SCStreamOutputType) {}

    // MARK: Outils communs

    @MainActor func filter(for screen: NSScreen, alsoExcluding extra: [Int] = []) async throws -> (SCContentFilter, SCDisplay) {
        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
        let id = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID
        guard let display = content.displays.first(where: { $0.displayID == id }) ?? content.displays.first else {
            throw NSError(domain: "ScreenPen", code: 2, userInfo: [NSLocalizedDescriptionKey: "Aucun écran disponible."])
        }
        var numbers = excludedWindowNumbers() + extra
        if let thumbnail = ThumbnailPanel.current { numbers.append(thumbnail.windowNumber) }
        let excludedIDs = Set(numbers.map { CGWindowID($0) })
        let excluded = content.windows.filter { excludedIDs.contains($0.windowID) }
        return (SCContentFilter(display: display, excludingWindows: excluded), display)
    }

    private func ensureScreenAccess() -> Bool {
        if CGPreflightScreenCaptureAccess() { return true }
        if CGRequestScreenCaptureAccess() { return true }
        alert("Autorisation requise",
              "Autorise Screen Pen dans Réglages Système, Confidentialité et sécurité, Enregistrement de l'écran et de l'audio système, puis quitte et relance Screen Pen.")
        return false
    }

    private func outputURL(folder: FileManager.SearchPathDirectory, prefix: String, ext: String) throws -> URL {
        let base = try FileManager.default.url(for: folder, in: .userDomainMask, appropriateFor: nil, create: true)
        let dir = base.appendingPathComponent("Screen Pen", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd 'à' HH.mm.ss"
        return dir.appendingPathComponent("\(prefix) \(formatter.string(from: Date())).\(ext)")
    }

    private func report(_ title: String, _ error: Error) {
        NSLog("Screen Pen : %@ : %@", title, String(describing: error))
        let denied = (error as NSError).domain == SCStreamErrorDomain && (error as NSError).code == SCStreamError.userDeclined.rawValue
        let detail = denied
            ? "Autorise Screen Pen dans Réglages Système, Confidentialité et sécurité, Enregistrement de l'écran et de l'audio système, puis relance l'appli."
            : error.localizedDescription
        alert(title, detail)
    }

    private func alert(_ title: String, _ detail: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = detail
        alert.addButton(withTitle: "OK")
        alert.window.level = .screenSaver
        alert.runModal()
    }
}
