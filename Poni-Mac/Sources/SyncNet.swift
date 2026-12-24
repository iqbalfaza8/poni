// Percakapan dengan Supabase: login Google (OAuth PKCE), sesi, dan data. Sama dengan Sync.java di Android.
import CommonCrypto
import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

struct SyncSession {
    var access = ""
    var refresh = ""
    var expires = Date.distantPast
    var user = ""
    var email = ""
}

enum SyncNet {
    struct Refused: Error { let code: Int }
    private static func base64url(_ b: [UInt8]) -> String {
        Data(b).base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "")
    }
    static func verifier() -> String {
        var rng = SystemRandomNumberGenerator()
        return base64url((0..<48).map { _ in UInt8.random(in: 0...255, using: &rng) })
    }
    static func challenge(_ v: String) -> String {
        let b = Array(v.utf8)
        var out = [UInt8](repeating: 0, count: 32)
        _ = CC_SHA256(b, CC_LONG(b.count), &out)
        return base64url(out)
    }
    static func loginURL(_ verifier: String) -> URL? {
        var u = URLComponents(string: SyncConfig.url + "/auth/v1/authorize")
        u?.queryItems = [URLQueryItem(name: "provider", value: "google"), URLQueryItem(name: "redirect_to", value: SyncConfig.redirect),
                         URLQueryItem(name: "code_challenge", value: challenge(verifier)), URLQueryItem(name: "code_challenge_method", value: "s256")]
        return u?.url
    }

    private static func post(_ path: String, _ bearer: String?, _ body: [String: Any]) async throws -> Data {
        guard let u = URL(string: SyncConfig.url + path) else { throw SyncError(text: "Alamat Supabase tidak valid") }
        var r = URLRequest(url: u, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
        r.httpMethod = "POST"
        r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        r.setValue("application/json", forHTTPHeaderField: "Accept")
        r.setValue(SyncConfig.key, forHTTPHeaderField: "apikey")
        if let b = bearer { r.setValue("Bearer " + b, forHTTPHeaderField: "Authorization") }
        r.httpBody = try JSONSerialization.data(withJSONObject: body)
        let (d, reply): (Data, URLResponse)
        do { (d, reply) = try await URLSession.shared.data(for: r) } catch { throw SyncError(text: "Tidak bisa menghubungi server. Dicoba lagi otomatis") }
        let code = (reply as? HTTPURLResponse)?.statusCode ?? 0
        if code < 200 || code >= 300 { throw Refused(code: code) }
        return d
    }
    private static func session(_ grant: String, _ body: [String: Any]) async throws -> SyncSession {
        struct Reply: Decodable {
            struct User: Decodable { let id: String; let email: String? }
            let access_token: String, refresh_token: String
            let expires_in: Double?
            let user: User?
        }
        let r = try JSONDecoder().decode(Reply.self, from: try await post("/auth/v1/token?grant_type=" + grant, nil, body))
        return SyncSession(access: r.access_token, refresh: r.refresh_token, expires: Date().addingTimeInterval(r.expires_in ?? 3600), user: r.user?.id ?? "", email: r.user?.email ?? "")
    }
    static func exchange(_ code: String, _ verifier: String) async throws -> SyncSession { try await session("pkce", ["auth_code": code, "code_verifier": verifier]) }
    static func renew(_ refresh: String) async throws -> SyncSession { try await session("refresh_token", ["refresh_token": refresh]) }
    static func logout(_ access: String) async { _ = try? await post("/auth/v1/logout?scope=local", access, [:]) }

    /// Versi 0 berarti belum ada data. Dokumen kosong berarti tidak ada yang baru.
    static func fetch(_ access: String, _ rev: Int64) async throws -> (rev: Int64, doc: SyncDoc?) {
        struct Reply: Decodable { let rev: Int64; let data: String? }
        let d = try await post("/rest/v1/rpc/poni_get", access, ["p_rev": rev])
        let s = String(decoding: d, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        if s.isEmpty || s == "null" { return (0, nil) }
        let r = try JSONDecoder().decode(Reply.self, from: d)
        guard let text = r.data else { return (r.rev, nil) }
        return (r.rev, try SyncDoc.read(text))
    }
    /// Versi baru, atau -1 bila perangkat lain lebih dulu menyimpan.
    static func store(_ access: String, _ doc: SyncDoc, _ rev: Int64) async throws -> Int64 {
        let d = try await post("/rest/v1/rpc/poni_put", access, ["p_rev": rev, "p_data": try doc.write()])
        guard let n = Int64(String(decoding: d, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)) else { throw SyncError(text: "Jawaban server tidak dikenali") }
        return n
    }
    static func explain(_ e: Error) -> String {
        if let r = e as? Refused {
            switch r.code {
            case 404: return "Skrip poni-supabase.sql belum dijalankan"
            case 401, 403: return "Akses ditolak Supabase"
            case 540: return "Proyek Supabase sedang dijeda"
            default: return "Supabase menolak (\(r.code))"
            }
        }
        return (e as? SyncError)?.text ?? "Sinkron gagal"
    }
}
