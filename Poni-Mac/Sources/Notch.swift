// Jendela notch, isi tiap keadaan, dan titik masuk aplikasi.
import AppKit
import Combine
import SwiftUI
import UniformTypeIdentifiers

/// Jendela bening yang boleh berada di atas bilah menu dan menerima ketikan tanpa mengaktifkan aplikasinya.
final class NotchPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
}

@MainActor
struct RootView: View {
    @ObservedObject var model: AppModel
    @State private var dropping = false
    @State private var pointer: CGPoint?
    @State private var flash = Date.distantPast
    @State private var opened = Date.distantPast

    var body: some View {
        let s = model.size
        ZStack(alignment: .top) {
            Color.black
            if model.mode == .open && model.data.scene {
                SkyView(mood: model.mood, moving: !model.resting).transition(.opacity)
            }
            if model.data.scene {
                LightView(mode: model.mode, tint: model.mode == .open ? model.mood.right : RGB(model.data.accent), pointer: pointer, flash: flash, opened: opened, resting: model.resting)
                    .padding(.horizontal, 11)
            }
            content
        }
        .onContinuousHover { phase in
            if case .active(let p) = phase { pointer = CGPoint(x: p.x - 11, y: p.y) } else { pointer = nil }
        }
        .onChange(of: model.mode) { m in
            if m == .banner { flash = Date() }
            if m == .open { opened = Date() }
        }
        .frame(width: s.width + 22, height: s.height)
        .clipShape(NotchShape())
        .contentShape(NotchShape())
        .shadow(color: .black.opacity(model.mode == .open ? 0.45 : 0), radius: 18, y: 6)
        .animation(.spring(response: 0.42, dampingFraction: 0.76), value: s)
        .onTapGesture { model.tapped() }
        .contextMenu {
            Button("Buka Poni") { model.open() }
            Button("Pengaturan") { model.open("settings") }
            Divider()
            Button("Keluar") { NSApp.terminate(nil) }
        }
        .onDrop(of: [UTType.fileURL], isTargeted: $dropping) { providers in accept(providers) }
        .onChange(of: dropping) { on in if on && model.page != "shelf" || on && model.mode != .open { model.open("shelf") } }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .overlay(PartyView(start: model.won, origin: CGPoint(x: 400, y: model.mode == .open ? s.height * 0.55 : max(40, s.height)), width: Double(s.width), accent: model.accent))
        .environment(\.colorScheme, .dark)
    }

    @ViewBuilder private var content: some View {
        switch model.mode {
        case .open: OpenView(model: model).transition(.opacity)
        case .banner: BannerView(model: model).transition(.opacity)
        case .peek: PeekView(model: model).transition(.opacity)
        case .compact: CompactView(model: model).transition(.opacity)
        case .idle: RestView(model: model).transition(.opacity)
        }
    }

    private func accept(_ providers: [NSItemProvider]) -> Bool {
        for p in providers {
            _ = p.loadObject(ofClass: URL.self) { url, _ in
                guard let path = url?.path else { return }
                DispatchQueue.main.async {
                    let m = AppModel.shared
                    if !m.data.shelf.contains(path) { withAnimation { m.data.shelf.append(path) } }
                }
            }
        }
        return true
    }
}

// MARK: - Keadaan kecil

@MainActor
struct SlotLabel: View {
    let slot: SlotText
    let accent: Color
    var body: some View {
        HStack(spacing: 5) {
            if !slot.icon.isEmpty { Icon(name: slot.icon, size: 16, color: accent) }
            Text(slot.text).txt(13, 600)
        }
        .fixedSize()
    }
}

@MainActor
struct EqualizerView: View {
    let color: Color
    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 15)) { tl in
            let t = tl.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 10_000) * 5.4
            let c = color
            Canvas { g, size in
                for i in 0..<4 {
                    let n = Double(i)
                    let h = 5 + 10 * abs(sin(t * (1 + n * 0.23) + n * 1.7))
                    let r = CGRect(x: n * 5.2, y: (Double(size.height) - h) / 2, width: 3, height: h)
                    g.fill(Path(roundedRect: r, cornerRadius: 1.5), with: .color(c))
                }
            }
        }
        .frame(width: 20, height: 16)
    }
}

@MainActor
struct CoverView: View {
    let image: NSImage?
    let size: CGFloat
    let radius: CGFloat
    var body: some View {
        ZStack {
            Color.card
            if let i = image { Image(nsImage: i).resizable().aspectRatio(contentMode: .fill) } else { Icon(name: "musik", size: size * 0.45, color: .mute) }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
    }
}

@MainActor
struct CompactView: View {
    @ObservedObject var model: AppModel
    var body: some View {
        let s = model.slots
        ZStack {
            HStack {
                if model.focusActive {
                    ZStack {
                        Circle().stroke(Color.cardHi, lineWidth: 3)
                        Circle().trim(from: 0, to: CGFloat(model.fLeft / max(1, model.fTotal))).stroke(model.accent, style: StrokeStyle(lineWidth: 3, lineCap: .round)).rotationEffect(.degrees(-90))
                    }
                    .frame(width: 15, height: 15)
                } else if model.media.playing { CoverView(image: model.media.art, size: 20, radius: 5) }
                else if !s.left.text.isEmpty { SlotLabel(slot: s.left, accent: model.accent) }
                Spacer(minLength: 0)
                if model.focusActive { Text(Fmt.clock(model.fLeft)).txt(12.5, 600, model.accent) }
                else if model.media.playing { EqualizerView(color: model.media.tint ?? model.accent) }
                else if !s.right.text.isEmpty { SlotLabel(slot: s.right, accent: model.accent) }
            }
            if !s.middle.text.isEmpty { SlotLabel(slot: s.middle, accent: model.accent) }
        }
        .padding(.horizontal, 14)
        .frame(width: model.size.width, height: model.size.height)
    }
}

@MainActor
struct RestView: View {
    @ObservedObject var model: AppModel
    var body: some View {
        if model.data.rest == "garis" { Color.clear }
        else if model.hasNotch {
            // Kamera ada di tengah: jam di kiri, penghuninya di kanan.
            HStack(spacing: 0) {
                Text(Fmt.date(model.now, "HH.mm")).txt(13, 600, .mute).frame(width: model.idleWing)
                Spacer(minLength: 0)
                EyesView(paused: model.resting).frame(width: model.idleWing).clipped()
            }
            .frame(width: model.size.width, height: model.size.height)
        } else {
            EyesView(paused: model.resting).frame(width: model.size.width, height: model.size.height)
        }
    }
}

@MainActor
struct PeekView: View {
    @ObservedObject var model: AppModel
    var body: some View {
        let m = model.media
        let next = Prayer.next(model.data.city)
        var title = next.name + " " + Fmt.cityTime(next.at)
        var sub = Fmt.until(next.at.timeIntervalSince(Prayer.cityNow(model.data.city))) + " lagi, " + model.data.city.name
        if model.focusActive {
            title = (model.fBreak ? "Istirahat " : "Fokus ") + Fmt.clock(model.fLeft)
            sub = model.fRunning ? "Selesai pukul " + Fmt.date(model.now.addingTimeInterval(model.fLeft), "HH.mm") : "Dijeda"
        } else if m.has {
            title = m.title
            sub = m.artist
        }
        return HStack(spacing: 16) {
            Text(Fmt.date(model.now, "HH.mm")).txt(32, 300).fixedSize()
            VStack(alignment: .leading, spacing: 1) { Text(title).txt(13, 600); Text(sub).txt(12, 400, .mute) }
            Spacer(minLength: 0)
            if m.has && !model.focusActive { MediaButtons(media: m, size: 13, gap: 4) } else { EyesView(paused: model.resting, zoom: 1.35) }
        }
        .padding(.horizontal, 20)
        .padding(.top, model.notchH)
        .frame(width: model.size.width, height: model.size.height)
    }
}

@MainActor
struct BannerView: View {
    @ObservedObject var model: AppModel
    @State private var swing = false
    var body: some View {
        HStack(spacing: 10) {
            Icon(name: model.notice?.icon ?? "", size: 19, color: model.accent)
                .rotationEffect(.degrees(swing ? 0 : 24), anchor: .top)
                .scaleEffect(swing ? 1 : 0.6)
                .animation(.spring(response: 0.3, dampingFraction: 0.28).delay(0.15), value: swing)
            Text(model.notice?.text ?? "").txt(13, 600)
        }
        .padding(.horizontal, 20)
        .padding(.top, model.notchH)
        .frame(width: model.size.width, height: model.size.height)
        .onAppear { swing = true }
        .id(model.notice?.text ?? "")
    }
}

@MainActor
struct MediaButtons: View {
    @ObservedObject var media: MediaState
    let size: CGFloat
    let gap: CGFloat
    var prev = true
    var body: some View {
        HStack(spacing: gap) {
            if prev { button("backward.fill", "Lagu sebelumnya", size, "prev") }
            button(media.playing ? "pause.fill" : "play.fill", "Putar atau jeda", size * 1.25, "play")
            button("forward.fill", "Lagu berikutnya", size, "next")
        }
    }
    private func button(_ symbol: String, _ label: String, _ s: CGFloat, _ what: String) -> some View {
        Button(action: { media.command(what) }) {
            Image(systemName: symbol).font(.system(size: s)).foregroundColor(.ink).frame(width: s * 2.2, height: s * 2.2)
        }
        .buttonStyle(SoftButton(radius: 99))
        .help(label)
        .accessibilityLabel(label)
    }
}

// MARK: - Terbuka

@MainActor
struct OpenView: View {
    @ObservedObject var model: AppModel
    var body: some View {
        let p = PageInfo.get(model.page)
        VStack(spacing: 10) {
            tabs.frame(height: 34)
            PageView(model: model, id: model.page)
                .frame(width: AppModel.openW - 56, height: p.height, alignment: .top)
                .id(model.page)
                .transition(.asymmetric(insertion: AnyTransition.offset(x: 26 * model.direction, y: model.direction == 0 ? 12 : 0).combined(with: .opacity), removal: .opacity))
        }
        .padding(.top, 8 + model.notchH)
        .frame(width: AppModel.openW, height: model.size.height, alignment: .top)
    }

    private var tabs: some View {
        let tint = model.data.scene ? model.mood.right.mix(.white, 0.22).color() : Color.cardHi
        return HStack(spacing: 0) {
            ForEach(Array(model.pages.enumerated()), id: \.element.id) { i, p in
                if i > 0 { Spacer(minLength: 0).frame(maxWidth: 20) }
                tab(p, tint)
            }
            Spacer(minLength: 0)
            if model.page != "home" { Text(Fmt.date(model.now, "HH.mm")).txt(13, 600).padding(.leading, 10).padding(.trailing, 6).fixedSize() }
            iconButton(model.pinned ? "pin2" : "pin", model.pinned ? "Lepas sematan" : "Sematkan: tetap terbuka", model.pinned ? model.accent : .mute) { model.pinned.toggle() }
            iconButton("atur", "Pengaturan", .mute) { model.open("settings") }
        }
        .padding(.horizontal, 20)
    }
    private func tab(_ p: PageInfo, _ tint: Color) -> some View {
        let on = p.id == model.page
        return Button(action: { model.open(p.id) }) {
            HStack(spacing: 7) {
                Icon(name: p.icon, size: 19, color: on ? .ink : .mute, tint: on ? tint : nil)
                if on { Text(p.title).txt(13, 600).fixedSize().transition(.opacity) }
            }
            .padding(.horizontal, 7)
            .frame(height: 32)
        }
        .buttonStyle(SoftButton())
        .help(p.title)
        .accessibilityLabel(p.title)
    }
    private func iconButton(_ icon: String, _ label: String, _ color: Color, _ act: @escaping () -> Void) -> some View {
        Button(action: act) { Icon(name: icon, size: 18, color: color).frame(width: 32, height: 32) }
            .buttonStyle(SoftButton())
            .help(label)
            .accessibilityLabel(label)
    }
}

// MARK: - Pengendali jendela

@MainActor
final class Controller: NSObject, NSApplicationDelegate {
    private let model = AppModel.shared
    private var panel: NotchPanel!
    private var status: NSStatusItem!
    private var monitors: [Any] = []
    private var screen: NSScreen?
    private let area = CGSize(width: 800, height: 480)

    func applicationDidFinishLaunching(_ notification: Notification) {
        Fonts.register()
        panel = NotchPanel(contentRect: NSRect(origin: .zero, size: area), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        EyeBrain.shared.window = panel
        panel.level = NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue + 3)
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.isMovable = false
        panel.isReleasedWhenClosed = false
        panel.ignoresMouseEvents = true
        panel.contentView = NSHostingView(rootView: RootView(model: model))

        place()
        model.onLayout = { [weak self] in self?.track() }
        model.onOpen = { [weak self] in self?.panel.makeKeyAndOrderFront(nil) }
        model.onFold = { [weak self] in
            // Kembalikan ketikan ke aplikasi sebelumnya.
            guard let p = self?.panel, p.isKeyWindow else { return }
            p.orderOut(nil)
            p.orderFrontRegardless()
        }
        panel.orderFrontRegardless()
        makeMenu()
        watch()
        HotKey.install()
        // Memastikan macOS tahu Poni yang ini penerima alamat id.poni.notch://, jalan pulang dari halaman login Google.
        LSRegisterURL(Bundle.main.bundleURL as CFURL, true)
        model.start()
    }
    func applicationWillTerminate(_ notification: Notification) { model.saveNow() }
    /// Kembali dari halaman login Google.
    func application(_ application: NSApplication, open urls: [URL]) {
        for u in urls { SyncState.shared.back(u) }
        model.open("sync")
    }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool { model.open(); return false }

    /// Utamakan layar yang punya notch, lalu layar utama.
    @objc private func place() {
        let s = NSScreen.screens.first { $0.safeAreaInsets.top > 0 } ?? NSScreen.screens.first
        guard let s = s else { return }
        screen = s
        var w: CGFloat = 0, h: CGFloat = 0
        if s.safeAreaInsets.top > 0, let l = s.auxiliaryTopLeftArea, let r = s.auxiliaryTopRightArea {
            h = s.safeAreaInsets.top
            w = s.frame.width - l.width - r.width
        }
        if model.notchW != w { model.notchW = w }
        if model.notchH != h { model.notchH = h }
        let o = NSPoint(x: s.frame.midX - area.width / 2, y: s.frame.maxY - area.height)
        panel.setFrame(NSRect(origin: o, size: area), display: true)
    }

    /// Hanya bagian notch yang menangkap mouse. Sisanya tembus ke jendela di bawahnya.
    private func inside() -> Bool {
        guard let s = screen else { return false }
        let m = NSEvent.mouseLocation, z = model.size
        return abs(m.x - s.frame.midX) <= z.width / 2 && m.y >= s.frame.maxY - z.height - 1 && m.y <= s.frame.maxY + 1
    }
    private func track() {
        let on = inside()
        if panel.ignoresMouseEvents == on { panel.ignoresMouseEvents = !on }
        model.setHover(on)
    }

    private func watch() {
        let moves: NSEvent.EventTypeMask = [.mouseMoved, .leftMouseDragged]
        if let m = NSEvent.addGlobalMonitorForEvents(matching: moves, handler: { [weak self] _ in self?.track() }) { monitors.append(m) }
        if let m = NSEvent.addLocalMonitorForEvents(matching: moves, handler: { [weak self] e in self?.track(); return e }) { monitors.append(m) }
        if let m = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown], handler: { [weak self] _ in
            guard let self = self else { return }
            if !self.model.pinned && !self.inside() { self.model.fold() }
        }) { monitors.append(m) }
        if let m = NSEvent.addLocalMonitorForEvents(matching: .keyDown, handler: { [weak self] e in
            guard let self = self, self.model.mode == .open else { return e }
            if e.keyCode == 53 { self.model.fold(); return nil }
            if e.keyCode == 48 && e.modifierFlags.contains(.control) { self.model.step(e.modifierFlags.contains(.shift) ? -1 : 1); return nil }
            return e
        }) { monitors.append(m) }
        NotificationCenter.default.addObserver(self, selector: #selector(place), name: NSApplication.didChangeScreenParametersNotification, object: nil)
    }

    private func makeMenu() {
        status = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        let i = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            NSColor.black.setFill()
            for x in [4.0, 10.5] { NSBezierPath(roundedRect: NSRect(x: x, y: 4.5, width: 3.5, height: 9), xRadius: 1.75, yRadius: 1.75).fill() }
            return true
        }
        i.isTemplate = true
        i.accessibilityDescription = "Poni"
        status.button?.image = i
        let m = NSMenu()
        for (title, act) in [("Buka Poni", #selector(openAny)), ("Fokus", #selector(openFocus)), ("Pengaturan", #selector(openSettings))] {
            let item = NSMenuItem(title: title, action: act, keyEquivalent: "")
            item.target = self
            m.addItem(item)
        }
        m.addItem(NSMenuItem.separator())
        m.addItem(NSMenuItem(title: "Keluar", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        status.menu = m
    }
    @objc private func openAny() { model.open() }
    @objc private func openFocus() { model.open("focus") }
    @objc private func openSettings() { model.open("settings") }
}

@main
struct Main {
    @MainActor static func main() {
        let app = NSApplication.shared
        let c = Controller()
        app.delegate = c
        app.setActivationPolicy(.accessory)
        withExtendedLifetime(c) { app.run() }
    }
}
