// Yang hidup di notch saat diam: mata dengan tingkah acak, dan animasi kecil lainnya.
import AppKit
import SwiftUI

struct Option: Identifiable, Equatable {
    let id: String
    let name: String
    init(_ id: String, _ name: String) { self.id = id; self.name = name }
}

enum Idle {
    static let eyes = [Option("kapsul", "Kapsul"), Option("bulat", "Bulat"), Option("melotot", "Melotot"), Option("senang", "Senang"), Option("ngantuk", "Mengantuk"), Option("kotak", "Piksel")]
    static let anims = [Option("acak", "Acak"), Option("kucing", "Kucing"), Option("ikan", "Ikan"), Option("pong", "Pong"), Option("ombak", "Ombak"),
                        Option("meteor", "Meteor"), Option("orbit", "Orbit"), Option("kunang", "Kunang"), Option("detak", "Detak")]
    static let rests = [Option("animasi", "Animasi"), Option("mata", "Mata"), Option("garis", "Garis tipis"), Option("tetap", "Tetap")]
}

private func oval(_ g: GraphicsContext, _ x: Double, _ y: Double, _ rx: Double, _ ry: Double, _ c: Color) {
    g.fill(Path(ellipseIn: CGRect(x: x - rx, y: y - ry, width: rx * 2, height: ry * 2)), with: .color(c))
}
private func stroke(_ g: GraphicsContext, _ p: Path, _ c: Color, _ w: Double) {
    g.stroke(p, with: .color(c), style: StrokeStyle(lineWidth: w, lineCap: .round, lineJoin: .round))
}
private func poly(_ pts: [Double]) -> Path {
    var p = Path()
    p.move(to: CGPoint(x: pts[0], y: pts[1]))
    var i = 2
    while i + 1 < pts.count { p.addLine(to: CGPoint(x: pts[i], y: pts[i + 1])); i += 2 }
    p.closeSubpath()
    return p
}
private func segment(_ a: CGPoint, _ b: CGPoint) -> Path {
    var p = Path()
    p.move(to: a)
    p.addLine(to: b)
    return p
}
/// Naik turun 0..1..0 terus-menerus.
private func saw(_ v: Double) -> Double {
    let x = v.truncatingRemainder(dividingBy: 2)
    return x < 1 ? x : 2 - x
}

// MARK: - Mata

struct EyePose {
    var look = 0.0, down = 0.0
    var l = 1.0, r = 1.0
    var size = 1.0, lift = 0.0
    var mood: String? = nil
    var sleep = 0.0
}

func drawEyes(_ g: GraphicsContext, _ center: CGPoint, _ style: String, _ color: Color, _ p: EyePose) {
    let kind = p.mood ?? style
    let midX = Double(center.x), midY = Double(center.y)
    for k in [-1.0, 1.0] {
        let blink = k < 0 ? p.l : p.r
        let gap: Double = p.size > 1 ? 10.8 : 10
        let x = midX + k * gap + p.look * 8
        let y = midY + p.down * 2.5 + p.lift
        var e = g
        e.translateBy(x: x, y: y)
        e.scaleBy(x: p.size, y: p.size)
        switch kind {
        case "bulat":
            oval(e, 0, 0, 5, max(0.8, 5 * blink), color)
        case "melotot":
            let ox = -k + p.look * -4
            oval(e, ox, 0, 7.5, max(0.8, 7.5 * blink), color)
            if blink > 0.55 { oval(e, ox + p.look * 3.5, 1 + p.down * 2.5, 3.2, 3.2, .black) }
        case "senang", "tidur":
            let up = kind == "senang" ? -1.0 : 1.0
            let h = kind == "senang" ? 6 * blink : 4
            var a = Path()
            a.move(to: CGPoint(x: -5, y: -up * h / 2))
            a.addQuadCurve(to: CGPoint(x: 5, y: -up * h / 2), control: CGPoint(x: 0, y: up * h * 1.5))
            stroke(e, a, color, 3)
        case "hati":
            var a = Path()
            a.move(to: CGPoint(x: 0, y: 4.8))
            a.addCurve(to: CGPoint(x: -2.7, y: -4.6), control1: CGPoint(x: -6.4, y: 0.4), control2: CGPoint(x: -5.6, y: -4.6))
            a.addCurve(to: CGPoint(x: 0, y: -2.8), control1: CGPoint(x: -1.2, y: -4.6), control2: CGPoint(x: -0.3, y: -3.6))
            a.addCurve(to: CGPoint(x: 2.7, y: -4.6), control1: CGPoint(x: 0.3, y: -3.6), control2: CGPoint(x: 1.2, y: -4.6))
            a.addCurve(to: CGPoint(x: 0, y: 4.8), control1: CGPoint(x: 5.6, y: -4.6), control2: CGPoint(x: 6.4, y: 0.4))
            e.fill(a, with: .color(Color(hex: "FF8296")))
        case "ngantuk":
            var c = e
            c.clip(to: Path(CGRect(x: -7, y: -0.5, width: 14, height: 9)))
            oval(c, 0, -0.5, 5.5, max(1.5, 6 * blink), color)
            e.fill(Path(roundedRect: CGRect(x: -7, y: -2, width: 14, height: 2.2), cornerRadius: 1.1), with: .color(color))
        case "kotak":
            let s = max(2, 9 * blink)
            e.fill(Path(CGRect(x: -4.5, y: -s / 2, width: 9, height: s)), with: .color(color))
        default:
            let v = max(1.6, 13 * blink)
            e.fill(Path(roundedRect: CGRect(x: -3.5, y: -v / 2, width: 7, height: v), cornerRadius: min(3.5, v / 2)), with: .color(color))
        }
    }
    if p.sleep > 0 {
        for i in 0..<2 {
            let q = (p.sleep * 3 + Double(i) * 0.5).truncatingRemainder(dividingBy: 1)
            let z = Text("z").font(Fonts.font(CGFloat(7 + q * 4), 600)).foregroundColor(Color.white.opacity(0.7 * sn(q * .pi)))
            g.draw(z, at: CGPoint(x: midX + 20 + q * 10, y: midY + 2 - q * 10))
        }
    }
}

/// Memilih tingkah dan menghitung posisi mata tiap bingkai.
final class EyeBrain {
    private static let acts = ["kedip", "kedip", "kedip2", "sebelah", "sebelah", "lirik", "lirik", "kaget", "senang", "senang", "hati", "curiga", "putar", "geleng", "angguk", "loncat", "menguap"]
    private static let lengths: [String: Double] = ["kedip": 0.2, "kedip2": 0.46, "sebelah": 0.55, "lirik": 2.2, "kaget": 1, "senang": 2, "hati": 2, "curiga": 2.1,
                                                    "putar": 1.5, "geleng": 1.1, "angguk": 1.1, "loncat": 0.9, "menguap": 2.8, "tidur": 6]
    private var pose = EyePose()
    private var act = "", before = ""
    private var began = 0.0, last = 0.0, next = 0.0

    private func hold(_ p: Double, _ edge: Double) -> Double { min(1, min(p, 1 - p) / edge) }
    private func shut(_ p: Double) -> Double { abs(p * 2 - 1) }

    private func pick(_ now: Double) {
        // Lewat pukul 22 lebih sering mengantuk.
        let h = Calendar.current.component(.hour, from: Date())
        let late = h >= 22 || h < 5
        var a = EyeBrain.acts.randomElement() ?? "kedip"
        if a == before { a = EyeBrain.acts.randomElement() ?? "kedip" }
        if late && Double.random(in: 0...1) < 0.45 { a = Bool.random() ? "menguap" : "tidur" }
        act = a
        before = a
        began = now
    }

    func step(_ now: Double, gazeX: Double, gazeY: Double) -> EyePose {
        let dt = last == 0 ? 0 : min(0.2, max(0, now - last))
        last = now
        if next == 0 { next = now + 1.5 }
        if act.isEmpty && now > next { pick(now) }
        var t = EyePose()
        t.look = gazeX
        t.down = gazeY
        var quick = 10.0
        if !act.isEmpty {
            let p = min(1, (now - began) / (EyeBrain.lengths[act] ?? 1))
            let tau = Double.pi
            switch act {
            case "kedip": t.l = shut(p); t.r = t.l
            case "kedip2": t.l = shut((p * 2).truncatingRemainder(dividingBy: 1)); t.r = t.l
            case "sebelah": t.r = 1 - hold(p, 0.25)
            case "lirik": t.look = p < 0.4 ? -1 : (p < 0.8 ? 1 : 0); t.down = 0; if p > 0.38 && p < 0.44 { t.l = 0.2; t.r = 0.2 }
            case "kaget": t.size = 1 + 0.32 * hold(p, 0.12); t.lift = -2.5 * max(0, sn(min(1, p * 2) * tau))
            case "senang": t.mood = "senang"; t.lift = -2 * abs(sn(p * tau * 4))
            case "hati": t.mood = "hati"; t.size = 1 + 0.16 * abs(sn(p * tau * 4))
            case "curiga": t.l = 1 - 0.62 * hold(p, 0.15); t.r = 1 - 0.4 * hold(p, 0.15); t.look = sn(p * tau * 2) * 0.7
            case "putar": t.look = sn(p * tau * 4) * 0.9; t.down = -cs(p * tau * 4); quick = 26
            case "geleng": t.look = sn(p * tau * 6) * 0.6; quick = 26
            case "angguk": t.down = sn(p * tau * 4); quick = 26
            case "loncat": t.lift = -5 * abs(sn(p * tau * 2))
            case "menguap": t.l = 1 - 0.85 * hold(p, 0.35); t.r = t.l; t.lift = 1.2 * hold(p, 0.3)
            default: t.mood = "tidur"; t.lift = sn(p * tau * 6) * 0.8; t.sleep = max(0.01, p); t.look = 0; t.down = 0
            }
            if p >= 1 { act = ""; next = now + 0.8 + Double.random(in: 0...3.6) }
        }
        // Lirikan mengejar tujuannya dengan halus, sisanya langsung.
        let k = 1 - exp(-dt * quick)
        let look = pose.look + (t.look - pose.look) * k, down = pose.down + (t.down - pose.down) * k
        pose = t
        pose.look = look
        pose.down = down
        return pose
    }
}

@MainActor
struct EyesView: View {
    let style: String
    let color: Color
    let paused: Bool
    @State private var brain = EyeBrain()
    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 24, paused: paused)) { tl in
            let pose = compute(tl.date)
            let s = style, c = color
            Canvas { g, size in drawEyes(g, CGPoint(x: size.width / 2, y: size.height / 2), s, c, pose) }
        }
        .frame(width: 70, height: 24)
        .accessibilityHidden(true)
    }
    private func compute(_ date: Date) -> EyePose {
        let m = NSEvent.mouseLocation
        let f = NSScreen.main?.frame ?? CGRect(x: 0, y: 0, width: 1440, height: 900)
        let x = max(-1, min(1, Double((m.x - f.midX) / (f.width / 2))))
        let y = max(0, min(1, Double((f.maxY - m.y) / f.height) * 1.4))
        return brain.step(date.timeIntervalSinceReferenceDate, gazeX: x, gazeY: y)
    }
}

// MARK: - Animasi lain. w = lebar yang tersedia, tinggi selalu 24.

func drawAnim(_ g: GraphicsContext, _ kind: String, _ w: Double, _ t: Double, _ ac: Color) {
    switch kind {
    case "ikan": fish(g, w, t, ac)
    case "pong": pong(g, w, t, ac)
    case "ombak": waves(g, w, t, ac)
    case "meteor": meteor(g, w, t, ac)
    case "orbit": orbit(g, w, t, ac)
    case "kunang": fireflies(g, w, t, ac)
    case "detak": beat(g, w, t, ac)
    default: cat(g, w, t)
    }
}

private func cat(_ base: GraphicsContext, _ w: Double, _ t: Double) {
    // Masuk, duduk sebentar sambil mengibaskan ekor, lalu pergi. Putaran berikutnya dari arah lain.
    let c = t.truncatingRemainder(dividingBy: 14), mid = w / 2
    let back = Int(t / 14) % 2 == 1, sit = c > 4.6 && c < 9.2
    var x = mid
    if c < 4.6 { x = -14 + c / 4.6 * (mid + 14) } else if !sit { x = mid + (c - 9.2) / 4.8 * (mid + 16) }
    var g = base
    if back { g.translateBy(x: w, y: 0); g.scaleBy(x: -1, y: 1) }
    let b = Color.ink, y = 20.5
    stroke(g, segment(CGPoint(x: 0, y: 21.5), CGPoint(x: w, y: 21.5)), .white.opacity(0.16), 1)
    if sit {
        oval(g, x - 1, y - 4.5, 5, 5.4, b)
        let s = sn(t * 3) * 3
        var tail = Path()
        tail.move(to: CGPoint(x: x - 5, y: y - 0.5))
        tail.addCurve(to: CGPoint(x: x - 9 + s, y: y - 8.5), control1: CGPoint(x: x - 11, y: y), control2: CGPoint(x: x - 11 + s * 0.4, y: y - 5))
        stroke(g, tail, b, 1.8)
        head(g, x + 1.5, y - 12, c.truncatingRemainder(dividingBy: 2.3) < 0.18)
    } else {
        let gait = t * 11, bob = abs(sn(gait)) * 0.7
        g.fill(Path(roundedRect: CGRect(x: x - 8, y: y - 10 - bob, width: 14, height: 6), cornerRadius: 3), with: .color(b))
        for i in 0..<4 {
            let lx = x - 6 + Double(i) * 3.4
            let turn = (i % 2 == 0 ? 0 : Double.pi) + Double(i) * 0.4
            stroke(g, segment(CGPoint(x: lx, y: y - 5.5 - bob), CGPoint(x: lx + sn(gait + turn) * 2, y: y)), b, 1.7)
        }
        let s = sn(t * 5) * 1.6
        var tail = Path()
        tail.move(to: CGPoint(x: x - 7, y: y - 8 - bob))
        tail.addCurve(to: CGPoint(x: x - 13 + s, y: y - 15), control1: CGPoint(x: x - 11, y: y - 8), control2: CGPoint(x: x - 11, y: y - 13))
        stroke(g, tail, b, 1.8)
        head(g, x + 7.5, y - 11.5 - bob, c.truncatingRemainder(dividingBy: 2.1) < 0.15)
    }
}
private func head(_ g: GraphicsContext, _ x: Double, _ y: Double, _ shut: Bool) {
    oval(g, x, y, 4.4, 3.9, .ink)
    g.fill(poly([x - 4.1, y - 1, x - 3.7, y - 6, x - 0.4, y - 3.3]), with: .color(.ink))
    g.fill(poly([x + 4.1, y - 1, x + 3.7, y - 6, x + 0.4, y - 3.3]), with: .color(.ink))
    for e in [-0.9, 2.1] { oval(g, x + e, y - 0.2, 0.75, shut ? 0.2 : 0.95, .black) }
}

private func fish(_ base: GraphicsContext, _ w: Double, _ t: Double, _ ac: Color) {
    let x = 14 + saw(t / 7) * (w - 28), y = 12 + sn(t * 1.7) * 3.6
    let left = (t / 7).truncatingRemainder(dividingBy: 2) >= 1
    for i in 0..<5 {
        let q = (t * 0.32 + Double(i) * 0.2).truncatingRemainder(dividingBy: 1), r = 1 + Double(i % 3) * 0.5
        let bx: Double = w * (0.13 + Double(i) * 0.19) + sn(t + Double(i) * 2) * 2
        let by: Double = 25 - q * 26
        bubble(base, bx, by, r, 0.45 * (1 - q))
    }
    var f = base
    f.translateBy(x: x, y: y)
    if left { f.scaleBy(x: -1, y: 1) }
    let s = sn(t * 9) * 2.4
    f.fill(poly([-6, 0, -12, -4.4 + s, -10.2, s * 0.5, -12, 4.4 + s]), with: .color(ac.opacity(0.75)))
    oval(f, 0, 0, 7.6, 4.5, ac)
    f.fill(poly([-2, -4, 1.5, -7.2, 3, -3.6]), with: .color(ac.opacity(0.75)))
    oval(f, 4.2, -0.8, 1, 1, .black)
}
private func bubble(_ c: GraphicsContext, _ x: Double, _ y: Double, _ r: Double, _ a: Double) {
    c.stroke(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)), with: .color(.white.opacity(a)), lineWidth: 1)
}

private func pong(_ g: GraphicsContext, _ w: Double, _ t: Double, _ ac: Color) {
    func ball(_ q: Double) -> CGPoint { CGPoint(x: 10 + saw(q * 0.62) * (w - 20), y: 4 + saw(q * 0.87 + 0.3) * 16) }
    let b = ball(t), right = (t * 0.62).truncatingRemainder(dividingBy: 2) < 1
    for i in 0..<4 { g.fill(Path(CGRect(x: w / 2 - 0.5, y: 2 + Double(i) * 6, width: 1, height: 3)), with: .color(.white.opacity(0.2))) }
    for r in [false, true] {
        let across = (Double(b.x) - 10) / (w - 20)
        let near = r == right ? (r ? across : 1 - across) : 0
        let idle = 12 + sn(t * 0.9 + (r ? 0 : 2)) * 3
        let y = max(6, min(18, idle + (Double(b.y) - idle) * min(1, near * 1.6)))
        g.fill(Path(roundedRect: CGRect(x: r ? w - 7 : 4.5, y: y - 4.5, width: 2.5, height: 9), cornerRadius: 1.2), with: .color(.ink))
    }
    for i in [3, 2, 1] { let q = ball(t - Double(i) * 0.035); oval(g, Double(q.x), Double(q.y), 1.9, 1.9, ac.opacity(0.12 * Double(4 - i))) }
    oval(g, Double(b.x), Double(b.y), 2.2, 2.2, ac)
}

private func waves(_ g: GraphicsContext, _ w: Double, _ t: Double, _ ac: Color) {
    for k in [2.0, 1.0, 0.0] {
        var p = Path()
        let swell = 0.65 + 0.35 * sn(t * 0.8 + k)
        for i in 0...40 {
            let u = Double(i) / 40
            let tall: Double = sn(u * Double.pi) * (6.5 - k * 1.2) * swell
            let turn: Double = u * (7 + k * 2) - t * (2.6 - k * 0.5) + k
            let y: Double = 12 + tall * sn(turn)
            let pt = CGPoint(x: 6 + u * (w - 12), y: y)
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        stroke(g, p, k == 0 ? .ink : ac.opacity(0.55 - k * 0.16), k == 0 ? 1.8 : 1.4)
    }
}

private func meteor(_ g: GraphicsContext, _ w: Double, _ t: Double, _ ac: Color) {
    for i in 0..<16 {
        let rate: Double = 0.6 + Double(i % 5) * 0.22
        let a: Double = 0.2 + 0.6 * abs(sn(t * rate + Double(i)))
        let s: Double = 0.6 + Double(i % 3) * 0.3
        oval(g, 2 + seeded(i) * (w - 4), 2 + seeded(i + 40) * 20, s, s, .white.opacity(a))
    }
    let c = t.truncatingRemainder(dividingBy: 3.4)
    if c < 0.9 {
        let p = c / 0.9, a = sn(p * .pi), from = seeded(Int(t / 3.4)) * w * 0.4
        let tip = CGPoint(x: from + p * w * 0.62, y: 1 + p * 20), tail = CGPoint(x: tip.x - 24, y: tip.y - 6.5)
        g.stroke(segment(tail, tip), with: .linearGradient(Gradient(colors: [.white.opacity(0), .white.opacity(a)]), startPoint: tail, endPoint: tip), lineWidth: 1.6)
        oval(g, Double(tip.x), Double(tip.y), 1.8, 1.8, ac.opacity(a))
    }
}

private func orbit(_ g: GraphicsContext, _ w: Double, _ t: Double, _ ac: Color) {
    let cx = w / 2, fit = min(1, w / 90)
    let rx = [20 * fit, 38 * fit], ry = [5.5, 8.5], v = [1.9, 1.05]
    for k in 0..<2 { g.stroke(Path(ellipseIn: CGRect(x: cx - rx[k], y: 12 - ry[k], width: rx[k] * 2, height: ry[k] * 2)), with: .color(.white.opacity(0.16)), lineWidth: 1) }
    for front in [false, true] {
        if front { let r = 5 + 0.4 * sn(t * 2); oval(g, cx, 12, r, r, ac) }
        for k in 0..<2 {
            for i in stride(from: 6, through: 0, by: -1) {
                let a: Double = t * v[k] + Double(k) * 2 - Double(i) * 0.07
                let z: Double = sn(a)
                if (z >= 0) != front { continue }
                let near: Double = 1.7 + 0.7 * z + Double(k) * 0.3
                let s: Double = near * (1 - Double(i) * 0.1)
                let alpha: Double = i == 0 ? 0.75 + 0.25 * z : 0.24 - Double(i) * 0.03
                oval(g, cx + cs(a) * rx[k], 12 + z * ry[k], s, s, .white.opacity(max(0, alpha)))
            }
        }
    }
}

private func fireflies(_ g: GraphicsContext, _ w: Double, _ t: Double, _ ac: Color) {
    for n in 0..<8 {
        let i = Double(n)
        let ax: Double = t * (0.27 + i * 0.031) + i * 1.9
        let ay: Double = t * (0.5 + i * 0.06) + i * 2.6
        let x: Double = w / 2 + sn(ax) * (w / 2 - 8)
        let y: Double = 12 + sn(ay) * 7.5
        let flash: Double = max(0, sn(t * (1.1 + i * 0.13) + i * 1.3))
        let a: Double = flash * flash.squareRoot()
        oval(g, x, y, 4.6, 4.6, ac.opacity(0.2 * a))
        oval(g, x, y, 1.3, 1.3, ac.opacity(0.25 + 0.75 * a))
    }
}

private func beat(_ g: GraphicsContext, _ w: Double, _ t: Double, _ ac: Color) {
    func y(_ u: Double) -> Double {
        let q = (u * 2.6).truncatingRemainder(dividingBy: 1)
        if q > 0.3 && q < 0.36 { return 12 - (q - 0.3) / 0.06 * 2.4 }
        if q >= 0.36 && q < 0.42 { return 12 + 3 * sn((q - 0.36) / 0.06 * .pi) }
        if q >= 0.42 && q < 0.5 { return 12 - 9.5 * sn((q - 0.42) / 0.08 * .pi) }
        if q >= 0.5 && q < 0.57 { return 12 + 5.5 * sn((q - 0.5) / 0.07 * .pi) }
        if q > 0.68 && q < 0.82 { return 12 - 2.4 * sn((q - 0.68) / 0.14 * .pi) }
        return 12
    }
    let n = 60, head = (t * 0.42).truncatingRemainder(dividingBy: 1.15)
    var was = CGPoint(x: 6, y: y(0))
    for i in 1...n {
        let u = Double(i) / Double(n), p = CGPoint(x: 6 + u * (w - 12), y: y(u))
        var age = head - u
        if age < 0 { age += 1.15 }
        let a = 1 - age / 0.8
        if a > 0.03 { g.stroke(segment(was, p), with: .color(.white.opacity(a)), lineWidth: 1.6) }
        was = p
    }
    if head <= 1 { oval(g, 6 + head * (w - 12), y(head), 2.2, 2.2, ac) }
}

@MainActor
struct AnimView: View {
    let kind: String
    let width: CGFloat
    let accent: Color
    let paused: Bool
    @State private var start = Date()
    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 20, paused: paused)) { tl in
            let t = max(0, tl.date.timeIntervalSince(start)) + 0.6
            let k = kind, c = accent
            Canvas { g, size in drawAnim(g, k, Double(size.width), t, c) }
        }
        .frame(width: width, height: 24)
        .clipped()
        .accessibilityHidden(true)
    }
}

/// Mata atau animasi sesuai pilihan. Mode acak berganti tiap 25 detik.
@MainActor
struct IdleView: View {
    @ObservedObject var model: AppModel
    let width: CGFloat
    var body: some View {
        let d = model.data
        let kind = d.rest == "mata" ? "mata" : (d.anim == "acak" ? model.randomAnim : d.anim)
        ZStack {
            if kind == "mata" { EyesView(style: d.eyeStyle, color: d.eyeAccent ? model.accent : .ink, paused: model.resting) }
            else { AnimView(kind: kind, width: width, accent: model.accent, paused: model.resting) }
        }
        .id(kind)
        .transition(.move(edge: .bottom).combined(with: .opacity))
        .animation(.easeOut(duration: 0.4), value: kind)
    }
}
