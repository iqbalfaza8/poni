// Font, warna, ikon, dan gambar khas Poni.
import AppKit
import CoreText
import SwiftUI

extension Color {
    init(hex: String) {
        let v = UInt32(hex, radix: 16) ?? 0xFFFFFF
        self.init(red: Double((v >> 16) & 255) / 255, green: Double((v >> 8) & 255) / 255, blue: Double(v & 255) / 255)
    }
    static let ink = Color(hex: "F3F3F4")
    static let mute = Color.white.opacity(0.66)
    static let card = Color.white.opacity(0.09)
    static let cardHi = Color.white.opacity(0.19)
    static let hair = Color.white.opacity(0.11)
    static let good = Color(hex: "A9C9B0")
}

enum Fonts {
    /// Font ditanam di dalam Poni.app, tidak dipasang ke macOS.
    static func register() {
        let urls = Bundle.main.urls(forResourcesWithExtension: "ttf", subdirectory: nil) ?? []
        for u in urls { CTFontManagerRegisterFontsForURL(u as CFURL, .process, nil) }
    }
    static func name(_ w: Int) -> String {
        if w <= 300 { return "HankenGrotesk-Light" }
        if w <= 400 { return "HankenGrotesk-Regular" }
        if w <= 500 { return "HankenGrotesk-Medium" }
        return "HankenGrotesk-SemiBold"
    }
    static func font(_ size: CGFloat, _ w: Int = 400) -> Font { Font.custom(name(w), fixedSize: size).monospacedDigit() }
    static func width(_ s: String, _ size: CGFloat, _ w: Int = 600) -> CGFloat {
        let f = NSFont(name: name(w), size: size) ?? NSFont.systemFont(ofSize: size, weight: .semibold)
        // Semua angka diukur sebagai 0 supaya lebar notch tidak bergoyang tiap detik.
        let steady = String(s.map { $0.isNumber ? "0" : $0 })
        return (steady as NSString).size(withAttributes: [.font: f]).width.rounded(.up) + 2
    }
}

extension View {
    func txt(_ size: CGFloat, _ w: Int = 400, _ c: Color = .ink) -> some View { self.font(Fonts.font(size, w)).foregroundColor(c).lineLimit(1) }
}

// MARK: - Bentuk notch: dua telinga cekung di atas, sudut membulat di bawah

struct NotchShape: Shape {
    func path(in r: CGRect) -> Path {
        let e = min(11, r.height * 0.35), q = min(28, r.height * 0.46), k: CGFloat = 0.45
        let l = r.minX + 11, x = r.maxX - 11, h = r.maxY
        var p = Path()
        p.move(to: CGPoint(x: l - e, y: r.minY))
        p.addCurve(to: CGPoint(x: l, y: r.minY + e), control1: CGPoint(x: l - e * k, y: r.minY), control2: CGPoint(x: l, y: r.minY + e * k))
        p.addLine(to: CGPoint(x: l, y: h - q))
        p.addCurve(to: CGPoint(x: l + q, y: h), control1: CGPoint(x: l, y: h - q * k), control2: CGPoint(x: l + q * k, y: h))
        p.addLine(to: CGPoint(x: x - q, y: h))
        p.addCurve(to: CGPoint(x: x, y: h - q), control1: CGPoint(x: x - q * k, y: h), control2: CGPoint(x: x, y: h - q * k))
        p.addLine(to: CGPoint(x: x, y: r.minY + e))
        p.addCurve(to: CGPoint(x: x + e, y: r.minY), control1: CGPoint(x: x, y: r.minY + e * k), control2: CGPoint(x: x + e * k, y: r.minY))
        p.closeSubpath()
        return p
    }
}

// MARK: - Ikon dua lapis (data di IconData.swift, kotak 24x24)

enum SVG {
    private static var cache: [String: Path] = [:]
    static func path(_ s: String) -> Path {
        if let p = cache[s] { return p }
        let p = build(s)
        cache[s] = p
        return p
    }

    private static func build(_ s: String) -> Path {
        var nums: [CGFloat] = []
        var cmd: Character = " "
        var token = ""
        var p = Path()
        var at = CGPoint.zero, start = CGPoint.zero

        func flushToken() {
            if let v = Double(token) { nums.append(CGFloat(v)) }
            token = ""
        }
        func apply() {
            flushToken()
            switch cmd {
            case "M":
                if nums.count >= 2 { at = CGPoint(x: nums[0], y: nums[1]); start = at; p.move(to: at) }
            case "L":
                var i = 0
                while i + 1 < nums.count { at = CGPoint(x: nums[i], y: nums[i + 1]); p.addLine(to: at); i += 2 }
            case "H":
                if let x = nums.first { at.x = x; p.addLine(to: at) }
            case "V":
                if let y = nums.first { at.y = y; p.addLine(to: at) }
            case "C":
                var i = 0
                while i + 5 < nums.count {
                    let to = CGPoint(x: nums[i + 4], y: nums[i + 5])
                    p.addCurve(to: to, control1: CGPoint(x: nums[i], y: nums[i + 1]), control2: CGPoint(x: nums[i + 2], y: nums[i + 3]))
                    at = to
                    i += 6
                }
            case "A":
                if nums.count >= 7 {
                    let to = CGPoint(x: nums[5], y: nums[6])
                    arc(&p, at, to, nums[0], nums[3] != 0, nums[4] != 0)
                    at = to
                }
            case "Z":
                p.closeSubpath()
                at = start
            default: break
            }
            nums = []
        }
        for ch in s {
            if ch.isLetter { apply(); cmd = ch }
            else if ch == " " || ch == "," { flushToken() }
            else { token.append(ch) }
        }
        apply()
        return p
    }

    // Busur lingkaran sebagai garis-garis pendek. Cukup halus untuk ukuran ikon.
    private static func arc(_ p: inout Path, _ a: CGPoint, _ b: CGPoint, _ radius: CGFloat, _ large: Bool, _ sweep: Bool) {
        let x1 = (a.x - b.x) / 2, y1 = (a.y - b.y) / 2
        let half = x1 * x1 + y1 * y1
        if half == 0 { return }
        let r = max(radius, half.squareRoot())
        let k = (max(0, r * r - half) / half).squareRoot() * (large != sweep ? 1 : -1)
        let cx = k * y1 + (a.x + b.x) / 2, cy = -k * x1 + (a.y + b.y) / 2
        let from = atan2(a.y - cy, a.x - cx)
        var turn = atan2(b.y - cy, b.x - cx) - from
        if sweep && turn < 0 { turn += 2 * .pi }
        if !sweep && turn > 0 { turn -= 2 * .pi }
        for i in 1...20 {
            let t = from + turn * CGFloat(i) / 20
            p.addLine(to: CGPoint(x: cx + r * cos(t), y: cy + r * sin(t)))
        }
    }
}

@MainActor
struct Icon: View {
    let name: String
    var size: CGFloat = 18
    var color: Color = .ink
    var tint: Color? = nil

    var body: some View {
        let art = IconData.all[name] ?? ["", "", ""]
        let z = size / 24
        let scale = CGAffineTransform(scaleX: z, y: z)
        let line = SVG.path(art[0]).applying(scale), area = SVG.path(art[1]).applying(scale), dot = SVG.path(art[2]).applying(scale)
        return ZStack {
            area.fill(tint ?? color.opacity(0.26))
            line.stroke(color, style: StrokeStyle(lineWidth: size < 20 ? 1.35 : 1.5, lineCap: .round, lineJoin: .round))
            dot.fill(color)
        }
        .frame(width: size, height: size)
    }
}

// MARK: - Tombol dan bagian kecil

struct SoftButton: ButtonStyle {
    var fill: Color = .clear
    var radius: CGFloat = 8
    func makeBody(configuration: Configuration) -> some View { SoftBody(configuration: configuration, fill: fill, radius: radius) }

    struct SoftBody: View {
        let configuration: ButtonStyleConfiguration
        let fill: Color
        let radius: CGFloat
        @State private var over = false
        var body: some View {
            configuration.label
                .background(RoundedRectangle(cornerRadius: radius, style: .continuous).fill(fill))
                .background(RoundedRectangle(cornerRadius: radius, style: .continuous).fill(Color.white.opacity(over ? 0.08 : 0)))
                .contentShape(Rectangle())
                .scaleEffect(configuration.isPressed ? 0.93 : 1)
                .animation(.spring(response: 0.28, dampingFraction: 0.55), value: configuration.isPressed)
                .animation(.easeOut(duration: 0.15), value: over)
                .onHover { over = $0 }
        }
    }
}

@MainActor
struct SymbolButton: View {
    let symbol: String
    let label: String
    var size: CGFloat = 11
    var color: Color = .mute
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: size, weight: .medium)).foregroundColor(color).frame(width: 26, height: 26)
        }
        .buttonStyle(SoftButton())
        .help(label)
        .accessibilityLabel(label)
    }
}

@MainActor
struct Hair: View { var body: some View { Rectangle().fill(Color.hair).frame(height: 1) } }

@MainActor
struct Field: View {
    let hint: String
    let submit: (String) -> Bool   // true = kosongkan isian
    var changed: ((String) -> Void)? = nil
    @State private var text = ""
    @State private var shakes: CGFloat = 0
    var body: some View {
        TextField("", text: $text, prompt: Text(hint).foregroundColor(.mute))
            .textFieldStyle(.plain)
            .font(Fonts.font(13))
            .foregroundColor(.ink)
            .padding(.horizontal, 12)
            .frame(height: 32)
            .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Color.card))
            .onChange(of: text) { v in changed?(v) }
            .onSubmit {
                let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
                if t.isEmpty { return }
                if submit(t) { text = "" } else if changed == nil { withAnimation(.linear(duration: 0.42)) { shakes += 1 }; AppModel.shared.feel(.curiga) }     // tidak terbaca: bergetar
            }
            .modifier(ShakeEffect(turns: shakes))
    }
}

@MainActor
struct Choice: View {
    let title: String
    let on: Bool
    let action: () -> Void
    var body: some View {
        Button(action: action) { Text(title).txt(12.5, 400, on ? .ink : .mute).padding(.horizontal, 9).frame(height: 26) }
            .buttonStyle(SoftButton(fill: on ? .cardHi : .clear, radius: 7))
            .accessibilityAddTraits(on ? [.isSelected] : [])
    }
}

/// Bilah geser. Titiknya muncul saat disorot atau digeser.
@MainActor
struct SlideBar: View {
    let label: String
    let value: Double
    var thick: CGFloat = 6
    var live: ((Double) -> Void)? = nil
    var done: ((Double) -> Void)? = nil
    @State private var drag: Double?
    @State private var over = false
    var body: some View {
        GeometryReader { geo in
            let w = max(1, geo.size.width)
            let v = CGFloat(max(0, min(1, drag ?? value)))
            ZStack(alignment: .leading) {
                Capsule().fill(Color.cardHi).frame(height: thick)
                Capsule().fill(Color.ink).frame(width: max(thick, w * v), height: thick)
                Circle().fill(Color.ink).frame(width: 14, height: 14).offset(x: min(w - 14, max(0, w * v - 7))).opacity(over || drag != nil ? 1 : 0)
            }
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .onHover { over = $0 }
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { g in let x = max(0, min(1, Double(g.location.x / w))); drag = x; live?(x) }
                .onEnded { g in let x = max(0, min(1, Double(g.location.x / w))); drag = nil; live?(x); done?(x) })
        }
        .frame(height: 22)
        .accessibilityElement()
        .accessibilityLabel(label)
        .accessibilityValue("\(Int(value * 100)) persen")
        .accessibilityAdjustableAction { d in
            let x = max(0, min(1, value + (d == .increment ? 0.05 : -0.05)))
            live?(x)
            done?(x)
        }
    }
}

// MARK: - Latar hidup

struct RGB: Hashable {
    var r: Double, g: Double, b: Double
    init(_ hex: String) {
        let v = UInt32(hex, radix: 16) ?? 0
        r = Double((v >> 16) & 255) / 255
        g = Double((v >> 8) & 255) / 255
        b = Double(v & 255) / 255
    }
    init(r: Double, g: Double, b: Double) { self.r = r; self.g = g; self.b = b }
    init(_ c: Color) {
        let n = NSColor(c).usingColorSpace(.sRGB) ?? NSColor.gray
        r = Double(n.redComponent)
        g = Double(n.greenComponent)
        b = Double(n.blueComponent)
    }
    func mix(_ o: RGB, _ k: Double) -> RGB { RGB(r: r + (o.r - r) * k, g: g + (o.g - g) * k, b: b + (o.b - b) * k) }
    func color(_ a: Double = 1) -> Color { Color(.sRGB, red: r, green: g, blue: b, opacity: a) }
    static let black = RGB("000000")
    static let white = RGB("FFFFFF")
}

struct Mood: Hashable {
    var base: RGB, left: RGB, right: RGB
    var effect = ""   // bintang, hujan
    init(_ a: String, _ b: String, _ c: String, _ effect: String = "") { base = RGB(a); left = RGB(b); right = RGB(c); self.effect = effect }

    static func sky(_ c: City) -> Mood {
        let now = Prayer.cityNow(c), p = Prayer.times(now, c)
        if now < p[0].addingTimeInterval(-600) || now > p[5] { return Mood("10163A", "2C3A8C", "5A3486", "bintang") }
        if now < p[1].addingTimeInterval(2700) { return Mood("2A1B45", "7C3F66", "C4734E") }
        if now < p[3].addingTimeInterval(2700) { return Mood("0E2C4A", "1F6499", "2B8C97") }
        if now < p[4].addingTimeInterval(-3000) { return Mood("2B2340", "7A5A3A", "B5793C") }
        return Mood("2A1436", "B4513C", "74307F")
    }
    static func air(_ w: WeatherNow?) -> Mood {
        guard let w = w else { return Mood("1A2A3C", "2E5272", "476A86") }
        if w.code >= 95 { return Mood("1B1836", "40337A", "5B4A92", "hujan") }
        if w.code >= 51 { return Mood("14253A", "2A557A", "3C6F86", "hujan") }
        if !w.day { return Mood("10163A", "2A3B86", "41509A", "bintang") }
        if w.code >= 3 { return Mood("212E3D", "466078", "5F7889") }
        return Mood("0F3357", "2371AC", "C08F45")
    }
    static func album(_ tint: Color?) -> Mood {
        var m = Mood("2A1440", "6A2F92", "A63E6C")
        if let t = tint {
            let c = RGB(t), turned = RGB(r: c.b, g: c.r, b: c.g)
            m.base = c.mix(.black, 0.78)
            m.left = c.mix(.black, 0.42)
            m.right = c.mix(turned, 0.45).mix(.black, 0.5)
        }
        return m
    }
}

/// Bilangan acak tetap, supaya bintang dan hujan tidak melompat-lompat.
func seeded(_ i: Int) -> Double {
    let x = sin(Double(i) * 12.9898 + 4.1) * 43758.5453
    return x - x.rounded(.down)
}

@MainActor
struct SkyView: View {
    let mood: Mood
    let moving: Bool
    @Environment(\.accessibilityReduceMotion) private var still
    var body: some View {
        ZStack {
            LinearGradient(colors: [.black, mood.base.color()], startPoint: .top, endPoint: .bottom)
            TimelineView(.animation(minimumInterval: 1.0 / 18, paused: still || !moving)) { tl in
                let t = tl.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 100_000)
                let m = mood
                Canvas { g, size in drawSky(g, size, t, m) }
            }
            .id(mood)
            .transition(.opacity)
            LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.45))
        }
        .animation(.easeInOut(duration: 0.7), value: mood)
        .allowsHitTesting(false)
    }
}

private func glow(_ g: GraphicsContext, _ c: RGB, _ a: Double, _ x: Double, _ y: Double, _ rx: Double, _ ry: Double) {
    var k = g
    k.translateBy(x: x, y: y)
    k.scaleBy(x: 1, y: ry / rx)
    let stops = [Gradient.Stop(color: c.color(a), location: 0), Gradient.Stop(color: c.color(a * 0.62), location: 0.35),
                 Gradient.Stop(color: c.color(a * 0.2), location: 0.7), Gradient.Stop(color: c.color(0), location: 1)]
    let shade = GraphicsContext.Shading.radialGradient(Gradient(stops: stops), center: .zero, startRadius: 0, endRadius: rx)
    k.fill(Path(ellipseIn: CGRect(x: -rx, y: -rx, width: rx * 2, height: rx * 2)), with: shade)
}

private func drawSky(_ g: GraphicsContext, _ size: CGSize, _ t: Double, _ m: Mood) {
    let w = Double(size.width), h = Double(size.height)
    let lx: Double = 0.16 + 0.07 * sn(t * 0.31)
    let ly: Double = 1.02 + 0.08 * cs(t * 0.23)
    let rx: Double = 0.86 + 0.06 * cs(t * 0.27)
    let ry: Double = 1.08 + 0.09 * sn(t * 0.37)
    let mx: Double = 0.52 + 0.16 * sn(t * 0.19 + 2)
    let my: Double = 1.05 + 0.06 * sn(t * 0.41)
    glow(g, m.left, 0.85, w * lx, h * ly, w * 0.56, h * 0.95)
    glow(g, m.right, 0.85, w * rx, h * ry, w * 0.5, h * 0.9)
    glow(g, m.left.mix(m.right, 0.5), 0.4, w * mx, h * my, w * 0.3, h * 0.55)
    if m.effect == "bintang" {
        for i in 0..<46 {
            let rate: Double = 0.7 + seeded(i + 100) * 1.6
            let blink: Double = 0.55 + 0.45 * sn(t * rate + Double(i))
            let a = (0.2 + 0.55 * seeded(i + 200)) * blink
            let s = 0.6 + seeded(i + 150) * 0.8
            let x = seeded(i) * w, y = 44 + seeded(i + 50) * (h - 50)
            g.fill(Path(ellipseIn: CGRect(x: x - s, y: y - s, width: s * 2, height: s * 2)), with: .color(.white.opacity(a)))
        }
    } else if m.effect == "hujan" {
        var p = Path()
        for i in 0..<54 {
            let speed = 190 + seeded(i + 100) * 150, len = 9 + seeded(i + 60) * 9
            let fall: Double = seeded(i + 200) * h + t * speed
            let y: Double = 36 + fall.truncatingRemainder(dividingBy: max(1, h - 26))
            let x = seeded(i) * w - (y - 36) * 0.16
            p.move(to: CGPoint(x: x, y: y))
            p.addLine(to: CGPoint(x: x - len * 0.16, y: y + len))
        }
        g.stroke(p, with: .color(Color(hex: "D7E8FF").opacity(0.2)), lineWidth: 1)
    }
}

// MARK: - Muka jam, lengkung matahari, dan gelas

/// 60 garis: sisa waktu menyala, yang lewat meredup.
struct DialShape: View, Animatable {
    var value: Double
    var accent: Color
    var animatableData: Double { get { value } set { value = newValue } }
    var body: some View {
        let v = value, ac = accent
        return Canvas { g, size in
            let r = min(size.width, size.height) / 2, cx = size.width / 2, cy = size.height / 2
            let lit = Int((v * 60 - 0.001).rounded(.up))
            for i in 0..<60 {
                let a = CGFloat(i) * .pi / 30
                let s = sin(a), c = -cos(a)
                let on = i < lit, head = on && i == lit - 1 && v < 1
                let len: CGFloat = head ? 15 : (i % 5 == 0 ? 11 : 7)
                var p = Path()
                p.move(to: CGPoint(x: cx + s * (r - 1), y: cy + c * (r - 1)))
                p.addLine(to: CGPoint(x: cx + s * (r - len), y: cy + c * (r - len)))
                let color: Color = head ? ac : (on ? .ink : .cardHi)
                g.stroke(p, with: .color(color), style: StrokeStyle(lineWidth: head ? 2.4 : 1.6, lineCap: .round))
            }
        }
    }
}

struct SunPathView: View, Animatable {
    var reach: Double          // 0 sampai 1, untuk animasi saat dibuka
    var now: Double
    var times: [Double]
    var accent: Color
    var animatableData: Double { get { reach } set { reach = newValue } }
    var body: some View {
        let here = now * reach, marks = times, ac = accent
        return Canvas { g, size in
            guard marks.count == 6 else { return }
            let w = Double(size.width), h = Double(size.height)
            func y(_ f: Double) -> Double { h * 0.5 + cs(f * 2 * .pi) * h * 0.4 }
            func curve(_ a: Double, _ b: Double) -> Path {
                var p = Path()
                p.move(to: CGPoint(x: a * w, y: y(a)))
                for i in 1...80 { let f = a + (b - a) * Double(i) / 80; p.addLine(to: CGPoint(x: f * w, y: y(f))) }
                return p
            }
            func dot(_ f: Double, _ r: Double, _ c: Color) {
                g.fill(Path(ellipseIn: CGRect(x: f * w - r, y: y(f) - r, width: r * 2, height: r * 2)), with: .color(c))
            }
            g.stroke(curve(here, 1), with: .color(.cardHi), lineWidth: 1.5)
            let trail = GraphicsContext.Shading.linearGradient(Gradient(colors: [Color.white.opacity(0.08), .ink]), startPoint: .zero, endPoint: CGPoint(x: here * w, y: 0))
            if here > 0.02 { g.stroke(curve(0, here), with: trail, lineWidth: 1.5) }
            let level = (y(marks[1]) + y(marks[4])) / 2
            var line = Path()
            line.move(to: CGPoint(x: 0, y: level))
            line.addLine(to: CGPoint(x: w, y: level))
            g.stroke(line, with: .color(.hair), lineWidth: 1)
            for f in marks { dot(f, 2.8, f <= here ? .ink : Color.white.opacity(0.55)) }
            let c = CGPoint(x: here * w, y: y(here))
            let halo = GraphicsContext.Shading.radialGradient(Gradient(colors: [ac.opacity(0.47), ac.opacity(0)]), center: c, startRadius: 0, endRadius: 20)
            g.fill(Path(ellipseIn: CGRect(x: c.x - 20, y: c.y - 20, width: 40, height: 40)), with: halo)
            dot(here, 5, ac)
        }
    }
}

struct GlassShape: Shape {
    func path(in r: CGRect) -> Path {
        let k = r.width * 0.1, q: CGFloat = 12
        var p = Path()
        p.move(to: CGPoint(x: 1, y: 1))
        p.addLine(to: CGPoint(x: k - 1, y: r.height - q))
        p.addQuadCurve(to: CGPoint(x: k + q, y: r.height - 1), control: CGPoint(x: k, y: r.height - 1))
        p.addLine(to: CGPoint(x: r.width - k - q, y: r.height - 1))
        p.addQuadCurve(to: CGPoint(x: r.width - k + 1, y: r.height - q), control: CGPoint(x: r.width - k, y: r.height - 1))
        p.addLine(to: CGPoint(x: r.width - 1, y: 1))
        return p
    }
}

struct WaveShape: Shape {
    var level: Double
    var phase: Double
    var animatableData: Double { get { level } set { level = newValue } }
    func path(in r: CGRect) -> Path {
        let w = Double(r.width), h = Double(r.height), y = 14 + (h - 14) * (1 - level)
        var p = Path()
        p.move(to: CGPoint(x: 0, y: h))
        for i in 0...30 { let u = Double(i) / 30; p.addLine(to: CGPoint(x: w * u, y: y + sn(u * 6.3 + phase) * 3)) }
        p.addLine(to: CGPoint(x: w, y: h))
        p.closeSubpath()
        return p
    }
}

@MainActor
struct TankView: View {
    let level: Double
    @Environment(\.accessibilityReduceMotion) private var still
    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 20, paused: still)) { tl in
            let t = tl.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 10_000) * 1.5
            ZStack {
                GlassShape().fill(Color.black.opacity(0.14))
                if level > 0 {
                    ZStack {
                        WaveShape(level: level, phase: t * 0.7).fill(Color(hex: "294A61"))
                        WaveShape(level: level, phase: t + 2.2).fill(LinearGradient(colors: [Color(hex: "8DB6D3"), Color(hex: "2F556F")], startPoint: .top, endPoint: .bottom)).offset(y: 4)
                    }
                    .clipShape(GlassShape())
                }
                GlassShape().stroke(Color.white.opacity(0.5), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
            }
        }
        .animation(.easeOut(duration: 0.7), value: level)
    }
}
