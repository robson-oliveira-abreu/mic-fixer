import CoreAudio
import Foundation

/// Thin wrappers around the CoreAudio HAL calls mic-fixer needs.
enum Audio {
    static let system = AudioObjectID(kAudioObjectSystemObject)

    private static func address(_ selector: AudioObjectPropertySelector,
                                _ scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal)
        -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: scope,
                                   mElement: kAudioObjectPropertyElementMain)
    }

    private static func string(_ id: AudioObjectID, _ selector: AudioObjectPropertySelector) -> String? {
        var a = address(selector)
        var value: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        guard AudioObjectGetPropertyData(id, &a, 0, nil, &size, &value) == noErr,
              let v = value else { return nil }
        return v.takeRetainedValue() as String
    }

    static func devices() -> [AudioDeviceID] {
        var a = address(kAudioHardwarePropertyDevices)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(system, &a, 0, nil, &size) == noErr else { return [] }
        var ids = [AudioDeviceID](repeating: 0, count: Int(size) / MemoryLayout<AudioDeviceID>.size)
        guard AudioObjectGetPropertyData(system, &a, 0, nil, &size, &ids) == noErr else { return [] }
        return ids
    }

    /// All devices that can record audio.
    static func inputDevices() -> [AudioDeviceID] {
        devices().filter(hasInput)
    }

    static func hasInput(_ id: AudioDeviceID) -> Bool {
        var a = address(kAudioDevicePropertyStreams, kAudioObjectPropertyScopeInput)
        var size: UInt32 = 0
        return AudioObjectGetPropertyDataSize(id, &a, 0, nil, &size) == noErr && size > 0
    }

    static func transport(_ id: AudioDeviceID) -> UInt32 {
        var a = address(kAudioDevicePropertyTransportType)
        var t: UInt32 = 0
        var size = UInt32(MemoryLayout<UInt32>.size)
        AudioObjectGetPropertyData(id, &a, 0, nil, &size, &t)
        return t
    }

    static func isBluetooth(_ id: AudioDeviceID) -> Bool {
        let t = transport(id)
        return t == kAudioDeviceTransportTypeBluetooth || t == kAudioDeviceTransportTypeBluetoothLE
    }

    static func isBuiltIn(_ id: AudioDeviceID) -> Bool {
        transport(id) == kAudioDeviceTransportTypeBuiltIn
    }

    static func name(_ id: AudioDeviceID) -> String {
        string(id, kAudioObjectPropertyName) ?? "device \(id)"
    }

    /// Stable identifier that survives reconnects and reboots.
    static func uid(_ id: AudioDeviceID) -> String? {
        string(id, kAudioDevicePropertyDeviceUID)
    }

    static func device(uid: String) -> AudioDeviceID? {
        devices().first { self.uid($0) == uid }
    }

    static func defaultInput() -> AudioDeviceID? {
        var a = address(kAudioHardwarePropertyDefaultInputDevice)
        var id: AudioDeviceID = 0
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        guard AudioObjectGetPropertyData(system, &a, 0, nil, &size, &id) == noErr,
              id != kAudioObjectUnknown else { return nil }
        return id
    }

    @discardableResult
    static func setDefaultInput(_ id: AudioDeviceID) -> OSStatus {
        var a = address(kAudioHardwarePropertyDefaultInputDevice)
        var dev = id
        return AudioObjectSetPropertyData(system, &a, 0, nil,
                                          UInt32(MemoryLayout<AudioDeviceID>.size), &dev)
    }

    /// Calls `handler` on `queue` when the default input or the device list changes.
    static func observeChanges(queue: DispatchQueue, _ handler: @escaping () -> Void) {
        let block: AudioObjectPropertyListenerBlock = { _, _ in handler() }
        for selector in [kAudioHardwarePropertyDefaultInputDevice, kAudioHardwarePropertyDevices] {
            var a = address(selector)
            AudioObjectAddPropertyListenerBlock(system, &a, queue, block)
        }
    }
}
