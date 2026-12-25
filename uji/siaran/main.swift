// Uji sambungan langsung Mac ke Supabase sungguhan: dua klien di topik acak yang sama, tanpa akun dan tanpa data.
import Foundation

MainActor.assumeIsolated {
    var kabarA = 0, kabarB = 0
    let a = Live { kabarA += 1 }, b = Live { kabarB += 1 }
    let topik = "poni-uji-" + UUID().uuidString
    @MainActor func tunggu(_ detik: Double, _ beres: @MainActor () -> Bool) -> Bool {
        let batas = Date().addingTimeInterval(detik)
        while !beres() && Date() < batas { a.tick(topik); b.tick(topik); RunLoop.main.run(until: Date().addingTimeInterval(0.005)) }
        return beres()
    }
    guard tunggu(20, { a.on && b.on }) else { print("GAGAL tidak bisa bergabung", a.on, b.on); exit(1) }
    print("ok bergabung")
    for i in 1...5 {
        let sebelum = kabarB, mulai = Date()
        a.tell()
        guard tunggu(5, { kabarB > sebelum }) else { print("GAGAL kabar tidak sampai"); exit(1) }
        print("ok kabar \(i) sampai dalam \(Int(Date().timeIntervalSince(mulai) * 1000)) ms")
    }
    if kabarA != 1 { print("GAGAL pengirim menerima kabarnya sendiri"); exit(1) }
    let detak = tunggu(32) { false }
    guard !detak && a.on && b.on else { print("GAGAL putus setelah detak"); exit(1) }
    print("ok tetap tersambung setelah detak")
    exit(0)
}
