// Efek yang muncul sebagai respons: angka berjalan, getar, centang tergambar, kerangka memuat, dan perayaan kecil.
import AppKit
import SwiftUI

/// Angka berjalan ke nilai baru.
struct CountUp: View, Animatable {
    var value: Double
    let size: CGFloat
    let format: (Double) -> String
    var animatableData: Double { get { value } set { value = newValue } }
    var body: some View { Text(format(value)).txt(size, 300).fixedSize() }
}
@MainActor
struct CountNumber: View {
    let target: Double
    let size: CGFloat
    let format: (Double) -> String
    @State private var shown = 0.0
    var body: some View {
        CountUp(value: shown, size: size, format: format)
            .onAppear { withAnimation(.easeOut(duration: 0.75)) { shown = target } }
            .onChange(of: target) { v in withAnimation(.easeOut(duration: 0.7)) { shown = v } }
            .accessibilityLabel(format(target))
    }
}

struct ShakeEffect: GeometryEffect {
    var turns: CGFloat
    var animatableData: CGFloat { get { turns } set { turns = newValue } }
    func effectValue(size: CGSize) -> ProjectionTransform {
        let p = turns - turns.rounded(.down)
        return ProjectionTransform(CGAffineTransform(translationX: 8 * sin(p * .pi * 6) * (1 - p), y: 0))
    }
}

/// Terangkat sedikit saat disorot.
struct HoverLift: ViewModifier {
    @State private var over = false
    func body(content: Content) -> some View {
        content
            .offset(y: over ? -3 : 0)
            .shadow(color: .black.opacity(over ? 0.35 : 0), radius: 8, y: 5)
            .animation(.spring(response: 0.32, dampingFraction: 0.6), value: over)
            .onHover { over = $0 }
    }
}
extension View { func lift() -> some View { modifier(HoverLift()) } }

/// Lingkaran tugas yang mengisi, lalu centangnya tergambar.
struct CheckMark: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.width * 0.30, y: r.height * 0.52))
        p.addLine(to: CGPoint(x: r.width * 0.44, y: r.height * 0.67))
        p.addLine(to: CGPoint(x: r.width * 0.71, y: r.height * 0.35))
        return p
    }
}

/// Kerangka abu-abu dengan kilau berjalan selama cuaca dimuat.
@MainActor
struct SkeletonView: View {
    @Environment(\.accessibilityReduceMotion) private var still
    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: still)) { tl in
            Canvas { g, size in
                let w = Double(size.width), t = tl.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1.7) / 1.7
                let x = -260 + t * (w + 520)
                let shade = GraphicsContext.Shading.linearGradient(Gradient(colors: [.white.opacity(0.08), .white.opacity(0.22), .white.opacity(0.08)]), startPoint: CGPoint(x: x - 130, y: 0), endPoint: CGPoint(x: x + 130, y: 50))
                func box(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ r: Double) { g.fill(Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: r), with: shade) }
                box(0, 8, 112, 62, 14)
                box(134, 22, 96, 16, 8)
                box(134, 46, 64, 12, 6)
                for i in 0..<4 {
                    let short = Double(i % 2) * 14, y = 4 + Double(i) * 22
                    box(w - 170, y, 52, 11, 5.5)
                    box(w - 60 + short, y, 60 - short, 11, 5.5)
                }
                for i in 0..<8 {
                    let c = w / 8 * (Double(i) + 0.5)
                    box(c - 13, 112, 26, 10, 5)
                    box(c - 11, 130, 22, 22, 11)
                    box(c - 14, 160, 28, 12, 6)
                    box(c - 10, 180, 20, 9, 4.5)
                }
            }
        }
        .accessibilityLabel("Memuat cuaca")
    }
}

/// Perayaan kecil: serpihan warna aksen yang meletup, lalu jatuh dan memudar.
@MainActor
struct PartyView: View {
    struct Bit { let x: Double, y: Double, vx: Double, vy: Double, size: Double, spin: Double, late: Double, color: Color }
    let start: Date
    let origin: CGPoint
    let width: Double
    let accent: Color
    @State private var bits: [Bit] = []
    @State private var over = true

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 45, paused: over)) { tl in
            Canvas { g, _ in
                for b in bits { paint(g, b, tl.date.timeIntervalSince(start) - b.late) }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task(id: start) {
            if Date().timeIntervalSince(start) > 1 { return }
            let colors = [accent, Color.ink, Color(hex: "FF8296"), Color(hex: "A9DDF5"), accent]
            bits = (0..<34).map { _ in
                let side = Double.random(in: -1...1)
                return Bit(x: Double(origin.x) + side * width * 0.42, y: Double(origin.y), vx: side * 70 + Double.random(in: -30...30), vy: -40 - Double.random(in: 0...95), size: Double.random(in: 2.2...4.8), spin: Double.random(in: -450...450), late: Double.random(in: 0...0.14), color: colors.randomElement() ?? accent)
            }
            over = false
            try? await Task.sleep(nanoseconds: 1_950_000_000)
            if !Task.isCancelled { over = true; bits = [] }
        }
    }
    private func paint(_ g: GraphicsContext, _ b: Bit, _ t: Double) {
        if t <= 0 { return }
        let a = min(1, t / 0.08) * max(0, 1 - max(0, t - 0.8) / 0.9)
        if a <= 0.01 { return }
        var c = g
        let x: Double = b.x + b.vx * t * (1 - 0.22 * t), y: Double = b.y + b.vy * t + 105 * t * t
        c.translateBy(x: x, y: y)
        c.rotate(by: .degrees(b.spin * t))
        let thin = abs(cs(t * 7 + b.size * 9)), h = max(0.6, b.size * 1.2 * thin)
        c.fill(Path(roundedRect: CGRect(x: -b.size, y: -h / 2, width: b.size * 2, height: h), cornerRadius: 0.8), with: .color(b.color.opacity(a)))
    }
}
