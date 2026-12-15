import AppKit
import AVFoundation
import CoreAudio

enum OutputRoute {
    private static func values(_ device: AudioObjectID, _ selector: AudioObjectPropertySelector,
                               scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) -> [UInt32] {
        var address = AudioObjectPropertyAddress(mSelector:selector,mScope:scope,mElement:0)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(device,&address,0,nil,&size) == noErr, size >= 4 else { return [] }
        var result = [UInt32](repeating:0,count:Int(size)/4)
        guard AudioObjectGetPropertyData(device,&address,0,nil,&size,&result) == noErr else { return [] }
        return result
    }

    static var headphones: Bool {
        guard let device = values(AudioObjectID(kAudioObjectSystemObject),kAudioHardwarePropertyDefaultOutputDevice).first else { return false }
        let output = kAudioDevicePropertyScopeOutput
        let streams = values(device,kAudioDevicePropertyStreams,scope:output)
        if streams.contains(where: { values($0,kAudioStreamPropertyTerminalType).first == kAudioStreamTerminalTypeHeadphones }) { return true }
        if values(device,kAudioDevicePropertyDataSource,scope:output).first == kAudioStreamTerminalTypeHeadphones { return true }
        var address = AudioObjectPropertyAddress(mSelector:kAudioObjectPropertyName,mScope:kAudioObjectPropertyScopeGlobal,mElement:0)
        var name: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout.size(ofValue:name))
        guard AudioObjectGetPropertyData(device,&address,0,nil,&size,&name) == noErr, let name else { return false }
        let label = (name.takeRetainedValue() as String).lowercased()
        return ["airpods","earbuds","earphones","headphones","headset","耳机","earpods","galaxy buds"].contains(where:label.contains)
    }
}

@MainActor final class Chimes {
    private var player: AVAudioPlayer?
    private var last = Date.distantPast

    func stop() {
        player?.stop()
        player = nil
    }

    func adjustVolume(_ volume:Double) {
        player?.setVolume(Float(volume),fadeDuration:0.04)
    }

    static func clip(_ cue:Cue,_ tone:Tone) -> URL? {
        Bundle.main.url(forResource:"\(tone)-\(cue)",withExtension:"wav",subdirectory:"Sounds")
    }

    func play(_ cue:Cue,settings:Effects,preview:Bool = false) -> Bool {
        if settings.headphones && !OutputRoute.headphones { stop(); return false }
        if !preview && Date().timeIntervalSince(last) < 0.35 { return true }
        guard let url = Self.clip(cue,settings.tone), let next = try? AVAudioPlayer(contentsOf:url) else { return false }
        stop()
        next.volume = Float(settings.volume)
        player = next
        last = Date()
        return next.play()
    }
}
