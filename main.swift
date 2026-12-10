// mic-fixer: mantém o microfone interno do Mac como entrada padrão
// sempre que um dispositivo Bluetooth tentar assumir a entrada.
import CoreAudio
import Foundation

setvbuf(stdout, nil, _IOLBF, 0)

let system = AudioObjectID(kAudioObjectSystemObject)

func addr(_ selector: AudioObjectPropertySelector,
          _ scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) -> AudioObjectPropertyAddress {
    AudioObjectPropertyAddress(mSelector: selector, mScope: scope,
                               mElement: kAudioObjectPropertyElementMain)
}

func log(_ msg: String) {
    let ts = ISO8601DateFormatter().string(from: Date())
    print("[\(ts)] \(msg)")
}

func allDevices() -> [AudioDeviceID] {
    var a = addr(kAudioHardwarePropertyDevices)
    var size: UInt32 = 0
    guard AudioObjectGetPropertyDataSize(system, &a, 0, nil, &size) == noErr else { return [] }
    var ids = [AudioDeviceID](repeating: 0, count: Int(size) / MemoryLayout<AudioDeviceID>.size)
    guard AudioObjectGetPropertyData(system, &a, 0, nil, &size, &ids) == noErr else { return [] }
    return ids
}

func transport(_ id: AudioDeviceID) -> UInt32 {
    var a = addr(kAudioDevicePropertyTransportType)
    var t: UInt32 = 0
    var size = UInt32(MemoryLayout<UInt32>.size)
    AudioObjectGetPropertyData(id, &a, 0, nil, &size, &t)
    return t
}

func hasInput(_ id: AudioDeviceID) -> Bool {
    var a = addr(kAudioDevicePropertyStreams, kAudioObjectPropertyScopeInput)
    var size: UInt32 = 0
    return AudioObjectGetPropertyDataSize(id, &a, 0, nil, &size) == noErr && size > 0
}

func name(_ id: AudioDeviceID) -> String {
    var a = addr(kAudioObjectPropertyName)
    var n: Unmanaged<CFString>?
    var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
    guard AudioObjectGetPropertyData(id, &a, 0, nil, &size, &n) == noErr, let s = n else { return "id \(id)" }
    return s.takeRetainedValue() as String
}

func defaultInput() -> AudioDeviceID {
    var a = addr(kAudioHardwarePropertyDefaultInputDevice)
    var id: AudioDeviceID = 0
    var size = UInt32(MemoryLayout<AudioDeviceID>.size)
    AudioObjectGetPropertyData(system, &a, 0, nil, &size, &id)
    return id
}

func setDefaultInput(_ id: AudioDeviceID) -> OSStatus {
    var a = addr(kAudioHardwarePropertyDefaultInputDevice)
    var dev = id
    return AudioObjectSetPropertyData(system, &a, 0, nil,
                                      UInt32(MemoryLayout<AudioDeviceID>.size), &dev)
}

func builtInMic() -> AudioDeviceID? {
    allDevices().first { transport($0) == kAudioDeviceTransportTypeBuiltIn && hasInput($0) }
}

func isBluetooth(_ id: AudioDeviceID) -> Bool {
    let t = transport(id)
    return t == kAudioDeviceTransportTypeBluetooth || t == kAudioDeviceTransportTypeBluetoothLE
}

func enforce() {
    let current = defaultInput()
    guard isBluetooth(current) else { return }
    guard let mic = builtInMic() else { log("Microfone interno não encontrado"); return }
    let status = setDefaultInput(mic)
    if status == noErr {
        log("Entrada trocada: \(name(current)) -> \(name(mic))")
    } else {
        log("Falha ao trocar entrada (OSStatus \(status))")
    }
}

let queue = DispatchQueue(label: "mic-fixer")
let block: AudioObjectPropertyListenerBlock = { _, _ in
    // pequeno atraso: o macOS às vezes reaplica o BT logo após conectar
    queue.asyncAfter(deadline: .now() + 0.3) { enforce() }
}

var defAddr = addr(kAudioHardwarePropertyDefaultInputDevice)
var devAddr = addr(kAudioHardwarePropertyDevices)
AudioObjectAddPropertyListenerBlock(system, &defAddr, queue, block)
AudioObjectAddPropertyListenerBlock(system, &devAddr, queue, block)

log("mic-fixer iniciado. Entrada atual: \(name(defaultInput()))")
queue.async { enforce() }
dispatchMain()
