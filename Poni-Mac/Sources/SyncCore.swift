// Dokumen sinkron. Perilakunya harus sama persis dengan SyncDoc.java di Android.
// Tiap item membawa waktu ubah (m); yang terbaru menang. Air dan sesi dihitung per perangkat lalu dijumlahkan.
import Foundation

struct SyncItem: Codable, Equatable {
    var m: Int64 = 0
    var x: Bool? = nil             // true = sudah dihapus
    var text: String? = nil
    var done: Bool? = nil
    var timed: Bool? = nil
    var due: Int64? = nil          // milidetik sejak 1970
    var amount: Int64? = nil
    var at: Int64? = nil
    var gone: Bool { x == true }
    func same(_ o: SyncItem) -> Bool {
        gone == o.gone && text == o.text && done == o.done && timed == o.timed && due == o.due && amount == o.amount && at == o.at
    }
}
struct SyncCount: Codable, Equatable { var n: Int64; var m: Int64 }
struct SyncValue: Codable, Equatable { var s: String; var m: Int64 }

/// Isi aplikasi saat ini, tanpa catatan waktu.
struct SyncSnap {
    var tasks: [String: SyncItem] = [:]
    var money: [String: SyncItem] = [:]
    var water: [String: Int64] = [:]
    var sessions: [String: Int64] = [:]
    var set: [String: String] = [:]
}

struct SyncError: Error { let text: String }

struct SyncDoc: Codable, Equatable {
    var v = 1
    var tasks: [String: SyncItem] = [:]
    var money: [String: SyncItem] = [:]
    var water: [String: [String: SyncCount]] = [:]
    var sessions: [String: [String: SyncCount]] = [:]
    var set: [String: SyncValue] = [:]
    var devices: [String: SyncValue] = [:]

    // MARK: Mencatat perubahan

    /// Membandingkan isi aplikasi dengan dokumen, lalu memberi waktu pada yang berubah.
    mutating func record(_ s: SyncSnap, device: String, now: Int64) -> Bool {
        let a = SyncDoc.items(&tasks, s.tasks, now)
        let b = SyncDoc.items(&money, s.money, now)
        let c = SyncDoc.counts(&water, s.water, device, now)
        let d = SyncDoc.counts(&sessions, s.sessions, device, now)
        var e = false
        for (k, value) in s.set {
            let old = set[k]
            if let o = old, o.s == value { continue }
            // Pertama kali: waktu 0, supaya pengaturan bawaan tidak mengalahkan pilihan dari perangkat lain.
            set[k] = SyncValue(s: value, m: old == nil ? 0 : max(now, old!.m + 1))
            e = true
        }
        return a || b || c || d || e
    }
    private static func items(_ doc: inout [String: SyncItem], _ app: [String: SyncItem], _ now: Int64) -> Bool {
        var hit = false
        for (id, item) in app {
            let old = doc[id]
            if let o = old, o.same(item) { continue }
            var it = item
            it.m = old == nil ? now : max(now, old!.m + 1)
            doc[id] = it
            hit = true
        }
        for (id, old) in doc {
            if old.gone {
                if now - old.m > 120 * 86_400_000 { doc[id] = nil; hit = true }
            } else if app[id] == nil {
                doc[id] = SyncItem(m: max(now, old.m + 1), x: true)
                hit = true
            }
        }
        return hit
    }
    private static func sum(_ c: [String: SyncCount]?) -> Int64 { (c ?? [:]).values.reduce(0) { $0 + $1.n } }
    private static func counts(_ doc: inout [String: [String: SyncCount]], _ app: [String: Int64], _ device: String, _ now: Int64) -> Bool {
        var hit = false
        for (day, total) in app {
            let raw = sum(doc[day])
            if max(0, raw) == total { continue }
            let old = doc[day]?[device]
            doc[day, default: [:]][device] = SyncCount(n: (old?.n ?? 0) + total - raw, m: old == nil ? now : max(now, old!.m + 1))
            hit = true
        }
        return hit
    }

    // MARK: Menggabungkan

    mutating func merge(_ o: SyncDoc) {
        tasks.merge(o.tasks) { a, b in b.m >= a.m ? b : a }
        money.merge(o.money) { a, b in b.m >= a.m ? b : a }
        for (day, l) in o.water { water[day, default: [:]].merge(l) { a, b in b.m >= a.m ? b : a } }
        for (day, l) in o.sessions { sessions[day, default: [:]].merge(l) { a, b in b.m >= a.m ? b : a } }
        set.merge(o.set) { a, b in b.m >= a.m ? b : a }
        devices.merge(o.devices) { a, b in b.m >= a.m ? b : a }
    }
    func snap() -> SyncSnap {
        SyncSnap(tasks: tasks.filter { !$0.value.gone }, money: money.filter { !$0.value.gone },
                 water: water.mapValues { max(0, SyncDoc.sum($0)) }, sessions: sessions.mapValues { max(0, SyncDoc.sum($0)) }, set: set.mapValues { $0.s })
    }

    func write() throws -> String { String(decoding: try JSONEncoder().encode(self), as: UTF8.self) }
    static func read(_ s: String) throws -> SyncDoc {
        struct Version: Decodable { let v: Int }
        let raw = Data(s.utf8)
        if try JSONDecoder().decode(Version.self, from: raw).v != 1 { throw SyncError(text: "Data sinkron dibuat Poni yang lebih baru. Perbarui Poni di perangkat ini") }
        return try JSONDecoder().decode(SyncDoc.self, from: raw)
    }
}

extension Date {
    var ms: Int64 { Int64((timeIntervalSince1970 * 1000).rounded()) }
    init(ms: Int64) { self.init(timeIntervalSince1970: Double(ms) / 1000) }
}
