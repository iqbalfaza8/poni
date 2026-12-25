// Delapan animasi saat diam, masing-masing dengan beberapa babak. Dibuat otomatis dari satu naskah supaya sama di Windows, Mac, dan Samsung.
import SwiftUI

struct Colorful {
    let g: GraphicsContext
    private let INK = Color.ink, WHITE = Color.white, BLACK = Color.black
    private let ORANGE = Color(hex: "D99A6A"), YELLOW = Color(hex: "F0CF92"), PINK = Color(hex: "E3A3AE")
    /// Tiga warna serasi untuk tiap animasi.
    private static let palettes: [String: [UInt32]] = ["kucing": [0xF1D9B5, 0xA9B8CC, 0xD9A878], "ikan": [0xE89B7E, 0xF3DEC0, 0x7FB5B5], "pong": [0xE8E2D6, 0x8FA8D8, 0xC9A0C8], "ombak": [0x6E8FD6, 0xA99BE0, 0x8CCBD9], "meteor": [0x8E9BE0, 0xB9A3E3, 0xF2DDB0], "orbit": [0xE9C48A, 0x8FB0DC, 0xD99A86], "kunang": [0xF0D58C, 0xA8CFA0, 0xE6A9B4], "detak": [0xE58A96, 0xF0B9A6, 0xB79BD6]]
    private let pal: [UInt32]
    /// Nomor babak, dan redup di pergantiannya.
    private let V: Double, E: Double

    init(_ g: GraphicsContext, _ kind: String, _ t: Double) {
        self.g = g
        pal = Self.palettes[kind] ?? [0xFFFFFF, 0xFFFFFF, 0xFFFFFF]
        V = (t / 10).rounded(.down)
        let c = t - V * 10
        E = Swift.min(1, Swift.min(c, 10 - c) * 2.5)
    }
    private func hue(_ v: Double) -> Color {
        let x = mod(v, 1) * 3, i = Int(x) % 3, f = x - x.rounded(.down)
        let a = pal[i], b = pal[(i + 1) % 3]
        func part(_ s: UInt32) -> Double {
            let p = Double((a >> s) & 255), q = Double((b >> s) & 255)
            return (p + (q - p) * f) / 255
        }
        return Color(red: part(16), green: part(8), blue: part(0))
    }
    private func pick(_ n: Double) -> Color { hue(mod(n, 3) / 3 + 0.0001) }
    private func sn(_ v: Double) -> Double { Foundation.sin(v) }
    private func cs(_ v: Double) -> Double { Foundation.cos(v) }
    private func ab(_ v: Double) -> Double { Swift.abs(v) }
    private func mn(_ a: Double, _ b: Double) -> Double { Swift.min(a, b) }
    private func mx(_ a: Double, _ b: Double) -> Double { Swift.max(a, b) }
    private func fl(_ v: Double) -> Double { v.rounded(.down) }
    private func sq(_ v: Double) -> Double { v.squareRoot() }
    private func mod(_ a: Double, _ b: Double) -> Double { a - b * (a / b).rounded(.down) }
    private func saw(_ v: Double) -> Double { let x = mod(v, 2); return x < 1 ? x : 2 - x }
    private func rnd(_ i: Double) -> Double { let x = Foundation.sin(i * 12.9898 + 4.1) * 43758.5453; return x - x.rounded(.down) }
    private func oval(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double, _ c: Color, _ a: Double) {
        if a <= 0.004 || rx <= 0 || ry <= 0 { return }
        g.fill(Path(ellipseIn: CGRect(x: x - rx, y: y - ry, width: rx * 2, height: ry * 2)), with: .color(c.opacity(min(1, a))))
    }
    private func line(_ x: Double, _ y: Double, _ x2: Double, _ y2: Double, _ c: Color, _ a: Double, _ w: Double) {
        if a <= 0.004 { return }
        var p = Path()
        p.move(to: CGPoint(x: x, y: y))
        p.addLine(to: CGPoint(x: x2, y: y2))
        g.stroke(p, with: .color(c.opacity(min(1, a))), style: StrokeStyle(lineWidth: w, lineCap: .round))
    }
    private func box(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ r: Double, _ c: Color, _ a: Double) {
        if a <= 0.004 { return }
        g.fill(Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: r), with: .color(c.opacity(min(1, a))))
    }
    private func poly(_ c: Color, _ a: Double, _ v: Double...) {
        var p = Path()
        p.move(to: CGPoint(x: v[0], y: v[1]))
        var i = 2
        while i + 1 < v.count { p.addLine(to: CGPoint(x: v[i], y: v[i + 1])); i += 2 }
        p.closeSubpath()
        g.fill(p, with: .color(c.opacity(min(1, a))))
    }

    private func pulse(_ u: Double) -> Double {
        let q = mod(u * 2.6, 1)
        if (q > 0.3 && q < 0.36) { return 12 - (q - 0.3) / 0.06 * 2.4 }
        if (q >= 0.36 && q < 0.42) { return 12 + 3 * sn((q - 0.36) / 0.06 * 3.1416) }
        if (q >= 0.42 && q < 0.5) { return 12 - 9.5 * sn((q - 0.42) / 0.08 * 3.1416) }
        if (q >= 0.5 && q < 0.57) { return 12 + 5.5 * sn((q - 0.5) / 0.07 * 3.1416) }
        if (q > 0.68 && q < 0.82) { return 12 - 2.4 * sn((q - 0.68) / 0.14 * 3.1416) }
        return 12
    }
    private func heart(_ x: Double, _ y: Double, _ s: Double, _ c: Color, _ a: Double) {
        if a <= 0.004 { return }
        var p = Path()
        p.move(to: CGPoint(x: x, y: y + s))
        p.addCurve(to: CGPoint(x: x, y: y - s * 0.45), control1: CGPoint(x: x - s * 1.9, y: y - s * 0.25), control2: CGPoint(x: x - s * 0.75, y: y - s * 1.5))
        p.addCurve(to: CGPoint(x: x, y: y + s), control1: CGPoint(x: x + s * 0.75, y: y - s * 1.5), control2: CGPoint(x: x + s * 1.9, y: y - s * 0.25))
        g.fill(p, with: .color(c.opacity(min(1, a))))
    }

    func draw(_ kind: String, _ w: Double, _ t: Double) {
        switch kind {
        case "kucing": kucing(w, t)
        case "ikan": ikan(w, t)
        case "pong": pong(w, t)
        case "ombak": ombak(w, t)
        case "meteor": meteor(w, t)
        case "orbit": orbit(w, t)
        case "kunang": kunang(w, t)
        case "detak": detak(w, t)
        default: break
        }
    }

    private func kucing(_ w: Double, _ t: Double) {
        let n = fl(t / 14)
        let c = mod(t, 14)
        let d = mod(n, 2) < 0.5 ? 1.0 : -1.0
        let mode = mod(n, 3)
        let sit = c > 4.6 && c < 9.2 ? 1.0 : 0.0
        let far = c < 4.6 ? c / 4.6 * (w / 2 + 14) - 14 : (sit > 0.5 ? w / 2 : w / 2 + (c - 9.2) / 4.8 * (w / 2 + 16))
        let x = d > 0 ? far : w - far
        let y = 20.5
        for i_ in 0..<12 {
            let i = Double(i_)
            line(i / 12 * w, 21.6, (i + 1) / 12 * w, 21.6, hue(i / 12 + t * 0.05), 0.5, 1)
        }
        let bob = sit > 0.5 ? 0.0 : ab(sn(t * 11)) * 0.7
        let hx = sit > 0.5 ? x + d * 1.5 : x + d * 7.5
        let hy = sit > 0.5 ? y - 12 : y - 11.5 - bob
        if sit > 0.5 {
            let s = sn(t * 3) * 3
            line(x - d * 5, y - 0.8, x - d * 9, y - 1.4, pick(n), 1, 1.8)
            line(x - d * 9, y - 1.4, x - d * (10.6 - s * 0.2), y - 4.6, pick(n), 1, 1.8)
            line(x - d * (10.6 - s * 0.2), y - 4.6, x - d * (9 - s), y - 8.5, pick(n), 1, 1.8)
            oval(x - d, y - 4.5, 5, 5.4, pick(n), 1)
            oval(x + d * 0.8, y - 3.8, 2.6, 3.8, WHITE, 0.55)
        } else {
            let s = sn(t * 5) * 1.6
            line(x - d * 7, y - 8 - bob, x - d * 10.4, y - 10, pick(n), 1, 1.8)
            line(x - d * 10.4, y - 10, x - d * 13 + s, y - 15, pick(n), 1, 1.8)
            for i_ in 0..<4 {
                let i = Double(i_)
                let l = x + d * (i * 3.4 - 6)
                line(l, y - 5.5 - bob, l + sn(t * 11 + mod(i, 2) * 3.1416 + i * 0.4) * 2, y, pick(n), 1, 1.7)
            }
            box(x - d - 7, y - 10 - bob, 14, 6, 3, pick(n), 1)
            for i_ in 0..<3 {
                let i = Double(i_)
                line(x + d * (i * 3 - 5), y - 9.4 - bob, x + d * (i * 3 - 5), y - 7 - bob, BLACK, 0.22, 1.2)
            }
        }
        oval(hx, hy, 4.4, 3.9, pick(n), 1)
        poly(pick(n), 1, hx - 4.1, hy - 1, hx - 3.7, hy - 6, hx - 0.4, hy - 3.3)
        poly(pick(n), 1, hx + 4.1, hy - 1, hx + 3.7, hy - 6, hx + 0.4, hy - 3.3)
        poly(PINK, 0.9, hx - 3.4, hy - 2.4, hx - 3.2, hy - 4.6, hx - 1.5, hy - 3.2)
        poly(PINK, 0.9, hx + 3.4, hy - 2.4, hx + 3.2, hy - 4.6, hx + 1.5, hy - 3.2)
        line(hx - 2.6, hy + 4, hx + 2.6, hy + 4, pick(n + 1), 1, 1.4)
        let nap = sit > 0.5 && mode > 1.5 ? 1.0 : 0.0
        let shut = nap > 0.5 || mod(c, 2.3) < 0.16 ? 0.2 : 0.95
        oval(hx + d * 0.6 - 1.5, hy - 0.2, 0.8, shut, BLACK, 1)
        oval(hx + d * 0.6 + 1.5, hy - 0.2, 0.8, shut, BLACK, 1)
        oval(hx + d * 0.6, hy + 1.3, 0.6, 0.45, PINK, 1)
        let g = mn(1, mx(0, mn((c - 4.4) * 2, (9.4 - c) * 2)))
        if g > 0 {
            if mode < 0.5 {
                let bx = x + d * 17 + sn(t * 1.9) * 7
                let by = 8 + sn(t * 3.1) * 4
                let f = 1.1 + 2.3 * ab(sn(t * 13))
                oval(bx - f * 0.8, by - 1, f, 2.3, hue(t * 0.15), g)
                oval(bx + f * 0.8, by - 1, f, 2.3, hue(t * 0.15 + 0.12), g)
                line(bx, by - 2, bx, by + 2, WHITE, g, 0.9)
            } else {
                if mode < 1.5 {
                    let bx = x + d * (15 + sn(t * 2.2) * 6)
                    line(x + d * 5, y, bx, y, pick(n + 2), 0.7 * g, 1)
                    oval(bx, y - 3, 3.4, 3.4, pick(n + 2), g)
                    line(bx + cs(t * 3) * 2.6, y - 3 + sn(t * 3) * 2.6, bx - cs(t * 3) * 2.6, y - 3 - sn(t * 3) * 2.6, WHITE, 0.6 * g, 0.9)
                    line(bx + cs(t * 3 + 1) * 2.9, y - 3 + sn(t * 3 + 1) * 2.9, bx + cs(t * 3 + 2.6) * 2.9, y - 3 + sn(t * 3 + 2.6) * 2.9, WHITE, 0.45 * g, 0.9)
                } else {
                    for k_ in 0..<3 {
                        let k = Double(k_)
                        let q = mod(t * 0.42 + k / 3, 1)
                        heart(hx + d * (6 + q * 9) + sn(q * 7 + k) * 1.5, hy - 1 - q * 9, 1.2 + q * 1.5, hue(k * 0.2 + t * 0.1), g * sn(q * 3.1416))
                    }
                }
            }
        }
    }

    private func ikan(_ w: Double, _ t: Double) {
        let n = fl(t / 9)
        let q = mod(t, 9) / 9
        let d = mod(n, 2) < 0.5 ? 1.0 : -1.0
        let mode = mod(n, 4)
        for i_ in 0..<6 {
            let i = Double(i_)
            let foot = i < 3 ? 4 + i * 5.0 : w - 4 - (i - 3) * 5
            for k_ in 0..<4 {
                let k = Double(k_)
                line(foot + sn(t * 1.4 + i + k * 0.7) * k * 0.7, 24 - k * (2 + rnd(i) * 1.4), foot + sn(t * 1.4 + i + (k + 1) * 0.7) * (k + 1) * 0.7, 24 - (k + 1) * (2 + rnd(i) * 1.4), pick(2), 0.4 + i * 0.05, 1.6)
            }
        }
        for i_ in 0..<6 {
            let i = Double(i_)
            let b = mod(t * 0.3 + i * 0.17, 1)
            oval(w * (0.1 + i * 0.16) + sn(t + i * 2) * 2, 25 - b * 26, 0.8 + mod(i, 3) * 0.5, 0.8 + mod(i, 3) * 0.5, hue(0.5 + i * 0.09), 0.55 * (1 - b))
        }
        if mode > 2.5 {
            for i_ in 0..<20 {
                let i = Double(i_)
                let u = 19 - i
                let at = -8 + q * (w + 66) - u * 2.5
                let ex = d > 0 ? at : w - at
                let r = u < 0.5 ? 3 : 2.7 - u * 0.1
                oval(ex, 12 + sn(t * 4 - u * 0.42) * 4.6, r, r, hue(u * 0.05 + t * 0.12), 1)
            }
            let front = -8 + q * (w + 66)
            let fx = d > 0 ? front : w - front
            oval(fx + d * 0.9, 11.2 + sn(t * 4) * 4.6, 0.8, 0.8, BLACK, 1)
        } else {
            let many = mode > 0.5 && mode < 1.5 ? 1.0 : 0.0
            for i_ in 0..<5 {
                let i = Double(i_)
                if i < 0.5 || many > 0.5 {
                    let z = many > 0.5 ? 0.5 + rnd(i + 3) * 0.16 : 0.95
                    let front = -14 + q * (w + 78) - i * 11
                    let x = d > 0 ? front : w - front
                    let y = many > 0.5 ? 12 + sn(i * 2.4) * 6 + sn(t * 2 + i) * 1.6 : 12 + sn(t * 1.7) * 3.4
                    let s = sn(t * 10 + i) * 2.4 * z
                    let fat = mode > 1.5 ? 1 + 0.42 * mx(0, sn(t * 1.5)) : 1.0
                    let tone = n * 2 + i
                    poly(pick(tone + 1), 0.95, x - d * 6 * z, y, x - d * 12.4 * z, y - 4.6 * z + s, x - d * 10.2 * z, y + s * 0.5, x - d * 12.4 * z, y + 4.6 * z + s)
                    poly(pick(tone + 1), 0.95, x - d * 3 * z, y - 3.4 * z * fat, x + d * 0.6 * z, y - 7 * z * fat, x + d * 3 * z, y - 3 * z * fat)
                    if mode > 1.5 {
                        for k_ in 0..<10 {
                            let k = Double(k_)
                            let a = k * 0.628
                            line(x + cs(a) * 6 * fat, y + sn(a) * 4 * fat, x + cs(a) * 8.6 * fat, y + sn(a) * 6.2 * fat, pick(tone + 1), fat - 0.75, 1)
                        }
                    }
                    oval(x, y, 7.4 * z * (0.7 + fat * 0.3), 4.5 * z * fat, pick(tone), 1)
                    if mode < 0.5 {
                        line(x + d * 1.4, y - 3.9, x + d * 1.4, y + 3.9, WHITE, 0.95, 1.8)
                        line(x - d * 3, y - 3.5, x - d * 3, y + 3.5, WHITE, 0.95, 1.5)
                    }
                    oval(x + d * 4.3 * z, y - 0.9 * z, 1.5 * z, 1.5 * z, WHITE, 1)
                    oval(x + d * 4.6 * z, y - 0.9 * z, 0.8 * z, 0.8 * z, BLACK, 1)
                }
            }
        }
    }

    private func pong(_ w: Double, _ t: Double) {
        let mode = mod(V, 3)
        for i_ in 0..<4 {
            let i = Double(i_)
            box(w / 2 - 0.5, 2 + i * 6, 1, 3, 0.5, hue(i * 0.2 + t * 0.08), mode < 1.5 ? 0.45 * E : 0)
        }
        if mode > 1.5 {
            for r_ in 0..<2 {
                let r = Double(r_)
                for i_ in 0..<9 {
                    let i = Double(i_)
                    let bw = (w - 8) / 9
                    let bx = 9 + saw(t * 0.53) * (w - 18)
                    let near = mx(0, 1 - ab(bx - (4 + (i + 0.5) * bw)) / 9) * mx(0, 1 - ab(saw(t * 0.94) * 2.5 - r * 0.2))
                    box(4 + i * bw + 0.6, 1.6 + r * 3.6, bw - 1.2, 2.7, 1, hue(i / 9 + r * 0.12), E * (0.6 + 0.4 * near))
                    oval(4 + (i + 0.5) * bw, 3 + r * 3.6, 7 * near, 4 * near, hue(i / 9 + r * 0.12), E * 0.35 * near)
                }
            }
            let px = 9 + saw(t * 0.53) * (w - 18)
            box(px - 7, 21, 14, 2.2, 1.1, pick(fl(t * 0.47)), E)
            for k_ in 0..<7 {
                let k = Double(k_)
                let q = t - (6 - k) * 0.03
                oval(9 + saw(q * 0.53) * (w - 18), 10.5 + saw(q * 0.94) * 8.4, 1 + k * 0.18, 1 + k * 0.18, hue(q * 0.4), E * (k < 5.5 ? 0.1 + k * 0.07 : 1))
            }
        } else {
            let sp = mode < 0.5 ? 0.62 : 0.5
            let ax = saw(t * sp)
            let ay = 4 + saw(t * 0.87 + 0.3) * 16
            let bx = saw(t * sp + 1)
            let by = 4 + saw(t * 0.71 + 0.9) * 16
            let two = mode > 0.5 ? 1.0 : 0.0
            let ly = two > 0.5 && bx < ax ? by : ay
            let ry = two > 0.5 && bx > ax ? by : ay
            let ln = mn(1, mx(0, 1 - mn(ax, two > 0.5 ? bx : ax)) * 1.3)
            let rn = mn(1, mx(ax, two > 0.5 ? bx : ax) * 1.3)
            let py = mx(6, mn(18, 12 + (ly - 12) * ln))
            let qy = mx(6, mn(18, 12 + (ry - 12) * rn))
            box(4.2, py - 4.8, 2.8, 9.6, 1.4, pick(fl((t * sp + 1) / 2) + 1), E)
            box(w - 7, qy - 4.8, 2.8, 9.6, 1.4, pick(fl(t * sp / 2) + 3), E)
            for b_ in 0..<2 {
                let b = Double(b_)
                if b < 0.5 || two > 0.5 {
                    for k_ in 0..<9 {
                        let k = Double(k_)
                        let q = t - (8 - k) * 0.032
                        let r = 0.8 + k * 0.18
                        oval(10 + saw(q * sp + b) * (w - 20), 4 + saw(q * (b < 0.5 ? 0.87 : 0.71) + (b < 0.5 ? 0.3 : 0.9)) * 16, r, r, hue(q * 0.35 + b * 0.45), E * (k < 7.5 ? 0.06 + k * 0.05 : 1))
                    }
                }
            }
            let hit = mx(0, 1 - mn(ax, 1 - ax) * 9)
            for k_ in 0..<6 {
                let k = Double(k_)
                let a = k * 1.047
                let hx = ax < 0.5 ? 9.0 : w - 9
                oval(hx + cs(a) * 7 * (1 - hit), ay + sn(a) * 7 * (1 - hit), 0.8, 0.8, hue(k / 6), E * hit)
            }
        }
    }

    private func ombak(_ w: Double, _ t: Double) {
        let mode = mod(V, 4)
        if mode < 0.5 {
            for k_ in 0..<3 {
                let k = Double(k_)
                let z = 2 - k
                for i_ in 0..<26 {
                    let i = Double(i_)
                    let u = i / 26
                    let v = (i + 1) / 26
                    let sw = (6.8 - z * 1.2) * (0.65 + 0.35 * sn(t * 0.8 + z))
                    line(6 + u * (w - 12), 12 + sn(u * 3.1416) * sw * sn(u * (7 + z * 2) - t * (2.6 - z * 0.5) + z), 6 + v * (w - 12), 12 + sn(v * 3.1416) * sw * sn(v * (7 + z * 2) - t * (2.6 - z * 0.5) + z), hue(u * 0.6 + t * 0.08 + z * 0.14), E * (1 - z * 0.3), 1.9 - z * 0.25)
                }
            }
        } else {
            if mode < 1.5 {
                for i_ in 0..<15 {
                    let i = Double(i_)
                    let u = (i + 0.5) / 15
                    let h = 2 + 8.5 * ab(sn(t * (1.7 + rnd(i) * 1.9) + i * 1.3)) * (0.45 + 0.55 * sn(u * 3.1416))
                    box(6 + u * (w - 12) - 1.5, 12 - h, 3, h * 2, 1.5, hue(u * 0.85 + t * 0.06), E)
                }
            } else {
                if mode < 2.5 {
                    for i_ in 0..<13 {
                        let i = Double(i_)
                        let x = 8 + i / 12 * (w - 16)
                        let a = t * 2 + i * 0.55
                        line(x, 12 + sn(a) * 7.6, x, 12 - sn(a) * 7.6, WHITE, 0.2 * E, 1)
                        let dep = cs(a) * 0.6
                        oval(x, 12 + sn(a) * 7.6, 1.8 + dep, 1.8 + dep, hue(0.92 + i * 0.016), E * (0.7 + dep * 0.5))
                        oval(x, 12 - sn(a) * 7.6, 1.8 - dep, 1.8 - dep, hue(0.5 + i * 0.016), E * (0.7 - dep * 0.5))
                    }
                } else {
                    for r_ in 0..<3 {
                        let r = Double(r_)
                        for i_ in 0..<13 {
                            let i = Double(i_)
                            let far = ab(i - 6) + ab(r - 1)
                            let p = 0.5 + 0.5 * sn(far * 0.8 - t * 4)
                            oval(8 + i / 12 * (w - 16), 5 + r * 7, 0.7 + p * 1.9, 0.7 + p * 1.9, hue(far * 0.09 - t * 0.12), E * (0.3 + 0.7 * p))
                        }
                    }
                }
            }
        }
    }

    private func meteor(_ w: Double, _ t: Double) {
        let mode = mod(V, 3)
        for i_ in 0..<16 {
            let i = Double(i_)
            let s = 0.6 + mod(i, 3) * 0.3
            oval(2 + rnd(i) * (w - 4), 2 + rnd(i + 40) * 20, s, s, pick(i), 0.25 + 0.65 * ab(sn(t * (0.6 + mod(i, 5) * 0.22) + i)))
        }
        if mode < 0.5 {
            let c = mod(t, 2.5)
            let id = fl(t / 2.5)
            if c < 1 {
                let x = rnd(id) * w * 0.4 + c * w * 0.62
                for k_ in 0..<12 {
                    let k = Double(k_)
                    line(x - (12 - k) * 2.3, 1 + c * 20 - (12 - k) * 0.62, x - (11 - k) * 2.3, 1 + c * 20 - (11 - k) * 0.62, hue(id * 0.27 + k * 0.028), E * sn(c * 3.1416) * k / 11, 0.6 + k * 0.13)
                }
                oval(x, 1 + c * 20, 4.4, 4.4, hue(id * 0.27 + 0.31), 0.25 * E * sn(c * 3.1416))
                oval(x, 1 + c * 20, 1.9, 1.9, WHITE, E * sn(c * 3.1416))
            }
        } else {
            if mode < 1.5 {
                for i_ in 0..<7 {
                    let i = Double(i_)
                    let p = t * (0.55 + rnd(i + 70) * 0.4) + rnd(i + 80)
                    let c = mod(p, 1)
                    let x = rnd(i * 7 + fl(p)) * (w + 10) - 14 + c * 26
                    let y = -4 + c * 32
                    for k_ in 0..<4 {
                        let k = Double(k_)
                        line(x - k * 2, y - k * 2.5, x - (k + 1) * 2, y - (k + 1) * 2.5, hue(i / 7 + fl(p) * 0.13), E * (0.95 - k * 0.24), 1.7 - k * 0.3)
                    }
                }
            } else {
                for i_ in 0..<30 {
                    let i = Double(i_)
                    let u = i / 29
                    let low = 15 + sn(u * 6 + t * 0.7) * 3.5 + sn(u * 13 - t) * 1.6
                    let high = 7 + 4 * sn(u * 4 - t * 0.5) + rnd(i) * 2
                    let x = 3 + u * (w - 6)
                    line(x, low, x, low - high * 0.5, hue(0.16 + 0.14 * sn(u * 3 + t * 0.4)), 0.75 * E, w / 34)
                    line(x, low - high * 0.5, x, low - high, hue(0.36 + 0.07 * sn(u * 3 + t * 0.4)), 0.42 * E, w / 34)
                }
            }
        }
    }

    private func orbit(_ w: Double, _ t: Double) {
        let mode = mod(V, 3)
        let fit = mn(1, w / 90)
        let cx = w / 2
        if mode < 0.5 {
            for f_ in 0..<2 {
                let f = Double(f_)
                if f > 0.5 {
                    oval(cx, 12, 7.6 + sn(t * 2) * 0.7, 7.6 + sn(t * 2) * 0.7, ORANGE, 0.28 * E)
                    oval(cx, 12, 5, 5, YELLOW, E)
                }
                for k_ in 0..<3 {
                    let k = Double(k_)
                    let rx = (14 + k * 12) * fit
                    let ry = 4 + k * 2.5
                    for i_ in 0..<16 {
                        let i = Double(i_)
                        let a = 3.1416 * (i / 16) + (f < 0.5 ? 3.1416 : 0)
                        let b = 3.1416 * ((i + 1) / 16) + (f < 0.5 ? 3.1416 : 0)
                        line(cx + cs(a) * rx, 12 + sn(a) * ry, cx + cs(b) * rx, 12 + sn(b) * ry, pick(k * 2 + 1), 0.28 * E, 0.8)
                    }
                    let g = t * (2.1 - k * 0.55) + k * 2
                    let z = sn(g)
                    if (z >= 0 ? 1.0 : 0.0) == f {
                        let r = 1.7 + k * 0.45 + z * 0.5
                        let x = cx + cs(g) * rx
                        let y = 12 + z * ry
                        oval(x, y, r, r, pick(k * 2 + 1), E)
                        if k > 1.5 {
                            line(x - 4.4, y + 1.1, x + 4.4, y - 1.1, YELLOW, 0.9 * E, 0.9)
                        }
                    }
                }
            }
        } else {
            if mode < 1.5 {
                for k_ in 0..<3 {
                    let k = Double(k_)
                    let tilt = (k - 1) * 0.62
                    for i_ in 0..<24 {
                        let i = Double(i_)
                        let a = i / 24 * 6.2832
                        let b = (i + 1) / 24 * 6.2832
                        line(cx + cs(a) * 26 * fit, 12 + sn(a) * 4 * cs(tilt) + cs(a) * 7 * sn(tilt), cx + cs(b) * 26 * fit, 12 + sn(b) * 4 * cs(tilt) + cs(b) * 7 * sn(tilt), hue(k / 3 + t * 0.05), 0.4 * E, 1)
                    }
                    for i_ in 0..<5 {
                        let i = Double(i_)
                        let a = t * (2.6 + k * 0.4) + k * 2.1 - (4 - i) * 0.1
                        oval(cx + cs(a) * 26 * fit, 12 + sn(a) * 4 * cs(tilt) + cs(a) * 7 * sn(tilt), 0.8 + i * 0.32, 0.8 + i * 0.32, hue(k / 3 + t * 0.05), E * (i < 3.5 ? 0.15 + i * 0.1 : 1))
                    }
                }
                for i_ in 0..<5 {
                    let i = Double(i_)
                    let a = i * 1.2566 + t * 0.8
                    oval(cx + cs(a) * 1.7, 12 + sn(a) * 1.7, 1.8, 1.8, mod(i, 2) < 0.5 ? PINK : YELLOW, E)
                }
            } else {
                for i_ in 0..<54 {
                    let i = Double(i_)
                    let u = i / 54
                    let r = 3 + u * 31
                    let a = u * 5.6 + mod(i, 2) * 3.1416 + t * (1.5 - u * 0.8)
                    let s = 0.7 + rnd(i) * 0.9
                    oval(cx + cs(a) * r * fit, 12 + sn(a) * r * 0.31, s, s, hue(0.95 - u * 0.5 + t * 0.03), E * (1 - u * 0.4) * (0.65 + 0.35 * sn(t * 3 + i)))
                }
                oval(cx, 12, 5, 3.4, PINK, 0.35 * E)
                oval(cx, 12, 2.7, 2.2, WHITE, 0.95 * E)
            }
        }
    }

    private func kunang(_ w: Double, _ t: Double) {
        let mode = mod(V, 3)
        if mode < 0.5 {
            for i_ in 0..<10 {
                let i = Double(i_)
                let x = w / 2 + sn(t * (0.27 + i * 0.031) + i * 1.9) * (w / 2 - 8)
                let y = 12 + sn(t * (0.5 + i * 0.06) + i * 2.6) * 7.5
                let f = mx(0, sn(t * (1.1 + i * 0.13) + i * 1.3))
                oval(x, y, 5, 5, hue(i / 10 + t * 0.03), 0.3 * f * E)
                oval(x, y, 1.4, 1.4, hue(i / 10 + t * 0.03), E * (0.35 + 0.65 * f))
            }
        } else {
            if mode < 1.5 {
                for i_ in 0..<26 {
                    let i = Double(i_)
                    let a = t * 1.2 - (25 - i) * 0.105
                    let r = 0.5 + i * 0.065
                    oval(w / 2 + sn(a) * mn(34, w / 2 - 8), 12 + sn(a * 2) * 7.4, r, r, hue(i / 26 + t * 0.06), E * (0.15 + i * 0.033))
                }
                let h = t * 1.2
                oval(w / 2 + sn(h) * mn(34, w / 2 - 8), 12 + sn(h * 2) * 7.4, 5, 5, WHITE, 0.2 * E)
            } else {
                for i_ in 0..<11 {
                    let i = Double(i_)
                    let x = 4 + i / 10 * (w - 8)
                    let h = 3.4 + rnd(i) * 3.4
                    line(x, 24, x + sn(t * 1.3 + i) * 1.3, 24 - h, pick(1), 0.75 * E, 1.2)
                    if mod(i, 2) > 0.5 {
                        oval(x + sn(t * 1.3 + i) * 1.3, 24 - h, 1.7, 1.7, pick(i), E)
                        oval(x + sn(t * 1.3 + i) * 1.3, 24 - h, 0.7, 0.7, YELLOW, E)
                    }
                }
                for i_ in 0..<3 {
                    let i = Double(i_)
                    let x = w / 2 + sn(t * (0.5 + i * 0.13) + i * 2.2) * (w / 2 - 12)
                    let y = 9 + sn(t * (1.3 + i * 0.2) + i) * 4
                    let f = 0.7 + 2.7 * ab(sn(t * 8 + i * 1.4))
                    oval(x - f * 0.85, y - 1.3, f, 2.6, pick(i * 2), E)
                    oval(x + f * 0.85, y - 1.3, f, 2.6, pick(i * 2), E)
                    oval(x - f * 0.6, y + 1.7, f * 0.7, 1.7, pick(i * 2 + 1), E)
                    oval(x + f * 0.6, y + 1.7, f * 0.7, 1.7, pick(i * 2 + 1), E)
                    line(x, y - 2.6, x, y + 2.8, INK, E, 1)
                }
            }
        }
    }

    private func detak(_ w: Double, _ t: Double) {
        let mode = mod(V, 3)
        if mode < 0.5 {
            let head = mod(t * 0.42, 1.15)
            for i_ in 0..<56 {
                let i = Double(i_)
                let u = i / 56
                let v = (i + 1) / 56
                let age = mod(head - v, 1.15)
                line(6 + u * (w - 12), pulse(u), 6 + v * (w - 12), pulse(v), hue(u * 0.8 + t * 0.05), E * mx(0, 1 - age / 0.85), 1.8)
            }
            if head <= 1 {
                oval(6 + head * (w - 12), pulse(head), 4.6, 4.6, hue(head * 0.8 + t * 0.05), 0.35 * E)
                oval(6 + head * (w - 12), pulse(head), 2, 2, WHITE, E)
            }
        } else {
            let b = mod(t * 1.1, 1)
            let hit = b < 0.16 ? sn(b / 0.16 * 3.1416) : (b > 0.24 && b < 0.4 ? 0.55 * sn((b - 0.24) / 0.16 * 3.1416) : 0)
            if mode < 1.5 {
                for i_ in 0..<8 {
                    let i = Double(i_)
                    let a = i * 0.7854 + fl(t * 1.1) * 0.4
                    let r = 8 + b * 17
                    oval(w / 2 + cs(a) * r * 1.5, 12 + sn(a) * r * 0.55, 1.5 * (1 - b), 1.5 * (1 - b), hue(i / 8 + t * 0.05), E * (1 - b))
                }
                heart(w / 2, 12, 7.2 + hit * 2, hue(0.95 + 0.06 * sn(t * 0.7)), 0.28 * E)
                heart(w / 2, 12, 5.8 + hit * 1.8, hue(0.95 + 0.06 * sn(t * 0.7)), E)
                oval(w / 2 - 2.6, 9.6, 1.2, 0.9, WHITE, 0.7 * E)
            } else {
                for i_ in 0..<5 {
                    let i = Double(i_)
                    let p = mod(t * 1.1 - i * 0.16, 1)
                    let k = p < 0.4 ? sn(p / 0.4 * 3.1416) : 0
                    heart(w / 2 + (i - 2) * mn(16, w / 6), 12.5 - k * 4, 3.2 + k * 1.5, pick(i), E * (0.6 + 0.4 * k))
                }
            }
        }
    }
}
