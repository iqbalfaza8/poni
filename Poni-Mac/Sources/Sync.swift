// Login dan pengendali sinkron: kapan mencatat, mengambil, menggabungkan, dan menyimpan.
import Combine
import Foundation

@MainActor
final class SyncState: ObservableObject {
    static let shared = SyncState()

    private struct Saved: Codable {
        var device = String(UUID().uuidString.prefix(8)).lowercased()
        var user = ""
        var email = ""
        var refresh = ""
        var verifier = ""
        var rev: Int64 = 0
        var dirty = true
        var done: Double = 0
        var doc = SyncDoc()
    }
    @Published private(set) var problem = ""
    @Published private(set) var done: Date?
    @Published private(set) var on = false             // sudah pernah masuk
    @Published private(set) var needsLogin = true
    private var saved = Saved()
    private var access = ""
    private var expires = Date.distantPast
    private var busy = false, again = false, applying = false
    private var turn = 0                               // naik saat akun diganti, supaya jawaban lama diabaikan
    private var asked = Date.distantPast
    private var soon: Task<Void, Never>?
    private lazy var live = Live { [weak self] in self?.now() }
    private var topicOf = "", topic = ""
    private static var file: URL { Disk.folder.appendingPathComponent("sinkron.json") }

    private init() {
        guard let raw = try? Data(contentsOf: SyncState.file), let s = try? JSONDecoder().decode(Saved.self, from: raw) else { return }
        saved = s
        on = !s.user.isEmpty
        needsLogin = s.refresh.isEmpty
        if s.done > 0 { done = Date(timeIntervalSince1970: s.done) }
    }
    private func save() {
        try? FileManager.default.createDirectory(at: Disk.folder, withIntermediateDirectories: true)
        guard let raw = try? JSONEncoder().encode(saved) else { return }
        // Berkas ini memuat sesi login: hanya pemilik akun Mac yang boleh membacanya, sejak pertama dibuat.
        let path = SyncState.file.path
        if !FileManager.default.fileExists(atPath: path) { FileManager.default.createFile(atPath: path, contents: nil, attributes: [.posixPermissions: 0o600]) }
        try? raw.write(to: SyncState.file, options: .atomic)
        try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: path)
    }

    var status: String {
        if !problem.isEmpty { return problem }
        if !on { return "Tugas, kalender, keuangan, air, sesi fokus, kota, dan aksen jadi sama di semua perangkat." }
        if needsLogin { return "Sesi " + saved.email + " habis. Masuk lagi untuk melanjutkan sinkron" }
        guard let d = done else { return "Menyinkronkan " + saved.email }
        let who = saved.doc.devices.sorted { $0.key < $1.key }.map { $0.value.s }.joined(separator: ", ")
        return saved.email + "\nTerakhir " + Fmt.date(d, "d MMM HH.mm") + ". Perangkat: " + who
    }

    // MARK: Login

    /// Alamat halaman login untuk dibuka di browser.
    func login() -> URL? {
        if SyncConfig.url.isEmpty { problem = "Versi ini belum diisi alamat Supabase"; return nil }
        problem = ""
        saved.verifier = SyncNet.verifier()
        save()
        return SyncNet.loginURL(saved.verifier)
    }
    /// Kembali dari browser membawa kode sekali pakai. Tanpa verifier di perangkat ini, kode itu tidak berguna.
    func back(_ url: URL) {
        guard url.absoluteString.hasPrefix(SyncConfig.redirect) else { return }
        let q = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        let v = saved.verifier
        guard let code = q.first(where: { $0.name == "code" })?.value, !v.isEmpty else {
            let e = q.first { $0.name == "error_description" }?.value?.replacingOccurrences(of: "+", with: " ")
            problem = "Login belum berhasil" + (e.map { ": " + $0 } ?? ". Coba lagi")
            return
        }
        saved.verifier = ""
        problem = "Menyelesaikan login"
        turn += 1
        let t = turn
        Task { @MainActor in
            do {
                let s = try await SyncNet.exchange(code, v)
                if t == self.turn { self.entered(s) }
            } catch {
                if t == self.turn { self.problem = error is SyncNet.Refused ? "Login ditolak. Coba lagi" : SyncNet.explain(error) }
            }
        }
    }
    private func entered(_ s: SyncSession) {
        if s.user != saved.user {                      // akun yang sama melanjutkan catatan sebelumnya
            saved = Saved(device: saved.device)
            done = nil
        }
        saved.user = s.user
        saved.email = s.email
        saved.doc.devices[saved.device] = SyncValue(s: Host.current().localizedName ?? "Mac", m: Date().ms)
        saved.dirty = true
        busy = false
        again = false
        problem = ""
        on = true
        keep(s)
        now()
    }
    /// Kunci segar dipakai sekali lalu diganti, jadi yang baru langsung disimpan.
    private func keep(_ s: SyncSession) {
        access = s.access
        expires = s.expires
        saved.refresh = s.refresh
        needsLogin = false
        save()
    }
    /// Keluar dari perangkat ini saja. Data di perangkat dan di akun tetap ada.
    func logout() {
        let a = access
        turn += 1
        soon?.cancel()
        live.tick("")
        access = ""
        on = false
        needsLogin = true
        busy = false
        problem = ""
        done = nil
        saved = Saved(device: saved.device)
        save()
        if !a.isEmpty { Task { await SyncNet.logout(a) } }
    }

    // MARK: Kapan sinkron

    /// Data baru saja berubah.
    func touch() {
        if !on || applying { return }
        record()
        if saved.dirty { later(0.08) }
    }
    /// Dipanggil tiap detik. Perubahan dikabarkan lewat sambungan langsung; tanpa itu, bertanya tiap 3 detik.
    func poll(away: Double) {
        if needsLogin { live.tick(""); return }
        if saved.user != topicOf { topicOf = saved.user; topic = "poni-" + SyncNet.challenge("poni-siaran:" + saved.user) }
        live.tick(topic)
        if busy { return }
        let gap: Double = !problem.isEmpty ? 15 : (live.on ? 20 : (away > 900 ? 30 : 2.5))
        if Date().timeIntervalSince(asked) > gap { now() }
    }

    private func later(_ seconds: Double) {
        soon?.cancel()
        soon = Task { @MainActor in
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            if !Task.isCancelled { self.now() }
        }
    }
    private func record() {
        if saved.doc.record(AppModel.shared.exportSync(), device: saved.device, now: Date().ms) { saved.dirty = true; save() }
    }
    func now() {
        if needsLogin { return }
        if busy { again = true; return }
        busy = true
        asked = Date()
        record()
        let t = turn
        Task { @MainActor in
            var bad = ""
            do { try await self.run(t) } catch { bad = SyncNet.explain(error) }
            if t != self.turn { return }
            self.busy = false
            self.problem = self.needsLogin ? "" : bad
            if !bad.isEmpty { self.again = false; return }
            // Ditulis ke disk paling sering semenit sekali; data yang berubah sudah disimpan di run().
            let at = Date().timeIntervalSince1970
            if at - self.saved.done > 60 { self.saved.done = at; self.save() }
            self.done = Date()
            if self.again || self.saved.dirty { self.again = false; self.later(0.08) }
        }
    }
    private func renew(_ t: Int) async throws {
        do {
            let s = try await SyncNet.renew(saved.refresh)
            if t == turn { keep(s) }
        } catch {
            if t == turn, let r = error as? SyncNet.Refused, [400, 401, 403].contains(r.code) {
                access = ""
                saved.refresh = ""
                needsLogin = true
                save()
            }
            throw error
        }
    }
    /// Menjalankan permintaan dengan sesi yang masih berlaku; bila ditolak, sesi diperbarui sekali lalu dicoba lagi.
    private func signed<T>(_ t: Int, _ work: (String) async throws -> T) async throws -> T {
        if access.isEmpty || expires.timeIntervalSinceNow < 60 { try await renew(t) }
        do { return try await work(access) } catch let r as SyncNet.Refused where r.code == 401 {
            try await renew(t)
            return try await work(access)
        }
    }
    private func run(_ t: Int) async throws {
        // Biasanya versi server sudah diketahui, jadi langsung disimpan.
        if saved.dirty && saved.rev > 0 {
            if try await push(t, saved.rev) || t != turn { return }
        }
        for _ in 0..<6 {
            let at = saved.rev
            let got = try await signed(t) { try await SyncNet.fetch($0, at) }
            if t != turn { return }
            if got.rev == 0 && saved.rev != 0 { saved.dirty = true }     // server dikosongkan: isi lagi dari sini
            if got.rev == saved.rev && got.doc == nil && !saved.dirty { return }     // tidak ada yang baru
            saved.rev = got.rev
            if let d = got.doc {
                record()                                                  // jangan lewatkan ketikan yang terjadi selama menunggu jaringan
                saved.doc.merge(d)
                saved.dirty = saved.doc != d
                applying = true
                AppModel.shared.takeSync(saved.doc.snap())
                applying = false
            }
            save()
            if !saved.dirty { return }
            if try await push(t, got.rev) || t != turn { return }
            // Perangkat lain lebih dulu menyimpan: ambil, gabung, coba lagi.
        }
    }
    private func push(_ t: Int, _ at: Int64) async throws -> Bool {
        let sent = saved.doc
        let n = try await signed(t) { try await SyncNet.store($0, sent, at) }
        if t != turn || n <= 0 { return false }
        saved.rev = n
        saved.dirty = saved.doc != sent
        save()
        live.tell()
        return true
    }
}

// MARK: - Jembatan ke data aplikasi

extension AppModel {
    private static func place(_ c: City) -> String { String(format: "%.4f;%.4f;%.2f;", locale: Locale(identifier: "en_US_POSIX"), c.lat, c.lon, c.tz) + c.name }

    func exportSync() -> SyncSnap {
        var s = SyncSnap()
        for t in data.tasks { s.tasks[t.id.uuidString] = SyncItem(text: t.text, done: t.done, timed: t.timed, due: t.due?.ms) }
        for m in data.money { s.money[m.id.uuidString] = SyncItem(text: m.text, amount: Int64(m.amount), at: m.at.ms) }
        s.water = data.water.mapValues { Int64($0) }
        s.sessions = data.sessions.mapValues { Int64($0) }
        s.set = ["city": AppModel.place(data.city), "accent": data.accent.uppercased(), "focusMin": "\(data.focusMin)", "breakMin": "\(data.breakMin)", "waterGoal": "\(data.waterGoal)"]
        return s
    }

    /// Menerapkan hasil gabungan dalam satu perubahan. Tidak menyentuh apa pun bila isinya sudah sama.
    func takeSync(_ s: SyncSnap) {
        var d = data
        var hit = false
        let now = Date()
        let had = d.tasks.count + d.money.count
        d.tasks.removeAll { s.tasks[$0.id.uuidString] == nil }
        d.money.removeAll { s.money[$0.id.uuidString] == nil }
        if d.tasks.count + d.money.count != had { hit = true }
        for (id, i) in s.tasks {
            guard let u = UUID(uuidString: id) else { continue }
            let timed = i.timed == true
            if let k = d.tasks.firstIndex(where: { $0.id == u }) {
                let t = d.tasks[k]
                if t.text == i.text && t.done == (i.done == true) && t.timed == timed && t.due?.ms == i.due { continue }
                if t.due?.ms != i.due { d.tasks[k].due = i.due.map { Date(ms: $0) }; d.tasks[k].notified = timed && (d.tasks[k].due ?? now) <= now }
                d.tasks[k].text = i.text ?? ""
                d.tasks[k].done = i.done == true
                d.tasks[k].timed = timed
            } else {
                let due = i.due.map { Date(ms: $0) }
                d.tasks.insert(TodoItem(id: u, text: i.text ?? "", done: i.done == true, due: due, timed: timed, notified: timed && (due ?? now) <= now), at: 0)
            }
            hit = true
        }
        for (id, i) in s.money {
            guard let u = UUID(uuidString: id) else { continue }
            let amount = Int(i.amount ?? 0), at = i.at ?? 0
            if let k = d.money.firstIndex(where: { $0.id == u }) {
                let m = d.money[k]
                if m.text == i.text && m.amount == amount && m.at.ms == at { continue }
                d.money[k].text = i.text ?? ""
                d.money[k].amount = amount
                d.money[k].at = Date(ms: at)
            } else { d.money.append(MoneyItem(id: u, text: i.text ?? "", amount: amount, at: Date(ms: at))) }
            hit = true
        }
        for (k, v) in s.water where d.water[k] != Int(v) { d.water[k] = Int(v); hit = true }
        for (k, v) in s.sessions where d.sessions[k] != Int(v) { d.sessions[k] = Int(v); hit = true }
        func number(_ k: String, _ old: Int, _ range: ClosedRange<Int>) -> Int {
            guard let v = s.set[k], let n = Int(v) else { return old }
            return max(range.lowerBound, min(range.upperBound, n))
        }
        let f = number("focusMin", d.focusMin, 1...180), b = number("breakMin", d.breakMin, 1...120), g = number("waterGoal", d.waterGoal, 100...20000)
        let minutes = f != d.focusMin || b != d.breakMin
        if minutes || g != d.waterGoal { d.focusMin = f; d.breakMin = b; d.waterGoal = g; hit = true }
        if let a = s.set["accent"], a.count == 6, UInt32(a, radix: 16) != nil, a.uppercased() != d.accent.uppercased() { d.accent = a; hit = true }
        var moved: City?
        if let c = s.set["city"], c != AppModel.place(d.city) {
            let p = c.split(separator: ";", maxSplits: 3, omittingEmptySubsequences: false).map(String.init)
            if p.count == 4, let lat = Double(p[0]), let lon = Double(p[1]), let tz = Double(p[2]) { moved = City(name: p[3], lat: lat, lon: lon, tz: tz) }
        }
        let still = !focusActive
        if hit { data = d; feel(.kaget) }          // kabar dari perangkat lain
        if minutes && still { resetFocus(fBreak) }
        if let c = moved { setCity(c) }
    }
}
