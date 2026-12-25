// Keadaan aplikasi: notch terbuka atau tidak, timer, pengingat, dan perintah.
import AppKit
import Combine
import SwiftUI

enum Mode { case idle, compact, peek, banner, open }

struct PageInfo: Identifiable, Equatable {
    let id: String
    let title: String
    let icon: String
    let height: CGFloat
    var sub = false        // halaman yang tidak muncul sebagai tab

    static let all: [PageInfo] = [
        PageInfo(id: "home", title: "Beranda", icon: "rumah", height: 246),
        PageInfo(id: "music", title: "Musik", icon: "musik", height: 190),
        PageInfo(id: "focus", title: "Fokus", icon: "timer", height: 194),
        PageInfo(id: "tasks", title: "Tugas", icon: "tugas", height: 254),
        PageInfo(id: "prayer", title: "Salat", icon: "masjid", height: 222),
        PageInfo(id: "water", title: "Air", icon: "air", height: 190),
        PageInfo(id: "shelf", title: "Rak", icon: "rak", height: 196),
        PageInfo(id: "clip", title: "Papan klip", icon: "klip", height: 236),
        PageInfo(id: "money", title: "Keuangan", icon: "dompet", height: 240),
        PageInfo(id: "calendar", title: "Kalender", icon: "kalender", height: 266),
        PageInfo(id: "weather", title: "Cuaca", icon: "cuaca", height: 206),
        PageInfo(id: "control", title: "Kontrol", icon: "kontrol", height: 218),
        PageInfo(id: "settings", title: "Pengaturan", icon: "atur", height: 322, sub: true),
        PageInfo(id: "idle", title: "Isi saat diam", icon: "atur", height: 330, sub: true),
        PageInfo(id: "sync", title: "Sinkron", icon: "atur", height: 170, sub: true)
    ]
    static func get(_ id: String) -> PageInfo { all.first { $0.id == id } ?? all[0] }
}

struct Notice: Equatable {
    var icon: String
    var text: String
    var seconds: Double
}

struct SlotText: Equatable {
    var icon = ""
    var text = ""
    var width: CGFloat { text.isEmpty ? 0 : Fonts.width(text, 13) + (icon.isEmpty ? 0 : 22) }
}

@MainActor
final class AppModel: ObservableObject {
    static let shared = AppModel()

    @Published var data: AppData = Disk.load() { didSet { saveSoon(); SyncState.shared.touch() } }
    @Published var now = Date()
    @Published var mode: Mode = .compact
    @Published var page = "home"
    @Published var direction: CGFloat = 0
    @Published var pinned = false
    @Published var notice: Notice?
    @Published var weather: WeatherNow?
    @Published var weatherError = false
    @Published var battery: BatteryInfo?
    @Published var clips: [String] = []
    @Published var resting = false            // komputer ditinggal: animasi berhenti
    @Published var awake = false
    @Published var won = Date.distantPast      // sesi fokus selesai atau target air tercapai

    // Timer fokus
    @Published var fRunning = false
    @Published var fBreak = false
    @Published var fLeft: Double = 1500
    @Published var fTotal: Double = 1500
    private var fEnd = Date()
    private var fCustom = false

    // Ukuran notch fisik MacBook. Nol bila layarnya tidak punya notch.
    @Published var notchW: CGFloat = 0
    @Published var notchH: CGFloat = 0

    let media = MediaState()
    var onLayout: (() -> Void)?
    var onOpen: (() -> Void)?
    var onFold: (() -> Void)?

    private var queue: [Notice] = []
    private var hover = false
    private var touched = Date()
    private var lastCheck = Date()
    private var weatherAt = Date.distantPast
    private var weatherTurn = 0
    private var saveTask: Task<Void, Never>?
    private var noticeTask: Task<Void, Never>?
    private var bag = Set<AnyCancellable>()
    private var clipCount = NSPasteboard.general.changeCount
    private var activity: NSObjectProtocol?
    private let bell = NSSound(named: "Glass")

    private init() {}

    func start() {
        resetFocus(false)
        media.objectWillChange.sink { [weak self] _ in self?.objectWillChange.send() }.store(in: &bag)
        media.trackChanged = { [weak self] in
            guard let self = self, self.mode != .open else { return }
            self.say("musik", self.media.artist.isEmpty ? self.media.title : self.media.title + ", " + self.media.artist, 3.2)
        }
        media.start()
        Timer.publish(every: 1, on: .main, in: .common).autoconnect().sink { [weak self] _ in self?.second() }.store(in: &bag)
        second()
    }

    var accent: Color { Color(hex: data.accent) }
    var pages: [PageInfo] { PageInfo.all.filter { !$0.sub && !data.hidden.contains($0.id) } }
    var focusActive: Bool { fRunning || fLeft < fTotal }
    var hasNotch: Bool { notchW > 0 }

    private func saveSoon() {
        saveTask?.cancel()
        let d = data
        saveTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 300_000_000)
            if !Task.isCancelled { Disk.save(d) }
        }
    }
    func saveNow() { Disk.save(data) }

    // MARK: Ukuran

    private var openTop: CGFloat { hasNotch ? notchH : 0 }
    static let openW: CGFloat = 700
    private var wing: CGFloat {
        let s = slots
        return max(44, max(s.left.width, s.right.width) + 26)
    }
    var idleWing: CGFloat { 84 }

    var size: CGSize {
        switch mode {
        case .open:
            return CGSize(width: AppModel.openW, height: openTop + 8 + 34 + 10 + PageInfo.get(page).height + 18)
        case .banner:
            let w = min(AppModel.openW - 60, Fonts.width(notice?.text ?? "", 13) + 84)
            return hasNotch ? CGSize(width: max(notchW + 40, w), height: notchH + 36) : CGSize(width: w, height: 40)
        case .peek:
            return hasNotch ? CGSize(width: max(440, notchW + 120), height: notchH + 62) : CGSize(width: 440, height: 66)
        case .idle:
            if data.rest == "garis" { return hasNotch ? CGSize(width: notchW, height: notchH) : CGSize(width: 96, height: 5) }
            return hasNotch ? CGSize(width: notchW + idleWing * 2, height: notchH) : CGSize(width: 100, height: 26)
        case .compact:
            if hasNotch { return CGSize(width: notchW + wing * 2, height: notchH) }
            let s = slots
            let side = max(s.left.width, s.right.width), mid = s.middle.width
            if media.playing || focusActive { return CGSize(width: max(216, mid + 152), height: 28) }
            let gap: CGFloat = side == 0 ? 0 : (mid == 0 ? 22 : 36)
            return CGSize(width: max(96, 40 + mid + 2 * side + gap), height: 28)
        }
    }

    // MARK: Isi saat diam

    static let slotOptions = [Option("", "Kosong"), Option("jam", "Jam"), Option("detik", "Jam dan detik"), Option("tanggal", "Tanggal"), Option("cuaca", "Cuaca"),
                              Option("salat", "Waktu salat"), Option("sisa", "Menuju salat"), Option("baterai", "Baterai"), Option("air", "Air minum"), Option("tugas", "Tugas tersisa")]

    func slot(_ id: String) -> SlotText {
        switch id {
        case "jam": return SlotText(text: Fmt.date(now, "HH.mm"))
        case "detik": return SlotText(text: Fmt.date(now, "HH.mm.ss"))
        case "tanggal": return SlotText(text: Fmt.date(now, "EEE, d MMM"))
        case "cuaca":
            guard let w = weather else { return SlotText() }
            return SlotText(icon: WeatherNow.icon(w.code, w.day), text: "\(Int(w.temp.rounded()))°")
        case "salat":
            let n = Prayer.next(data.city)
            return SlotText(text: n.name + " " + Fmt.cityTime(n.at))
        case "sisa":
            let n = Prayer.next(data.city)
            return SlotText(text: n.name + " " + Fmt.until(n.at.timeIntervalSince(Prayer.cityNow(data.city))))
        case "baterai":
            guard let b = battery else { return SlotText() }
            return SlotText(icon: b.charging ? "petir" : "baterai", text: "\(b.percent)%")
        case "air": return SlotText(icon: "air", text: Fmt.litre(waterToday))
        case "tugas": return SlotText(icon: "tugas", text: "\(openTasks)")
        default: return SlotText()
        }
    }

    /// Pada MacBook bernotch, bagian tengah tertutup kamera, jadi isinya dipindah ke sisi yang kosong.
    var slots: (left: SlotText, middle: SlotText, right: SlotText) {
        let busy = media.playing || focusActive
        var l = busy ? SlotText() : slot(data.slotL)
        var m = slot(data.slotC)
        var r = busy ? SlotText() : slot(data.slotR)
        if hasNotch {
            if busy { return (l, SlotText(), r) }
            if !m.text.isEmpty {
                if l.text.isEmpty { l = m } else if r.text.isEmpty { r = m }
                m = SlotText()
            }
        } else if !busy && m.text.isEmpty && l.text.isEmpty != r.text.isEmpty {
            m = l.text.isEmpty ? r : l
            l = SlotText()
            r = SlotText()
        }
        return (l, m, r)
    }

    // MARK: Buka dan lipat

    func open(_ id: String? = nil) {
        var target = PageInfo.get(id ?? data.lastPage)
        if id == nil && (target.sub || data.hidden.contains(target.id)) { target = pages.first ?? PageInfo.all[0] }
        let wasOpen = mode == .open
        let from = PageInfo.all.firstIndex { $0.id == page } ?? 0, to = PageInfo.all.firstIndex { $0.id == target.id } ?? 0
        direction = !wasOpen || from == to ? 0 : (to > from ? 1 : -1)
        noticeTask?.cancel()
        withAnimation(.spring(response: 0.42, dampingFraction: 0.76)) {
            notice = nil
            page = target.id
            mode = .open
        }
        if data.lastPage != target.id { data.lastPage = target.id }
        if target.id == "weather" || target.id == "home" { loadWeather() }
        onLayout?()
        if !wasOpen { onOpen?() }
    }
    func fold() {
        guard mode == .open else { return }
        pinned = false
        touched = Date()
        evaluate(force: true)
        onFold?()
    }
    func toggle() { if mode == .open { fold() } else { open() } }
    func step(_ d: Int) {
        let l = pages
        guard !l.isEmpty else { return }
        let i = l.firstIndex { $0.id == page } ?? 0
        open(l[(i + d + l.count) % l.count].id)
    }
    /// Klik pada notch kecil membuka halaman yang paling relevan.
    func tapped() {
        if mode == .open { return }
        open(focusActive ? "focus" : (media.playing ? "music" : nil))
    }

    func setHover(_ on: Bool) {
        if on == hover { return }
        hover = on
        touched = Date()
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: on ? 40_000_000 : 250_000_000)
            self.evaluate()
        }
        if on && data.hoverOpen {
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 320_000_000)
                if self.hover && self.mode == .peek { self.open() }
            }
        }
    }

    private var eyesUntil: Date = .distantPast
    /// Kejadian yang membuat matanya bereaksi.
    func feel(_ m: EyeMood) {
        EyeBrain.shared.react(m)
        if mode != .open { evaluate() }
    }
    func finished() { feel(data.tasks.allSatisfy { $0.done } ? .cinta : .senang) }
    func spent(_ m: MoneyItem) { feel(m.amount > 0 ? .takjub : .kaget) }
    func say(_ icon: String, _ text: String, _ seconds: Double = 4.5) {
        queue.append(Notice(icon: icon, text: text, seconds: seconds))
        evaluate()
    }

    func evaluate(force: Bool = false) {
        if mode == .open && !force { return }
        if notice == nil, !queue.isEmpty {
            let n = queue.removeFirst()
            notice = n
            noticeTask?.cancel()
            noticeTask = Task { @MainActor in
                try? await Task.sleep(nanoseconds: UInt64(n.seconds * 1_000_000_000))
                if Task.isCancelled { return }
                self.notice = nil
                self.evaluate()
            }
        }
        var next: Mode = .idle
        // Ada reaksi yang menunggu: matanya ditampilkan sebentar walau notch belum waktunya diam.
        if EyeBrain.shared.waiting { eyesUntil = Date().addingTimeInterval(4) }
        let showing = data.rest == "mata" && Date() < eyesUntil
        let quiet = Date().timeIntervalSince(touched)
        let s = slots
        let filled = !(s.left.text.isEmpty && s.middle.text.isEmpty && s.right.text.isEmpty)
        if notice != nil { next = .banner }
        else if hover { next = .peek }
        else if media.playing || focusActive { next = .compact }
        else if showing { next = .idle }
        else if filled && (data.rest == "tetap" || quiet < Double(data.restSec)) { next = .compact }
        if next != mode || force {
            let opening = next == .peek || next == .banner
            withAnimation(.spring(response: opening ? 0.4 : 0.36, dampingFraction: opening ? 0.72 : 0.9)) { mode = next }
        }
        onLayout?()
    }

    // MARK: Tiap detik

    private func second() {
        now = Date()
        tickFocus()
        checkDue()
        SyncState.shared.poll(away: Away.seconds)
        UpdateState.shared.poll(open: mode == .open, away: Away.seconds)
        grabClipboard()
        let away = Away.seconds > 120
        if away != resting { resting = away }
        EyeBrain.shared.asleep = Away.seconds > 45
        let b = BatteryInfo.read()
        if b != battery {
            if let old = battery, let new = b, old.charging != new.charging { say("baterai", (new.charging ? "Mengisi daya, " : "Memakai baterai, ") + "\(new.percent)%"); feel(new.charging ? .senang : .sedih) }
            battery = b
        }
        // Bertanya ke pemutar musik cukup sesekali; perubahan lagu dikabarkan sendiri oleh aplikasinya.
        if Int(now.timeIntervalSince1970) % 5 == 0 && (media.has || mode == .open) { media.refresh() }
        if mode == .open || data.slotL == "cuaca" || data.slotC == "cuaca" || data.slotR == "cuaca" { loadWeather() }
        evaluate()
    }

    private func ding() { if data.sound { bell?.stop(); bell?.play() } }

    private func checkDue() {
        let b = Prayer.cityNow(data.city), a = b.addingTimeInterval(-now.timeIntervalSince(lastCheck))
        lastCheck = now
        if data.prayerAlert && b > a && b.timeIntervalSince(a) < 600 {
            let t = Prayer.times(b, data.city)
            for i in 0..<6 where i != 1 && t[i] > a && t[i] <= b {
                say("masjid", "Waktu " + Prayer.names[i] + " untuk " + data.city.name, 12)
                ding()
            }
        }
        for i in data.tasks.indices {
            let t = data.tasks[i]
            guard t.timed, !t.notified, !t.done, let d = t.due, d <= now else { continue }
            data.tasks[i].notified = true
            say("lonceng", t.text, 12)
            ding()
        }
    }

    // MARK: Cuaca

    func loadWeather(force: Bool = false) {
        let wait: Double = weather == nil ? 180 : 1800
        if !force && Date().timeIntervalSince(weatherAt) < wait { return }
        weatherAt = Date()
        weatherTurn += 1
        let turn = weatherTurn, city = data.city
        Task { @MainActor in
            do {
                let w = try await WeatherAPI.load(city)
                if turn != self.weatherTurn { return }
                self.weather = w
                self.weatherError = false
                if self.data.city.tz != w.utcOffset { self.data.city.tz = w.utcOffset }
            } catch {
                if turn == self.weatherTurn { self.weatherError = true }
            }
        }
    }
    func setCity(_ c: City) {
        data.city = c
        weather = nil
        weatherError = false
        loadWeather(force: true)
    }

    // MARK: Fokus

    func resetFocus(_ rest: Bool) {
        fBreak = rest
        fCustom = false
        fRunning = false
        fTotal = Double(rest ? data.breakMin : data.focusMin) * 60
        fLeft = fTotal
    }
    func startTimer(_ minutes: Int) {
        fBreak = false
        fCustom = true
        fRunning = false
        fTotal = Double(minutes) * 60
        fLeft = fTotal
        toggleFocus()
    }
    func toggleFocus() {
        if fRunning { tickFocus(); fRunning = false } else { fEnd = Date().addingTimeInterval(fLeft); fRunning = true }
    }
    private func tickFocus() {
        guard fRunning else { return }
        fLeft = max(0, fEnd.timeIntervalSince(Date()))
        if fLeft > 0 { return }
        let rest = fBreak, custom = fCustom
        if !rest && !custom { data.sessions[Fmt.key(now), default: 0] += 1 }
        resetFocus(!rest && !custom)
        if !rest && data.scene { won = Date() }
        if !rest { feel(.cinta) }
        say(rest ? "timer" : "tugas", rest ? "Istirahat selesai, siap fokus lagi?" : "Waktu habis. Saatnya istirahat sebentar", 10)
        ding()
    }

    // MARK: Catatan

    var waterToday: Int { data.water[Fmt.key(now)] ?? 0 }
    var sessionsToday: Int { data.sessions[Fmt.key(now)] ?? 0 }
    var openTasks: Int { data.tasks.filter { !$0.done }.count }
    func addWater(_ ml: Int) {
        let old = waterToday
        data.water[Fmt.key(Date())] = max(0, old + ml)
        if old < data.waterGoal && waterToday >= data.waterGoal && data.scene { won = Date() }
        if ml > 0 { feel(old < data.waterGoal && waterToday >= data.waterGoal ? .takjub : .senang) }
    }
    func addTask(_ s: String, day: Date? = nil) { let t = Parse.task(s, day: day, now: Date()); withAnimation(.spring(response: 0.35)) { data.tasks.insert(t, at: 0) }; feel(.genit) }

    private func grabClipboard() {
        let p = NSPasteboard.general
        if p.changeCount == clipCount { return }
        clipCount = p.changeCount
        guard data.clipOn else { return }
        // Pengelola kata sandi menandai salinannya dengan jenis ini. Hormati.
        let secret = ["org.nspasteboard.ConcealedType", "org.nspasteboard.TransientType", "org.nspasteboard.AutoGeneratedType"]
        let kinds = (p.types ?? []).map { $0.rawValue }
        if kinds.contains(where: { secret.contains($0) }) { return }
        guard let s = p.string(forType: .string), !s.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, s.count <= 100_000 else { return }
        clips.removeAll { $0 == s }
        clips.insert(s, at: 0)
        if clips.count > 30 { clips.removeLast() }
    }
    func copy(_ s: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(s, forType: .string)
    }

    func setAwake(_ on: Bool) {
        if let a = activity { ProcessInfo.processInfo.endActivity(a); activity = nil }
        if on { activity = ProcessInfo.processInfo.beginActivity(options: [.idleDisplaySleepDisabled, .userInitiated], reason: "Tetap nyala dari Poni") }
        awake = on
    }

    // MARK: Perintah ketik

    func command(_ raw: String) -> (ok: Bool, text: String) {
        let s = raw.trimmingCharacters(in: .whitespaces)
        if let g = Parse.match(s, #"^(?:timer|fokus)\s+(\d{1,3})(?:\s*(?:m|mnt|menit))?$"#), let n = Int(g[1]), n > 0 {
            startTimer(n)
            return (true, "Timer \(n) menit berjalan")
        }
        if let g = Parse.match(s, #"^(?:air|minum)\s+(\d{1,4})(?:\s*ml)?$"#), let n = Int(g[1]) {
            addWater(n)
            return (true, "Air tercatat, total " + Fmt.litre(waterToday))
        }
        if let g = Parse.match(s, #"^volume\s+(\d{1,3})\s*%?$"#), let n = Int(g[1]) {
            let v = min(100, n)
            Sound.setVolume(Double(v) / 100)
            return (true, "Volume \(v)%")
        }
        if Parse.match(s, #"^(putar|play|jeda|pause)$"#) != nil {
            if !media.has { return (false, "Tidak ada lagu di Music atau Spotify") }
            media.command("play")
            return (true, "Oke")
        }
        if let g = Parse.match(s, #"^cari\s+(.+)$"#) {
            var u = URLComponents(string: "https://www.google.com/search")!
            u.queryItems = [URLQueryItem(name: "q", value: g[1])]
            if let link = u.url { NSWorkspace.shared.open(link) }
            return (true, "Dibuka di browser")
        }
        if let g = Parse.match(s, #"^buka\s+(.+)$"#) {
            let ok = Shell.run("/usr/bin/open", ["-a", g[1]], wait: true) == 0
            return (ok, ok ? "Membuka " + g[1] : "Aplikasi \"" + g[1] + "\" tidak ditemukan")
        }
        if let g = Parse.match(s, #"^([\d\s+\-*/().,]+)=$"#) {
            guard let v = Parse.calc(g[1]) else { return (false, "Hitungan tidak valid") }
            return (true, s + " " + Fmt.num(v))
        }
        if let g = Parse.match(s, #"^tugas\s+(.+)$"#) { return addTaskReply(g[1]) }
        let forced = Parse.match(s, #"^catat\s+(.+)$"#)
        if forced != nil || Parse.match(s, #"\d\s*(rb|ribu|jt|juta)\b"#) != nil {
            guard let m = Parse.money(forced?[1] ?? s, now: Date()) else { return (false, "Nominalnya belum terbaca. Contoh: catat kopi 15rb") }
            data.money.append(m)
            spent(m)
            return (true, "Tercatat: " + m.text + " " + Fmt.rp(m.amount))
        }
        return addTaskReply(s)
    }
    private func addTaskReply(_ s: String) -> (ok: Bool, text: String) {
        addTask(s)
        let t = data.tasks[0]
        let when = t.timed ? " (" + Fmt.due(t) + ")" : ""
        return (true, "Tugas ditambahkan: " + t.text + when)
    }

    var mood: Mood {
        switch page {
        case "home", "prayer": return Mood.sky(data.city)
        case "weather": return Mood.air(weather)
        case "music": return Mood.album(media.has ? media.tint : nil)
        case "focus": return Mood("33150F", "963A22", "B8702E")
        case "tasks": return Mood("0D2E2A", "1F6A58", "4D8A4C")
        case "water": return Mood("0A2B47", "155F96", "1E8C9C")
        case "shelf": return Mood("2C2115", "7A5528", "8E4B33")
        case "clip": return Mood("1C1D4A", "4247A4", "7650AE")
        case "money": return Mood("10301F", "24714A", "8A8433")
        case "calendar": return Mood("351420", "96344A", "B0623F")
        case "control": return Mood("1A2338", "3B5688", "5C5896")
        default: return Mood("201E38", "4B4584", "7A4A74")
        }
    }
}
