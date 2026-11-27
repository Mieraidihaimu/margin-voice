#if os(macOS)
import Carbon
import Foundation

public enum HotkeyBinding: String, CaseIterable, Codable, Sendable, Identifiable {
    case optionSpace = "option_space"
    case controlShiftSpace = "control_shift_space"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .optionSpace:
            return "Option–Space"
        case .controlShiftSpace:
            return "Control–Shift–Space"
        }
    }

    var keyCode: UInt32 {
        UInt32(kVK_Space)
    }

    var carbonModifiers: UInt32 {
        switch self {
        case .optionSpace:
            return UInt32(optionKey)
        case .controlShiftSpace:
            return UInt32(controlKey | shiftKey)
        }
    }

    var eventID: UInt32 {
        switch self {
        case .optionSpace: return 1
        case .controlShiftSpace: return 2
        }
    }
}

/// Global push-to-talk hotkey monitor powered by Carbon EventHotKey APIs.
/// Registers both Option-Space and Control-Shift-Space globally so holding either
/// triggers `onPress` and releasing triggers `onRelease` without requiring Accessibility access.
public final class HotkeyMonitor: @unchecked Sendable {
    public var onPress: (@Sendable (HotkeyBinding) -> Void)?
    public var onRelease: (@Sendable (HotkeyBinding) -> Void)?

    private var eventHandlerRef: EventHandlerRef?
    private var hotKeyRefs: [UInt32: EventHotKeyRef] = [:]
    private var activeHotKeyID: UInt32?
    private let signature: OSType = 0x4D56484B // 'MVHK'

    public init() {}

    deinit {
        stop()
    }

    @discardableResult
    public func start() -> [HotkeyBinding] {
        stop()

        var eventTypes = [
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed)),
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyReleased))
        ]

        let selfPtr = Unmanaged.passUnretained(self).toOpaque()
        let installStatus = InstallEventHandler(
            GetApplicationEventTarget(),
            Self.carbonCallback,
            eventTypes.count,
            &eventTypes,
            selfPtr,
            &eventHandlerRef
        )
        guard installStatus == noErr else {
            return []
        }

        var registered: [HotkeyBinding] = []
        for binding in HotkeyBinding.allCases {
            var hotKeyRef: EventHotKeyRef?
            let hotKeyID = EventHotKeyID(signature: signature, id: binding.eventID)
            let status = RegisterEventHotKey(
                binding.keyCode,
                binding.carbonModifiers,
                hotKeyID,
                GetApplicationEventTarget(),
                0,
                &hotKeyRef
            )
            if status == noErr, let hotKeyRef {
                hotKeyRefs[binding.eventID] = hotKeyRef
                registered.append(binding)
            }
        }
        return registered
    }

    public func stop() {
        for (_, ref) in hotKeyRefs {
            UnregisterEventHotKey(ref)
        }
        hotKeyRefs.removeAll()
        activeHotKeyID = nil

        if let eventHandlerRef {
            RemoveEventHandler(eventHandlerRef)
            self.eventHandlerRef = nil
        }
    }

    private func handleCarbonEvent(_ event: EventRef?) -> OSStatus {
        guard let event else { return OSStatus(eventNotHandledErr) }

        var hotKeyID = EventHotKeyID()
        let status = GetEventParameter(
            event,
            EventParamName(kEventParamDirectObject),
            EventParamType(typeEventHotKeyID),
            nil,
            MemoryLayout<EventHotKeyID>.size,
            nil,
            &hotKeyID
        )
        guard status == noErr, hotKeyID.signature == signature else {
            return OSStatus(eventNotHandledErr)
        }

        guard let binding = HotkeyBinding.allCases.first(where: { $0.eventID == hotKeyID.id }) else {
            return OSStatus(eventNotHandledErr)
        }

        let kind = GetEventKind(event)
        if kind == UInt32(kEventHotKeyPressed) {
            if activeHotKeyID == nil {
                activeHotKeyID = binding.eventID
                onPress?(binding)
            }
            return noErr
        } else if kind == UInt32(kEventHotKeyReleased) {
            if activeHotKeyID == binding.eventID {
                activeHotKeyID = nil
                onRelease?(binding)
            }
            return noErr
        }

        return OSStatus(eventNotHandledErr)
    }

    private static let carbonCallback: EventHandlerUPP = { _, event, userData in
        guard let userData else { return OSStatus(eventNotHandledErr) }
        let monitor = Unmanaged<HotkeyMonitor>.fromOpaque(userData).takeUnretainedValue()
        return monitor.handleCarbonEvent(event)
    }
}
#endif
