// Sambungan langsung ke Supabase Realtime (WebSocket). Isinya hanya kabar "ada yang baru", tanpa data apa pun;
// datanya tetap diambil lewat jalur biasa yang memeriksa akun. Bila sambungan ini putus, sinkron kembali bertanya berkala.
import Foundation

@MainActor
final class Live {
    private(set) var on = false
    private let news: @MainActor () -> Void
    private var task: URLSessionWebSocketTask?
    private var topic = ""
    private var retryAt = Date.distantPast, beatAt = Date.distantPast, heard = Date.distantPast
    private var fails = 0, ref = 1

    init(news: @escaping @MainActor () -> Void) { self.news = news }

    /// Dipanggil tiap detik. Topik kosong berarti belum masuk.
    func tick(_ want: String) {
        if want != topic { close(); topic = want; retryAt = .distantPast; fails = 0 }
        if topic.isEmpty { return }
        let now = Date()
        if task == nil { if now >= retryAt { open() } }
        else if now.timeIntervalSince(heard) > 70 { drop() }      // detak dijawab tiap 25 detik; lebih lama dari ini berarti sambungannya mati
        else if on && now.timeIntervalSince(beatAt) > 25 { beatAt = now; send("phoenix", "heartbeat", [:]) }
    }
    /// Memberi tahu perangkat lain di akun yang sama.
    func tell() { if on { send("realtime:" + topic, "broadcast", ["type": "broadcast", "event": "baru", "payload": [String: Any]()]) } }
    func close() {
        on = false
        let t = task
        task = nil
        t?.cancel(with: .goingAway, reason: nil)
    }
    private func drop(_ wait: Double? = nil) {
        close()
        retryAt = Date().addingTimeInterval(wait ?? min(60, 2 * pow(2, Double(min(5, fails)))))
        fails += 1
    }
    private func open() {
        guard let u = URL(string: "ws" + SyncConfig.url.dropFirst(4) + "/realtime/v1/websocket?apikey=" + SyncConfig.key + "&vsn=1.0.0") else { return }
        let t = URLSession.shared.webSocketTask(with: u)
        task = t
        heard = Date()
        listen(t)
        t.resume()
        let cast: [String: Any] = ["self": false, "ack": false]
        send("realtime:" + topic, "phx_join", ["config": ["broadcast": cast, "private": false] as [String: Any]])
    }
    private func send(_ to: String, _ event: String, _ body: [String: Any]) {
        if event != "phx_join" { ref += 1 }
        let o: [String: Any] = ["topic": to, "event": event, "payload": body, "ref": event == "phx_join" ? "1" : "\(ref)", "join_ref": "1"]
        guard let t = task, let d = try? JSONSerialization.data(withJSONObject: o) else { return }
        t.send(.string(String(decoding: d, as: UTF8.self))) { _ in }       // bila gagal, pendengarnya yang menyadari
    }
    private func listen(_ t: URLSessionWebSocketTask) {
        t.receive { [weak self] r in
            Task { @MainActor in
                guard let self = self, self.task === t else { return }
                switch r {
                case .success(let m):
                    self.heard = Date()
                    if case .string(let s) = m { self.got(s) }
                    if self.task === t { self.listen(t) }
                case .failure: self.drop()
                }
            }
        }
    }
    private func got(_ s: String) {
        guard let o = (try? JSONSerialization.jsonObject(with: Data(s.utf8))) as? [String: Any], let p = o["payload"] as? [String: Any] else { return }
        switch o["event"] as? String {
        case "phx_reply" where o["ref"] as? String == "1":
            if p["status"] as? String != "ok" { drop(600); return }
            on = true
            fails = 0
            beatAt = Date()
            news()                                  // menyusul yang terlewat
        case "broadcast" where p["event"] as? String == "baru": news()
        case "phx_close", "phx_error": drop()
        default: break
        }
    }
}
