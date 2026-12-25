// Yang hidup di notch saat diam: sepasang mata Poni dengan dua belas ekspresi.
import AppKit
import SwiftUI

struct Option: Identifiable, Equatable {
    let id: String
    let name: String
    init(_ id: String, _ name: String) { self.id = id; self.name = name }
}

enum Idle {
    static let rests = [Option("mata", "Mata"), Option("garis", "Garis tipis"), Option("tetap", "Tetap")]
}

enum EyeMood: Int, CaseIterable { case santai, senang, kaget, ngantuk, cinta, genit, curiga, ngambek, sedih, takjub, pusing, intip }

/// Semua angka yang bergerak halus. Sudut dalam radian, kelopak 0 sampai 1.
struct EyePose {
    var w = 11.0, h = 17.0, top = 0.0, bot = 0.0, ang = 0.0, y = 0.0
    var look = 0.0, down = 0.0, l = 1.0, r = 1.0, rot = 0.0, big = 1.0, pup = 1.0
    static let keys: [WritableKeyPath<EyePose, Double>] = [\.w, \.h, \.top, \.bot, \.ang, \.y, \.look, \.down, \.l, \.r, \.rot, \.big, \.pup]
}
struct EyeFrame {
    var pose = EyePose()
    var mood = EyeMood.santai
    var shape = 0          // 0 mata, 1 hati, 2 bintang, 3 pusaran
    var grow = 1.0
    var clock = 0.0
}

private func ease(_ v: Double) -> Double { let x = max(0, min(1, v)); return x * x * (3 - 2 * x) }

/// Memilih ekspresi dan menghitung posisi mata tiap bingkai.
final class EyeBrain {
    static let shared = EyeBrain()
    /// Jendela notch, untuk mengetahui letak mata di layar.
    weak var window: NSWindow?
    /// Mac ditinggal: matanya tertidur.
    var asleep = false
    private var slept = false
    private var pending: (mood: EyeMood, at: Date)?
    private var movedX = 0.0, turnAt = 0.0, turns = 0, way = 0.0
    /// Bereaksi pada kejadian di aplikasi. Bila matanya sedang tertutup panel, reaksinya menunggu sampai terlihat.
    func react(_ m: EyeMood) { pending = (m, Date()) }
    var waiting: Bool { pending.map { Date().timeIntervalSince($0.at) < 20 } ?? false }

    /// Digoyang cepat membuatnya pusing; dielus dari dekat membuatnya jatuh cinta.
    private func watch(_ now: Double, _ dx: Double, _ far: Double) {
        let m = dx - movedX
        movedX = dx
        if abs(m) > 8 {
            let s: Double = m > 0 ? 1 : -1
            if s != way { turns = now - turnAt < 0.4 ? turns + 1 : 1; turnAt = now; way = s }
        }
        if turns >= 6 { turns = 0; f.mood = far < 126 ? .cinta : .pusing; began = now }
    }

    private static let length: [EyeMood: Double] = [.senang: 2.6, .kaget: 1.8, .ngantuk: 6, .cinta: 3.2, .genit: 2.2, .curiga: 3.6, .ngambek: 2.6, .sedih: 3.6, .takjub: 2.6, .pusing: 2.8, .intip: 3.6]
    private var f = EyeFrame()
    private var bag: [EyeMood] = []
    private var began = 0.0, last = 0.0, next = 0.0, blinkAt = 0.0

    private func pick() -> EyeMood {
        // Larut malam lebih sering mengantuk.
        let h = Calendar.current.component(.hour, from: Date())
        if (h >= 22 || h < 5) && Double.random(in: 0...1) < 0.45 { return .ngantuk }
        if bag.isEmpty { bag = EyeMood.allCases.filter { $0 != .santai }.shuffled() }
        return bag.removeLast()
    }
    /// Sasaran tiap ekspresi, t detik sejak dimulai.
    private static func aim(_ m: EyeMood, _ t: Double, _ gx: Double, _ gy: Double) -> (EyePose, Int) {
        var g = EyePose()
        var shape = 0
        switch m {
        case .santai: g.look = gx; g.down = gy
        case .senang: g.bot = 0.62; g.h = 15; g.y = -abs(sn(t * 6)) * 3
        case .kaget: g.w = 14; g.h = 21; g.pup = 0.62; g.y = -1.5 + sn(t * 34) * 0.35 * exp(-t * 2)
        case .ngantuk:
            let k = t.truncatingRemainder(dividingBy: 3), wake = k > 2.2 ? ease((k - 2.2) / 0.15) : 0
            g.top = 0.42 + 0.32 * ease(k / 1.9) - 0.24 * wake
            g.y = 1 + 2.5 * ease(k / 1.9) - 2 * wake
        case .cinta: shape = 1; g.big = 1 + 0.14 * max(0, sn(t * 7))
        case .genit:
            g.look = 0.25
            if t > 0.6 && t < 1.4 { g.bot = 0.28; g.rot = 0.09 }
            if t > 0.7 && t < 1.25 { g.r = 0.08 }
        case .curiga: g.top = 0.42; g.bot = 0.2; g.h = 15; g.look = sn(t * 1.9) * 1.1
        case .ngambek: g.top = 0.3; g.ang = 0.42; g.h = 15; g.y = 1; g.look = sn(t * 22) * 0.05
        case .sedih: g.top = 0.2; g.ang = -0.4; g.h = 16; g.y = 2; g.down = 0.6; g.pup = 1.12
        case .takjub: shape = 2; g.big = 1 + 0.1 * sn(t * 5); g.rot = sn(t * 2.5) * 0.12
        case .pusing: shape = 3; g.rot = sn(t * 3) * 0.1; g.y = sn(t * 2) * 1.2
        case .intip:
            let up: Double = ease((t - 0.45) / 0.5) - ease((t - 2.5) / 0.3) + ease((t - 3.1) / 0.4)
            g.y = 32 * (1 - up)
            g.look = t > 1.1 && t < 1.7 ? -0.9 : (t >= 1.7 && t < 2.4 ? 0.9 : 0)
        }
        return (g, shape)
    }
    /// dx, dy: jarak mouse dari mata dalam titik layar.
    func step(_ now: Double, dx: Double, dy: Double) -> EyeFrame {
        let dt = last == 0 ? 0 : min(0.2, max(0, now - last))
        last = now
        if next == 0 { next = now + 2.5; blinkAt = now + 1.2 }
        if let p = pending {
            if waiting { f.mood = p.mood; began = now }
            pending = nil
        }
        if asleep != slept { slept = asleep; f.mood = asleep ? .ngantuk : .kaget; began = now }      // kembali: terbangun
        let far = (dx * dx + dy * dy).squareRoot(), near = max(0, 1 - far / 210)
        watch(now, dx, far)
        if f.mood == .santai && now >= next { f.mood = pick(); began = now }
        else if f.mood != .santai && !slept && now - began > (EyeBrain.length[f.mood] ?? 3) {
            f.mood = .santai
            next = now + 3 + Double.random(in: 0...5)
            blinkAt = now + 0.8
        }
        f.clock = now - began
        var (g, want) = EyeBrain.aim(f.mood, f.clock, max(-1, min(1, dx / 420)), max(-0.7, min(1, dy / 420)))
        if f.mood == .santai { g.pup = 1 + 0.14 * near; g.w = 11 + near; g.h = 17 + 1.8 * near }
        if now >= blinkAt && g.bot == 0 && want == 0 && f.mood != .ngantuk {
            if now < blinkAt + 0.13 { g.l = 0.08; g.r = 0.08 }
            else { blinkAt = now + (Double.random(in: 0...1) < 0.2 ? 0.16 : Double.random(in: 1.8...5)) }
        }
        let slow = 1 - exp(-dt * 13), quick = 1 - exp(-dt * 30)
        for k in EyePose.keys { f.pose[keyPath: k] += (g[keyPath: k] - f.pose[keyPath: k]) * (k == \.l || k == \.r ? quick : slow) }
        // Bentuk lama mengecil dulu, baru bentuk baru membesar.
        if want != f.shape {
            f.grow -= dt * 9
            if f.grow <= 0 { f.grow = 0; f.shape = want }
        } else { f.grow = min(1, f.grow + dt * 6) }
        return f
    }
}

// MARK: - Gambar

private func ellipse(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double) -> Path { Path(ellipseIn: CGRect(x: x - rx, y: y - ry, width: rx * 2, height: ry * 2)) }
private func heart(_ s: Double) -> Path {
    var p = Path()
    p.move(to: CGPoint(x: 0, y: s))
    p.addCurve(to: CGPoint(x: 0, y: -s * 0.45), control1: CGPoint(x: -s * 1.9, y: -s * 0.25), control2: CGPoint(x: -s * 0.75, y: -s * 1.5))
    p.addCurve(to: CGPoint(x: 0, y: s), control1: CGPoint(x: s * 0.75, y: -s * 1.5), control2: CGPoint(x: s * 1.9, y: -s * 0.25))
    return p
}
private func star() -> Path {
    var p = Path()
    p.move(to: CGPoint(x: 0, y: -11))
    p.addQuadCurve(to: CGPoint(x: 11, y: 0), control: CGPoint(x: 2, y: -2))
    p.addQuadCurve(to: CGPoint(x: 0, y: 11), control: CGPoint(x: 2, y: 2))
    p.addQuadCurve(to: CGPoint(x: -11, y: 0), control: CGPoint(x: -2, y: 2))
    p.addQuadCurve(to: CGPoint(x: 0, y: -11), control: CGPoint(x: -2, y: -2))
    return p
}

/// Digambar dalam satuan sendiri, lalu dikecilkan supaya pas di tinggi 24.
func drawEyes(_ base: GraphicsContext, _ center: CGPoint, _ f: EyeFrame, _ zoom: Double) {
    var g = base
    g.translateBy(x: center.x, y: center.y)
    g.scaleBy(x: 0.72 * zoom, y: 0.72 * zoom)
    var pair = g
    pair.rotate(by: .radians(f.pose.rot))
    drawEye(pair, -1, f)
    drawEye(pair, 1, f)
    let t = f.clock
    if f.mood == .ngantuk {
        for i in 0..<3 {
            let q = (t * 0.4 + Double(i) / 3).truncatingRemainder(dividingBy: 1)
            let z = Text("z").font(Fonts.font(CGFloat(7 + q * 5), 600)).foregroundColor(Color.white.opacity(0.8 * sn(q * .pi)))
            g.draw(z, at: CGPoint(x: 25 + q * 9, y: -3 - q * 13))
        }
    }
    if f.mood == .cinta {
        for i in 0..<3 {
            let q = (t * 0.5 + Double(i) / 3).truncatingRemainder(dividingBy: 1)
            var c = g
            c.translateBy(x: (i % 2 == 0 ? -1 : 1) * (27 + q * 4), y: 8 - q * 20)
            c.fill(heart(2.4), with: .color(Color(hex: "FF8FA6").opacity(sn(q * .pi))))
        }
    }
    if f.mood == .sedih {
        let q = (t * 0.55).truncatingRemainder(dividingBy: 1), d = q * 13
        var p = Path()
        p.move(to: CGPoint(x: 17, y: 3 + d))
        p.addQuadCurve(to: CGPoint(x: 17, y: 8.8 + d), control: CGPoint(x: 20.4, y: 8.4 + d))
        p.addQuadCurve(to: CGPoint(x: 17, y: 3 + d), control: CGPoint(x: 13.6, y: 8.4 + d))
        g.fill(p, with: .color(Color(hex: "8FC7FF").opacity(1 - q * q)))
    }
}
private func drawEye(_ base: GraphicsContext, _ s: Double, _ f: EyeFrame) {
    if f.grow < 0.02 { return }
    let p = f.pose
    var g = base
    g.translateBy(x: s * 11.5 + p.look * 2.4, y: p.y)
    let zoom = f.grow * (f.shape > 0 ? p.big : 1)
    g.scaleBy(x: zoom, y: zoom)
    switch f.shape {
    case 1:
        g.fill(heart(8.3), with: .color(Color(hex: "FF8FA6")))
        g.translateBy(x: -3.5, y: -3.9)
        g.rotate(by: .radians(-0.5))
        g.fill(ellipse(0, 0, 1.7, 1.25), with: .color(Color.white.opacity(0.75)))
    case 2: g.fill(star(), with: .color(Color(hex: "FFE19A")))
    case 3:
        var c = Path()
        c.move(to: .zero)
        for i in 1...46 {
            let a = Double(i) * 0.29 + f.clock * 6 * s, r = Double(i) * 0.2
            c.addLine(to: CGPoint(x: cs(a) * r, y: sn(a) * r))
        }
        g.stroke(c, with: .color(.white), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
    default: drawBall(g, s, p, flat: f.mood == .curiga)
    }
}
private func drawBall(_ g: GraphicsContext, _ s: Double, _ p: EyePose, flat: Bool) {
    let open = s < 0 ? p.l : p.r
    let w: Double = p.w * 1.42 * (open < 0.5 ? 1.12 : 1), h: Double = max(2.2, p.h * 1.1 * open)
    let rect = CGRect(x: -w / 2, y: -h / 2, width: w, height: h)
    let ball = Path(roundedRect: rect, cornerRadius: min(w, h) / 2)
    g.fill(ball, with: .linearGradient(Gradient(colors: [.white, Color(hex: "E9ECF7")]), startPoint: CGPoint(x: 0, y: -h / 2), endPoint: CGPoint(x: 0, y: h / 2)))
    if open > 0.3 {
        var i = g
        i.clip(to: ball)
        i.translateBy(x: p.look * 3.3, y: p.down * 2.6)
        i.fill(ellipse(0, 0, 5.7 * p.pup, 6.9 * p.pup), with: .radialGradient(Gradient(colors: [Color(hex: "5A6FB8"), Color(hex: "141726")]), center: CGPoint(x: 0, y: 3), startRadius: 1, endRadius: 6.8))
        i.fill(ellipse(1.9, -2.9, 2.1, 2.3), with: .color(.white))
        i.fill(ellipse(-2.2, 2.7, 1.05, 1.05), with: .color(.white))
    }
    // Kelopak: hitam yang sama dengan notch, sedikit lebih lebar dari matanya supaya tidak menyisakan garis tepi.
    var lid = g
    lid.clip(to: Path(rect.insetBy(dx: -1.6, dy: -1.6)))
    if p.top > 0.01 {
        var t = lid
        t.translateBy(x: 0, y: -h / 2 + h * p.top)
        t.rotate(by: .radians(-p.ang * s))
        t.fill(Path(CGRect(x: -24, y: -34, width: 48, height: 34)), with: .color(.black))
    }
    if p.bot > 0.01 {
        let y: Double = h / 2 - h * p.bot
        lid.fill(flat ? Path(CGRect(x: -24, y: y, width: 48, height: 30)) : ellipse(0, y + w * 0.86, w * 0.8, w * 0.86), with: .color(.black))
    }
}

@MainActor
struct EyesView: View {
    let paused: Bool
    var zoom = 1.0
    var body: some View {
        GeometryReader { box in
            TimelineView(.animation(minimumInterval: 1.0 / 30, paused: paused)) { tl in
                let frame = compute(tl.date, box.frame(in: .global))
                Canvas { g, size in drawEyes(g, CGPoint(x: size.width / 2, y: size.height / 2), frame, zoom) }
            }
        }
        .frame(width: 74 * zoom, height: 26 * zoom)
        .accessibilityHidden(true)
    }
    private func compute(_ date: Date, _ box: CGRect) -> EyeFrame {
        let brain = EyeBrain.shared, m = NSEvent.mouseLocation, w = brain.window?.frame ?? .zero
        return brain.step(date.timeIntervalSinceReferenceDate, dx: Double(m.x - w.minX - box.midX), dy: Double(w.maxY - box.midY - m.y))
    }
}
