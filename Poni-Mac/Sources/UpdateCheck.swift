// Memeriksa keaslian update. Tidak ada kode tampilan di sini, supaya bisa diuji sendiri.
import CryptoKit
import Foundation
import Security

struct UpdateItem: Decodable { let version: String; let url: String; let sha256: String }

enum UpdateCheck {
    static let repo = "https://raw.githubusercontent.com/iqbalfaza8/poni/main/rilis"
    private static let key = "MIIBigKCAYEAyI831N5E73S8Iofhl9FNu3UYcJYEqVuS+KfaS8cR63G4mIUKF5RsehwfM3iB39TH1Gq88GZXGimKDl9KS4bTnNLuN2Nug129aTNX+2U8FtcJ+bHXfMnLOqK2bWznKYMFD4lTErmpEE3+idyoLMmB/yqM7z544g4uuYKW+LohpU0XxETOGdlb1/dEk1GAklXGlAG+LV18IGMJ5SRo4+NIYkZydQuiHIDasKecAGMpvj6IIUCKMmk+ZcrU2+VeNDSpo5sjsZoZ0qf5MRjbM7lh92pyjVKP5ClyhGxx/ME55ztIG8RhgV94TIhIXIVWlieCM1i0SdwDW8mZgnrxorVnkPLRvJ4D1btFh+jouM10XfBUcnxOUpIb17xsd7nyJbz2aAKOKKJ7RzrGLoWhBKAslFmEENJPdQwzv2O7AubNlGgeP9Wi/Lx6nALOTHgPYR3NZX/Zz0cDz9jDEgAuUQRdW4Pq/rE2Wnj3FgX0KUzSwZPswEAvEp8dvFJmTv6y3n9HAgMBAAE="

    static func signed(_ data: Data, _ signature: String) -> Bool {
        guard let raw = Data(base64Encoded: key), let sig = Data(base64Encoded: signature.trimmingCharacters(in: .whitespacesAndNewlines)) else { return false }
        let kind: [CFString: Any] = [kSecAttrKeyType: kSecAttrKeyTypeRSA, kSecAttrKeyClass: kSecAttrKeyClassPublic]
        guard let k = SecKeyCreateWithData(raw as CFData, kind as CFDictionary, nil) else { return false }
        return SecKeyVerifySignature(k, .rsaSignatureMessagePKCS1v15SHA256, data as CFData, sig as CFData, nil)
    }
    static func matches(_ data: Data, _ sha256: String) -> Bool { SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined() == sha256.lowercased() }
    static func newer(_ a: String, than b: String) -> Bool { a.compare(b, options: .numeric) == .orderedDescending }
    /// Bagian Mac dari daftar yang sah, atau nil bila tidak asli.
    /// Isi dan tanda tangannya satu berkas, supaya tidak pernah tertukar versi.
    static func item(_ box: Data) -> UpdateItem? {
        struct Box: Decodable { let isi: String; let tanda: String }
        struct List: Decodable { let mac: UpdateItem }
        guard let b = try? JSONDecoder().decode(Box.self, from: box), let list = Data(base64Encoded: b.isi), signed(list, b.tanda), let l = try? JSONDecoder().decode(List.self, from: list), l.mac.url.hasPrefix(repo + "/") else { return nil }
        return l.mac
    }
}
