// Jembatan ke macOS: musik, suara, kecerahan, baterai, dan pintasan.
import AppKit
import Carbon.HIToolbox
import CoreAudio
import AudioToolbox
import IOKit.ps
import ServiceManagement
import SwiftUI

enum Shell {
    @discardableResult
    static func run(_ path: String, _ args: [String], wait: Bool = false) -> Int32 {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: path)
        p.arguments = args
        p.standardError = FileHandle.nullDevice
        p.standardOutput = FileHandle.nullDevice
        do { try p.run() } catch { return -1 }
        if !wait { return 0 }
        p.waitUntilExit()
        return p.terminationStatus
    }
    static func open(_ url: String) {
        if let u = URL(string: url) { NSWorkspace.shared.open(u) }
    }
}

// MARK: - Suara

enum Sound {
    private static func device(_ input: Bool) -> AudioDeviceID? {
        var id = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var a = AudioObjectPropertyAddress(
            mSelector: input ? kAudioHardwarePropertyDefaultInputDevice : kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
        let ok = AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &a, 0, nil, &size, &id)
        return ok == noErr && id != 0 ? id : nil
    }
    private static func address(_ selector: AudioObjectPropertySelector, _ input: Bool) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: input ? kAudioDevicePropertyScopeInput : kAudioDevicePropertyScopeOutput,
                                   mElement: kAudioObjectPropertyElementMain)
    }

    /// 0 sampai 1, atau nil bila perangkat tidak bisa diatur (misalnya monitor HDMI).
    static var volume: Double? {
        guard let id = device(false) else { return nil }
        var a = address(kAudioHardwareServiceDeviceProperty_VirtualMainVolume, false)
        guard AudioObjectHasProperty(id, &a) else { return nil }
        var v = Float32(0)
        var size = UInt32(MemoryLayout<Float32>.size)
        return AudioObjectGetPropertyData(id, &a, 0, nil, &size, &v) == noErr ? Double(v) : nil
    }
    static func setVolume(_ x: Double) {
        guard let id = device(false) else { return }
        var a = address(kAudioHardwareServiceDeviceProperty_VirtualMainVolume, false)
        guard AudioObjectHasProperty(id, &a) else { return }
        var v = Float32(max(0, min(1, x)))
        AudioObjectSetPropertyData(id, &a, 0, nil, UInt32(MemoryLayout<Float32>.size), &v)
        if x > 0 { setMuted(false, input: false) }
    }
    static func muted(input: Bool) -> Bool? {
        guard let id = device(input) else { return nil }
        var a = address(kAudioDevicePropertyMute, input)
        guard AudioObjectHasProperty(id, &a) else { return nil }
        var v = UInt32(0)
        var size = UInt32(MemoryLayout<UInt32>.size)
        return AudioObjectGetPropertyData(id, &a, 0, nil, &size, &v) == noErr ? v == 1 : nil
    }
    static func setMuted(_ on: Bool, input: Bool) {
        guard let id = device(input) else { return }
        var a = address(kAudioDevicePropertyMute, input)
        guard AudioObjectHasProperty(id, &a) else { return }
        var v = UInt32(on ? 1 : 0)
        AudioObjectSetPropertyData(id, &a, 0, nil, UInt32(MemoryLayout<UInt32>.size), &v)
    }
}

// MARK: - Layar dan daya

/// macOS tidak menyediakan cara resmi untuk ini. Bila fungsinya tidak ada, kontrolnya disembunyikan.
enum Display {
    private typealias GetFn = @convention(c) (UInt32, UnsafeMutablePointer<Float>) -> Int32
    private typealias SetFn = @convention(c) (UInt32, Float) -> Int32
    private static let lib = dlopen("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_LAZY)

    static var brightness: Double? {
        guard let lib = lib, let s = dlsym(lib, "DisplayServicesGetBrightness") else { return nil }
        var v: Float = -1
        let r = unsafeBitCast(s, to: GetFn.self)(CGMainDisplayID(), &v)
        return r == 0 && v >= 0 ? Double(v) : nil
    }
    static func setBrightness(_ x: Double) {
        guard let lib = lib, let s = dlsym(lib, "DisplayServicesSetBrightness") else { return }
        _ = unsafeBitCast(s, to: SetFn.self)(CGMainDisplayID(), Float(max(0.02, min(1, x))))
    }
    static func lock() {
        typealias LockFn = @convention(c) () -> Int32
        if let l = dlopen("/System/Library/PrivateFrameworks/login.framework/Versions/Current/login", RTLD_LAZY), let s = dlsym(l, "SACLockScreenImmediate") {
            _ = unsafeBitCast(s, to: LockFn.self)()
        } else {
            Shell.run("/usr/bin/pmset", ["displaysleepnow"])
        }
    }
}

struct BatteryInfo: Equatable {
    var percent: Int
    var charging: Bool

    static func read() -> BatteryInfo? {
        guard let blob = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(blob)?.takeRetainedValue() as? [CFTypeRef] else { return nil }
        for s in list {
            guard let d = IOPSGetPowerSourceDescription(blob, s)?.takeUnretainedValue() as? [String: Any],
                  let now = d[kIOPSCurrentCapacityKey] as? Int, let top = d[kIOPSMaxCapacityKey] as? Int, top > 0 else { continue }
            let ac = (d[kIOPSPowerSourceStateKey] as? String) == kIOPSACPowerValue
            return BatteryInfo(percent: now * 100 / top, charging: ac)
        }
        return nil
    }
}

enum Away {
    /// Detik sejak mouse atau papan ketik terakhir dipakai.
    static var seconds: Double {
        guard let any = CGEventType(rawValue: UInt32.max) else { return 0 }
        return CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: any)
    }
}

enum Login {
    static var on: Bool { SMAppService.mainApp.status == .enabled }
    static func set(_ on: Bool) -> Bool {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            return true
        } catch { return false }
    }
}

// MARK: - Pintasan global (Control + Option + N)

@MainActor
enum HotKey {
    private static var ref: EventHotKeyRef?
    static func install() {
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, _ in
            DispatchQueue.main.async { AppModel.shared.toggle() }
            return noErr
        }, 1, &spec, nil, nil)
        let id = EventHotKeyID(signature: OSType(0x504F4E49), id: 1)
        RegisterEventHotKey(UInt32(kVK_ANSI_N), UInt32(controlKey | optionKey), id, GetApplicationEventTarget(), 0, &ref)
    }
}

// MARK: - Musik (aplikasi Music dan Spotify)

/// macOS 15.4 ke atas menutup akses "sedang diputar" untuk aplikasi pihak ketiga,
/// jadi Poni bertanya langsung ke Music dan Spotify lewat AppleScript.
@MainActor
final class MediaState: NSObject, ObservableObject {
    @Published var has = false
    @Published var playing = false
    @Published var title = ""
    @Published var artist = ""
    @Published var art: NSImage?
    @Published var tint: Color?
    @Published var length = 0.0
    private var position = 0.0
    private var stamp = Date()
    private var app = ""
    private var key = ""
    private var scripts: [String: NSAppleScript] = [:]
    private var denied: [String: Date] = [:]
    var trackChanged: (() -> Void)?

    static let music = "com.apple.Music"
    static let spotify = "com.spotify.client"

    func start() {
        let c = DistributedNotificationCenter.default()
        for n in ["com.apple.Music.playerInfo", "com.spotify.client.PlaybackStateChanged"] {
            c.addObserver(self, selector: #selector(changed), name: Notification.Name(n), object: nil, suspensionBehavior: .deliverImmediately)
        }
        refresh()
    }
    @objc private func changed() { refresh() }

    var now: Double {
        let p = playing ? position + Date().timeIntervalSince(stamp) : position
        return max(0, length > 0 ? min(length, p) : p)
    }

    private func running(_ id: String) -> Bool { !NSRunningApplication.runningApplications(withBundleIdentifier: id).isEmpty }

    private func execute(_ source: String, _ id: String) -> NSAppleEventDescriptor? {
        // Setelah izin ditolak, jangan bertanya terus.
        if let d = denied[id], Date().timeIntervalSince(d) < 60 { return nil }
        let script: NSAppleScript
        if let s = scripts[source] { script = s } else {
            guard let s = NSAppleScript(source: source) else { return nil }
            scripts[source] = s
            script = s
        }
        var err: NSDictionary?
        let r = script.executeAndReturnError(&err)
        if let e = err {
            if let n = e[NSAppleScript.errorNumber] as? Int, n == -1743 { denied[id] = Date() }
            return nil
        }
        return r
    }

    func refresh() {
        var best: (id: String, d: NSAppleEventDescriptor)?
        for id in [MediaState.spotify, MediaState.music] where running(id) {
            let spot = id == MediaState.spotify
            let len = spot ? "((duration of current track) / 1000)" : "(duration of current track)"
            let extra = spot ? "artwork url of current track" : "\"\""
            let source = """
            tell application id "\(id)"
                if player state is stopped then return {"stopped"}
                return {(player state as text), name of current track, artist of current track, \(len), player position, \(extra)}
            end tell
            """
            guard let d = execute(source, id), d.numberOfItems >= 6 else { continue }
            let isPlaying = d.atIndex(1)?.stringValue == "playing"
            if best == nil || isPlaying { best = (id, d) }
            if isPlaying { break }
        }
        guard let b = best else {
            if has { has = false; playing = false; art = nil; tint = nil; key = "" }
            return
        }
        app = b.id
        playing = b.d.atIndex(1)?.stringValue == "playing"
        title = b.d.atIndex(2)?.stringValue ?? ""
        artist = b.d.atIndex(3)?.stringValue ?? ""
        length = b.d.atIndex(4)?.doubleValue ?? 0
        position = b.d.atIndex(5)?.doubleValue ?? 0
        stamp = Date()
        has = !title.isEmpty
        let k = title + "\n" + artist
        if k != key {
            key = k
            art = nil
            tint = nil
            loadArt(b.id, b.d.atIndex(6)?.stringValue ?? "", k)
            if playing { trackChanged?() }
        }
    }

    private func loadArt(_ id: String, _ url: String, _ k: String) {
        if id == MediaState.spotify {
            guard let u = URL(string: url), u.scheme == "https" else { return }
            Task { @MainActor in
                guard let (raw, _) = try? await URLSession.shared.data(from: u), self.key == k else { return }
                self.setArt(NSImage(data: raw))
            }
        } else {
            let source = "tell application id \"\(id)\" to return data of artwork 1 of current track"
            if let d = execute(source, id) { setArt(NSImage(data: d.data)) }
        }
    }
    private func setArt(_ i: NSImage?) {
        art = i
        if let i = i { tint = Dominant.color(i) }
    }

    func command(_ what: String) {
        guard has else { return }
        let verb = what == "next" ? "next track" : what == "prev" ? "previous track" : "playpause"
        if what == "play" { position = now; stamp = Date(); playing.toggle() }
        _ = execute("tell application id \"\(app)\" to \(verb)", app)
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 350_000_000)
            self.refresh()
        }
    }
    func seek(_ f: Double) {
        guard has, length > 0 else { return }
        let t = Int(length * f)
        // Skrip ini berubah-ubah, jadi tidak disimpan di cache.
        var err: NSDictionary?
        NSAppleScript(source: "tell application id \"\(app)\" to set player position to \(t)")?.executeAndReturnError(&err)
        position = Double(t)
        stamp = Date()
    }
}

/// Warna paling hidup dari sampul, dicerahkan supaya terbaca di atas hitam.
enum Dominant {
    static func color(_ image: NSImage) -> Color? {
        guard let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
        let n = 16
        var px = [UInt8](repeating: 0, count: n * n * 4)
        let space = CGColorSpaceCreateDeviceRGB()
        let drawn: Bool = px.withUnsafeMutableBytes { (buf: UnsafeMutableRawBufferPointer) -> Bool in
            guard let c = CGContext(data: buf.baseAddress, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n * 4, space: space,
                                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            c.interpolationQuality = .medium
            c.draw(cg, in: CGRect(x: 0, y: 0, width: n, height: n))
            return true
        }
        if !drawn { return nil }
        var r = 0.0, g = 0.0, b = 0.0, w = 0.0
        var i = 0
        while i < px.count {
            let pr = Double(px[i]), pg = Double(px[i + 1]), pb = Double(px[i + 2])
            let top = max(pr, max(pg, pb)), low = min(pr, min(pg, pb))
            if top > 0 {
                let sat = (top - low) / top
                let k = sat * sat * top / 255
                r += pr * k
                g += pg * k
                b += pb * k
                w += k
            }
            i += 4
        }
        if w < 4 { return nil }
        r /= w
        g /= w
        b /= w
        let s = 235 / max(1, max(r, max(g, b)))
        func lift(_ v: Double) -> Double { let x = v * s; return min(1, (x + (235 - x) * 0.28) / 255) }
        return Color(red: lift(r), green: lift(g), blue: lift(b))
    }
}
