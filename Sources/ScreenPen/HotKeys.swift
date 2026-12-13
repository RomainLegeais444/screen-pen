import AppKit
import Carbon.HIToolbox

/// Raccourcis clavier globaux (API Carbon : aucune permission d'accessibilité requise).
final class HotKeys {
    static let shared = HotKeys()

    private var handlers: [UInt32: () -> Void] = [:]
    private var refs: [UInt32: EventHotKeyRef] = [:]

    private init() {
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
            var hotKey = EventHotKeyID()
            let status = GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                                           nil, MemoryLayout<EventHotKeyID>.size, nil, &hotKey)
            if status == noErr { HotKeys.shared.handlers[hotKey.id]?() }
            return noErr
        }, 1, &spec, nil, nil)
    }

    func register(id: UInt32, key: Int, modifiers: Int, handler: @escaping () -> Void) {
        unregister(id: id)
        var ref: EventHotKeyRef?
        let hotKey = EventHotKeyID(signature: OSType(0x5350_454E), id: id) // "SPEN"
        let status = RegisterEventHotKey(UInt32(key), UInt32(modifiers), hotKey, GetApplicationEventTarget(), 0, &ref)
        guard status == noErr, let ref else {
            NSLog("Screen Pen : raccourci %d non enregistré (code %d)", id, status)
            return
        }
        refs[id] = ref
        handlers[id] = handler
    }

    /// Code de la touche qui produit ce caractère sur le clavier actif (Z n'est pas au même endroit en AZERTY et en QWERTY).
    static func keyCode(for character: String, fallback: Int) -> Int {
        guard let source = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue(),
              let pointer = TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData) else { return fallback }
        let data = Unmanaged<CFData>.fromOpaque(pointer).takeUnretainedValue() as Data
        return data.withUnsafeBytes { raw -> Int in
            guard let layout = raw.bindMemory(to: UCKeyboardLayout.self).baseAddress else { return fallback }
            for code in 0..<128 {
                var deadKeys: UInt32 = 0
                var chars = [UniChar](repeating: 0, count: 4)
                var length = 0
                let status = UCKeyTranslate(layout, UInt16(code), UInt16(kUCKeyActionDown), 0, UInt32(LMGetKbdType()),
                                            OptionBits(kUCKeyTranslateNoDeadKeysBit), &deadKeys, chars.count, &length, &chars)
                if status == noErr, length > 0, String(utf16CodeUnits: chars, count: length).lowercased() == character {
                    return code
                }
            }
            return fallback
        }
    }

    func unregister(id: UInt32) {
        if let ref = refs.removeValue(forKey: id) { UnregisterEventHotKey(ref) }
        handlers[id] = nil
    }
}
