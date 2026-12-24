import Foundation
let a = CommandLine.arguments
let box = try Data(contentsOf: URL(fileURLWithPath: a[1]))
struct Box: Decodable { let isi: String; let tanda: String }
let b = try JSONDecoder().decode(Box.self, from: box), list = Data(base64Encoded: b.isi)!, sig = b.tanda
func cek(_ s: String, _ ok: Bool) { print(ok ? "ok" : "GAGAL", s); if !ok { exit(1) } }
var rusak = list
rusak[20] ^= 1
cek("tanda tangan asli diterima", UpdateCheck.signed(list, sig))
cek("daftar yang diubah ditolak", !UpdateCheck.signed(rusak, sig))
cek("tanda tangan rusak ditolak", !UpdateCheck.signed(list, "abc"))
cek("bagian Mac terbaca", UpdateCheck.item(box) != nil)
cek("sidik jari cocok", UpdateCheck.matches(Data("contoh mac".utf8), UpdateCheck.item(box)!.sha256))
cek("sidik jari lain ditolak", !UpdateCheck.matches(Data("lain".utf8), UpdateCheck.item(box)!.sha256))
cek("urutan versi", UpdateCheck.newer("1.10", than: "1.9") && !UpdateCheck.newer("1.4", than: "1.4") && !UpdateCheck.newer("1.3", than: "1.4"))
