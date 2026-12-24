// Memperbarui diri dari GitHub: unduh, periksa keaslian, ganti Poni.app, lalu buka lagi.
import AppKit
import Combine
import Foundation

@MainActor
final class UpdateState: ObservableObject {
    static let shared = UpdateState()
    @Published private(set) var status = ""
    @Published private(set) var ready: URL?
    private var next = Date().addingTimeInterval(40)
    private var busy = false
    static let current = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
    private init() {}

    /// Dipanggil tiap detik. Memeriksa tiap enam jam; dipasang saat Mac sedang ditinggal, supaya tidak mengganggu.
    func poll(open: Bool, away: Double) {
        if ready != nil && !open && !AppModel.shared.focusActive && away > 120 { install(); return }
        if !busy && ready == nil && Date() > next { Task { await check(false) } }
    }
    func check(_ loud: Bool) async {
        if busy { return }
        busy = true
        defer { busy = false }
        next = Date().addingTimeInterval(6 * 3600)
        if loud { status = "Memeriksa" }
        do {
            let list = try await get(UpdateCheck.repo + "/releases/latest/download/poni.json")
            let sig = String(decoding: try await get(UpdateCheck.repo + "/releases/latest/download/poni.json.sig"), as: UTF8.self)
            guard let item = UpdateCheck.item(list, sig) else { status = "Update ditolak karena tidak asli"; return }
            // Tidak pernah mundur ke versi lama, walau daftarnya sah.
            if !UpdateCheck.newer(item.version, than: UpdateState.current) { status = loud ? "Sudah versi terbaru" : ""; return }
            status = "Mengunduh versi " + item.version
            let zip = try await get(item.url)
            if !UpdateCheck.matches(zip, item.sha256) { status = "Update ditolak karena tidak asli"; return }
            let dir = Disk.folder.appendingPathComponent("update", isDirectory: true)
            try? FileManager.default.removeItem(at: dir)
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            let file = dir.appendingPathComponent("Poni.zip")
            try zip.write(to: file)
            let code = await Task.detached { UpdateState.run("/usr/bin/ditto", ["-x", "-k", file.path, dir.path]) }.value
            let app = dir.appendingPathComponent("Poni.app")
            if code != 0 || Bundle(url: app)?.bundleIdentifier != Bundle.main.bundleIdentifier { status = "Update rusak. Dicoba lagi nanti"; return }
            ready = app
            status = "Versi " + item.version + " siap dipasang"
        } catch { status = loud ? "Belum bisa memeriksa update" : "" }
    }
    private func get(_ s: String) async throws -> Data {
        guard let u = URL(string: s) else { throw URLError(.badURL) }
        let (d, r) = try await URLSession.shared.data(for: URLRequest(url: u, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 120))
        if (r as? HTTPURLResponse)?.statusCode != 200 { throw URLError(.badServerResponse) }
        return d
    }
    nonisolated static func run(_ path: String, _ args: [String]) -> Int32 {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: path)
        p.arguments = args
        do { try p.run() } catch { return -1 }
        p.waitUntilExit()
        return p.terminationStatus
    }
    func install() {
        guard let new = ready else { return }
        ready = nil
        let here = Bundle.main.bundleURL
        do {
            _ = try FileManager.default.replaceItemAt(here, withItemAt: new)
            AppModel.shared.saveNow()
            // Pembuka menunggu Poni lama selesai menutup. Alamatnya dikirim sebagai argumen, bukan disisipkan ke perintah.
            let p = Process()
            p.executableURL = URL(fileURLWithPath: "/bin/sh")
            p.arguments = ["-c", "while kill -0 \"$1\" 2>/dev/null; do sleep 0.2; done; exec /usr/bin/open \"$2\"", "poni", "\(ProcessInfo.processInfo.processIdentifier)", here.path]
            try p.run()
            NSApp.terminate(nil)
        } catch { status = "Update gagal dipasang: " + error.localizedDescription }
    }
}
