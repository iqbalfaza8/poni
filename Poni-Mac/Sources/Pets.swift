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


@MainActor
struct AnimView: View {
    let kind: String
    let width: CGFloat
    let paused: Bool
    /// Mulai dari babak acak, supaya tidak selalu dibuka dengan gerakan yang sama.
    @State private var start = Date(timeIntervalSinceNow: -10 * Double(Int.random(in: 0..<60)))
    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 20, paused: paused)) { tl in
            let t = max(0, tl.date.timeIntervalSince(start)) + 0.6
            let k = kind
            Canvas { g, size in Colorful(g, k, t).draw(k, Double(size.width), t) }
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
            else { AnimView(kind: kind, width: width, paused: model.resting) }
        }
        .id(kind)
        .transition(.move(edge: .bottom).combined(with: .opacity))
        .animation(.easeOut(duration: 0.4), value: kind)
    }
}
