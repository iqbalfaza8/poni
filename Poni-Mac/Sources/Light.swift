// Cahaya pada notch: tepi berkilau, sorotan yang mengikuti mouse, dan tekstur halus. Sama dengan Light.cs di Windows.
import AppKit
import SwiftUI

/// Posisi cahaya mengejar mouse dengan halus.
final class LightBrain {
    var x = 0.0, y = 0.0, heat = 0.0
    private var last = 0.0
    func step(_ now: Double, _ at: CGPoint?, _ w: Double, _ h: Double) {
        let dt = last == 0 ? 0 : min(0.1, max(0, now - last))
        last = now
        // Tanpa mouse, cahaya berkelana pelan di sepanjang tepi bawah.
        let tx = at.map { Double($0.x) } ?? w * (0.5 + 0.4 * sn(now * 0.42)), ty = at.map { min(h, Double($0.y)) } ?? h
        let k = 1 - exp(-dt * (at == nil ? 2.2 : 13))
        if heat < 0.01 && at != nil { x = tx; y = ty }
        x += (tx - x) * k
        y += (ty - y) * k
        heat += ((at == nil ? 0 : 1) - heat) * (1 - exp(-dt * 7))
    }
}

/// Tepi kiri, bawah, dan kanan notch.
struct RimShape: Shape {
    func path(in r: CGRect) -> Path {
        let h = r.height, w = r.width, q = min(28, h * 0.46), k: CGFloat = 0.45, i: CGFloat = 0.7, top = min(11, h * 0.35)
        var p = Path()
        p.move(to: CGPoint(x: i, y: top))
        p.addLine(to: CGPoint(x: i, y: h - q))
        p.addCurve(to: CGPoint(x: q, y: h - i), control1: CGPoint(x: i, y: h - q * k), control2: CGPoint(x: q * k, y: h - i))
        p.addLine(to: CGPoint(x: w - q, y: h - i))
        p.addCurve(to: CGPoint(x: w - i, y: h - q), control1: CGPoint(x: w - q * k, y: h - i), control2: CGPoint(x: w - i, y: h - q * k))
        p.addLine(to: CGPoint(x: w - i, y: top))
        return p
    }
}

enum Grain {
    /// Butiran sangat halus. Membuat gradasi terasa seperti bahan dan menghilangkan garis-garis warna.
    static let image: NSImage = {
        let n = 128
        guard let b = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: n, pixelsHigh: n, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: n * 4, bitsPerPixel: 32), let d = b.bitmapData else { return NSImage(size: NSSize(width: 1, height: 1)) }
        for i in 0..<(n * n) {
            let a = UInt8.random(in: 0..<10), v = Bool.random() ? a : 0
            d[i * 4] = v; d[i * 4 + 1] = v; d[i * 4 + 2] = v; d[i * 4 + 3] = a
        }
        let m = NSImage(size: NSSize(width: n, height: n))
        m.addRepresentation(b)
        return m
    }()
}

@MainActor
struct LightView: View {
    let mode: Mode
    let tint: RGB
    let pointer: CGPoint?
    let flash: Date
    let opened: Date
    let resting: Bool
    @State private var brain = LightBrain()
    @State private var settled = true
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        let open = mode == .open
        ZStack {
            if open { Image(nsImage: Grain.image).resizable(resizingMode: .tile) }
            TimelineView(.animation(minimumInterval: 1.0 / 40, paused: still || resting || (!open && settled))) { tl in
                Canvas { g, size in draw(g, Double(size.width), Double(size.height), tl.date) }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        // Saat kecil dan tidak disentuh, tidak ada yang digambar ulang.
        .task(id: "\(pointer != nil)\(flash.timeIntervalSince1970)\(open)") {
            settled = false
            if pointer != nil { return }
            try? await Task.sleep(nanoseconds: 2_900_000_000)
            if !Task.isCancelled { settled = true }
        }
    }
    private func draw(_ g: GraphicsContext, _ w: Double, _ h: Double, _ date: Date) {
        let now = date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 100_000), open = mode == .open
        brain.step(now, pointer, w, h)
        let glow = tint.mix(.white, 0.55), bright = tint.mix(.white, 0.8)
        if open {
            if brain.heat > 0.01 { g.fill(Path(ellipseIn: CGRect(x: brain.x - 190, y: brain.y - 190, width: 380, height: 380)), with: spot(tint.mix(.white, 0.45), 0.22 * brain.heat, brain.x, brain.y, 190)) }
            let since = date.timeIntervalSince(opened)
            if since >= 0.1 && since < 1 {
                // Sapuan cahaya saat baru dibuka.
                let p = (since - 0.1) / 0.9, e = 1 - pow(1 - p, 2.4), cx = -160 + e * (w + 320), a = 0.17 * sn(p * .pi)
                g.fill(Path(CGRect(x: 0, y: 0, width: w, height: h)), with: .linearGradient(Gradient(colors: [.white.opacity(0), .white.opacity(a), .white.opacity(0)]), startPoint: CGPoint(x: cx - 120, y: 0), endPoint: CGPoint(x: cx + 120, y: 70)))
            }
        }
        let rim = RimShape().path(in: CGRect(x: 0, y: 0, width: w, height: h))
        g.stroke(rim, with: .linearGradient(Gradient(colors: [.white.opacity(0), .white.opacity(h > 60 ? 0.2 : 0.13)]), startPoint: .zero, endPoint: CGPoint(x: 0, y: h)), lineWidth: 1)
        // Pengingat menyalakan seluruh tepi, berdenyut dua kali, lalu padam.
        let f = date.timeIntervalSince(flash), wave = sn(min(1, max(0, f) / 2.6) * .pi * 2)
        let power = f >= 0 && f < 2.6 ? wave * wave * (1 - f / 2.9) : 0
        let a = min(1, (open ? 0.5 : 0) + 0.5 * brain.heat + power)
        if a < 0.02 { return }
        let all = power > 0.3, r = all ? w * 0.7 : max(46, min(230, w * 0.34)), cx = all ? w / 2 : brain.x, cy = all ? h : brain.y
        g.stroke(rim, with: spot(glow, a * 0.3, cx, cy, r), lineWidth: 5)
        g.stroke(rim, with: spot(bright, a, cx, cy, r), lineWidth: 1.3)
    }
    private func spot(_ c: RGB, _ a: Double, _ x: Double, _ y: Double, _ r: Double) -> GraphicsContext.Shading {
        let stops = [Gradient.Stop(color: c.color(a), location: 0), Gradient.Stop(color: c.color(a * 0.45), location: 0.4), Gradient.Stop(color: c.color(0), location: 1)]
        return .radialGradient(Gradient(stops: stops), center: CGPoint(x: x, y: y), startRadius: 0, endRadius: r)
    }
}
