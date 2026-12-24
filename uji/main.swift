import Foundation
let a = CommandLine.arguments
let list = try Data(contentsOf: URL(fileURLWithPath: a[1])), sig = try String(contentsOfFile: a[2], encoding: .utf8)
func cek(_ s: String, _ ok: Bool) { print(ok ? "ok" : "GAGAL", s); if !ok { exit(1) } }
var rusak = list
rusak[20] ^= 1
cek("tanda tangan asli diterima", UpdateCheck.signed(list, sig))
cek("daftar yang diubah ditolak", !UpdateCheck.signed(rusak, sig))
cek("tanda tangan rusak ditolak", !UpdateCheck.signed(list, "abc"))
cek("bagian Mac terbaca", UpdateCheck.item(list, sig) != nil)
cek("sidik jari cocok", UpdateCheck.matches(Data("contoh mac".utf8), UpdateCheck.item(list, sig)!.sha256))
cek("sidik jari lain ditolak", !UpdateCheck.matches(Data("lain".utf8), UpdateCheck.item(list, sig)!.sha256))
cek("urutan versi", UpdateCheck.newer("1.10", than: "1.9") && !UpdateCheck.newer("1.4", than: "1.4") && !UpdateCheck.newer("1.3", than: "1.4"))
