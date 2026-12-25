// Semua halaman. Halaman baru: tambahkan di PageInfo.all (Model.swift), lalu di PageView.
import AppKit
import SwiftUI

@MainActor
struct PageView: View {
    @ObservedObject var model: AppModel
    let id: String
    var body: some View {
        switch id {
        case "music": MusicPage(model: model, media: model.media)
        case "focus": FocusPage(model: model)
        case "tasks": TasksPage(model: model)
        case "prayer": PrayerPage(model: model)
        case "water": WaterPage(model: model)
        case "shelf": ShelfPage(model: model)
        case "clip": ClipPage(model: model)
        case "money": MoneyPage(model: model)
        case "calendar": CalendarPage(model: model)
        case "weather": WeatherPage(model: model)
        case "control": ControlPage(model: model)
        case "settings": SettingsPage(model: model)
        case "idle": IdlePage(model: model)
        case "sync": SyncPage(model: model, sync: SyncState.shared)
        default: HomePage(model: model)
        }
    }
}

/// Muncul berurutan saat halaman dibuka.
struct Rise: ViewModifier {
    let order: Int
    @State private var on = false
    func body(content: Content) -> some View {
        content
            .opacity(on ? 1 : 0)
            .offset(y: on ? 0 : 10)
            .onAppear { withAnimation(.easeOut(duration: 0.4).delay(Double(min(order, 14)) * 0.028)) { on = true } }
    }
}
extension View { func rise(_ i: Int) -> some View { modifier(Rise(order: i)) } }

@MainActor
struct Blank: View {
    let text: String
    init(_ t: String) { text = t }
    var body: some View {
        Text(text).font(Fonts.font(13)).foregroundColor(.mute).multilineTextAlignment(.center).frame(maxWidth: 340).frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

@MainActor
struct BigNumber: View {
    let text: String
    let size: CGFloat
    var body: some View {
        Text(text).txt(size, 300).contentTransition(.numericText()).animation(.spring(response: 0.4, dampingFraction: 0.8), value: text).fixedSize()
    }
}

// MARK: - Beranda

@MainActor
struct HomePage: View {
    @ObservedObject var model: AppModel
    @State private var reply = ""
    var body: some View {
        let d = model.data, m = model.media, next = Prayer.next(d.city)
        let left = Fmt.until(next.at.timeIntervalSince(Prayer.cityNow(d.city)))
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 0) {
                VStack(alignment: .leading, spacing: 4) {
                    BigNumber(text: Fmt.date(model.now, "HH.mm"), size: 66).padding(.top, -12).rise(0)
                    Text(Fmt.date(model.now, "EEEE, d MMMM")).txt(14).rise(1)
                    Button(action: { model.open("weather") }) { Text(weatherLine).txt(13, 400, .mute) }.buttonStyle(.plain).rise(2)
                }
                .frame(width: 230, alignment: .leading)
                VStack(spacing: 0) {
                    HStack(spacing: 12) {
                        CoverView(image: m.art, size: 40, radius: 7)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(m.has ? m.title : "Tidak ada yang diputar").txt(13.5, 600)
                            Text(m.has ? m.artist : "Mulai lagu di Music atau Spotify").txt(12, 400, .mute)
                        }
                        Spacer(minLength: 0)
                        if m.has { MediaButtons(media: m, size: 13, gap: 2, prev: false) }
                    }
                    .padding(.horizontal, 10)
                    .padding(.bottom, 8)
                    .contentShape(Rectangle())
                    .onTapGesture { model.open("music") }
                    .rise(1)
                    Hair().padding(.horizontal, 10).padding(.bottom, 3)
                    row(next.name, Fmt.cityTime(next.at) + ", " + left + " lagi", "prayer", 2)
                    row("Fokus", focusLine, "focus", 3)
                    row("Air", waterLine, "water", 4)
                    row("Tugas", model.openTasks == 0 ? "Tidak ada" : "\(model.openTasks) tersisa", "tasks", 5)
                }
            }
            Spacer(minLength: 0)
            Field(hint: "Ketik perintah", submit: { s in
                let r = model.command(s)
                withAnimation { reply = r.text }
                return r.ok
            }).rise(6)
            Text(reply.isEmpty ? "timer 10    air 250    kopi 15rb    volume 40    buka safari" : reply).txt(11.5, 400, reply.isEmpty ? .mute : .ink).padding(.leading, 13).padding(.top, 6).rise(7)
        }
    }
    private var weatherLine: String {
        guard let w = model.weather else { return model.weatherError ? "Cuaca tidak tersedia" : "Memuat cuaca" }
        return "\(Int(w.temp.rounded()))° " + WeatherNow.text(w.code).lowercased() + " di " + model.data.city.name
    }
    private var waterLine: String {
        let done = Fmt.litre(model.waterToday).replacingOccurrences(of: " L", with: "")
        return done + " dari " + Fmt.litre(model.data.waterGoal)
    }
    private var focusLine: String {
        if model.focusActive { return Fmt.clock(model.fLeft) + (model.fBreak ? " istirahat" : " tersisa") }
        return model.sessionsToday == 0 ? "Belum mulai" : "\(model.sessionsToday) sesi"
    }
    private func row(_ label: String, _ value: String, _ page: String, _ i: Int) -> some View {
        Button(action: { model.open(page) }) {
            HStack { Text(label).txt(13, 400, .mute); Spacer(); Text(value).txt(13) }.padding(.horizontal, 10).frame(height: 29)
        }
        .buttonStyle(SoftButton())
        .rise(i)
    }
}

// MARK: - Musik

@MainActor
struct MusicPage: View {
    @ObservedObject var model: AppModel
    @ObservedObject var media: MediaState
    var body: some View {
        if media.has {
            HStack(spacing: 28) {
                CoverView(image: media.art, size: 184, radius: 12).id(media.title).transition(.scale(scale: 0.92).combined(with: .opacity)).rise(0)
                VStack(alignment: .leading, spacing: 0) {
                    Text(media.title).txt(21, 600).help(media.title).rise(1)
                    Text(media.artist).txt(14, 400, .mute).padding(.top, 2).rise(2)
                    Spacer(minLength: 0)
                    SlideBar(label: "Posisi lagu", value: media.length > 0 ? media.now / media.length : 0, thick: 4, done: { media.seek($0) }).rise(3)
                    HStack { Text(time(media.now)).txt(11.5, 400, .mute); Spacer(); Text(time(media.length)).txt(11.5, 400, .mute) }.rise(3)
                    HStack { Spacer(); MediaButtons(media: media, size: 20, gap: 14); Spacer() }.padding(.top, 4).rise(4)
                }
                .padding(.vertical, 8)
            }
            .animation(.spring(response: 0.5), value: media.title)
        } else {
            VStack(spacing: 14) {
                Icon(name: "musik", size: 34, color: .mute)
                Text("Belum ada yang diputar. Mulai lagu di aplikasi Music atau Spotify.").font(Fonts.font(13)).foregroundColor(.mute)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
    private func time(_ s: Double) -> String {
        let t = Int(max(0, s))
        return t >= 3600 ? String(format: "%d:%02d:%02d", t / 3600, t / 60 % 60, t % 60) : String(format: "%d:%02d", t / 60, t % 60)
    }
}

// MARK: - Fokus

@MainActor
struct FocusPage: View {
    @ObservedObject var model: AppModel
    @State private var sweep = 0.0
    var body: some View {
        HStack(spacing: 40) {
            ZStack {
                DialShape(value: model.fLeft / max(1, model.fTotal) * sweep, accent: model.accent)
                BigNumber(text: Fmt.clock(model.fLeft), size: 42)
            }
            .frame(width: 190, height: 190)
            VStack(alignment: .leading, spacing: 0) {
                Text(title).txt(21, 600).rise(1)
                Text(sub).txt(13.5, 400, .mute).padding(.top, 3).rise(2)
                Spacer(minLength: 0)
                HStack(spacing: 6) {
                    Button(action: { model.toggleFocus() }) { Text(model.fRunning ? "Jeda" : (model.focusActive ? "Lanjut" : "Mulai")).txt(13.5, 600, Color(hex: "0B0B0C")).frame(width: 104, height: 36) }
                        .buttonStyle(SoftButton(fill: .ink))
                    Button(action: { model.resetFocus(!model.fBreak) }) { Text("Lewati").txt(13).padding(.horizontal, 14).frame(height: 36) }.buttonStyle(SoftButton())
                    SymbolButton(symbol: "arrow.clockwise", label: "Ulangi dari awal", size: 13, color: .ink) { model.resetFocus(model.fBreak) }
                }
                .rise(3)
                HStack(spacing: 2) {
                    Text("Menit").txt(12.5, 400, .mute).padding(.trailing, 6)
                    ForEach([5, 10, 15, 45, 60], id: \.self) { n in Choice(title: "\(n)", on: false) { model.startTimer(n) } }
                }
                .padding(.top, 14)
                .rise(4)
            }
            .padding(.vertical, 12)
            Spacer(minLength: 0)
        }
        .onAppear { withAnimation(.easeOut(duration: 0.9).delay(0.1)) { sweep = 1 } }
    }
    private var title: String { model.fBreak ? "Istirahat" : (model.fRunning ? "Sedang fokus" : (model.focusActive ? "Dijeda" : "Siap fokus")) }
    private var sub: String {
        if model.fRunning { return "Selesai pukul " + Fmt.date(model.now.addingTimeInterval(model.fLeft), "HH.mm") }
        return model.sessionsToday == 0 ? "Belum ada sesi hari ini" : "\(model.sessionsToday) sesi selesai hari ini"
    }
}

// MARK: - Tugas

@MainActor
struct TaskRow: View {
    @ObservedObject var model: AppModel
    let item: TodoItem
    /// Tampilan centang mendahului datanya, supaya sempat tergambar sebelum daftarnya disusun ulang.
    @State private var early: Bool?
    var body: some View {
        let on = early ?? item.done
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Button(action: toggle) {
                    ZStack {
                        Circle().stroke(Color.white.opacity(on ? 0 : 0.56), lineWidth: 1.4)
                        Circle().fill(early == true ? model.accent.opacity(0.55) : Color.cardHi).scaleEffect(on ? 1 : 0.01).opacity(on ? 1 : 0)
                        CheckMark().trim(from: 0, to: on ? 1 : 0).stroke(Color.ink, style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round)).animation(.easeOut(duration: 0.24).delay(on ? 0.1 : 0), value: on)
                    }
                    .frame(width: 17, height: 17)
                    .padding(4)
                }
                .buttonStyle(SoftButton(radius: 99))
                .accessibilityLabel((item.done ? "Batal selesai: " : "Selesai: ") + item.text)
                Text(item.text).txt(13.5, 400, on ? .mute : .ink).help(item.text)
                    .overlay(Rectangle().fill(Color.mute).frame(height: 1).scaleEffect(x: on ? 1 : 0, anchor: .leading).offset(y: 1))
                Spacer(minLength: 8)
                Text(Fmt.due(item)).txt(12, late ? 600 : 400, late ? model.accent : .mute).fixedSize()
                SymbolButton(symbol: "xmark", label: "Hapus: " + item.text, size: 9) { withAnimation { model.data.tasks.removeAll { $0.id == item.id } } }
            }
            .frame(height: 33)
            Hair()
        }
        .transition(.move(edge: .top).combined(with: .opacity))
    }
    private var late: Bool {
        guard let d = item.due, !item.done else { return false }
        return item.timed ? d < model.now : d < Calendar.current.startOfDay(for: model.now)
    }
    private func toggle() {
        if early != nil { return }
        let to = !item.done
        withAnimation(.easeOut(duration: 0.3)) { early = to }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 440_000_000)
            if let i = model.data.tasks.firstIndex(where: { $0.id == item.id }) { withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) { model.data.tasks[i].done = to } }
            early = nil
        }
    }
}

@MainActor
struct TasksPage: View {
    @ObservedObject var model: AppModel
    var body: some View {
        let all = model.data.tasks, done = all.filter { $0.done }.count
        VStack(spacing: 6) {
            Field(hint: "Tugas baru, atau dengan jam: telepon Budi 15:30", submit: { s in model.addTask(s); return true })
            if all.isEmpty { Blank("Tidak ada tugas.") } else {
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 0) { ForEach(Array(sorted(all).enumerated()), id: \.element.id) { i, t in TaskRow(model: model, item: t).rise(i) } }
                }
            }
            HStack {
                Text(all.isEmpty ? "" : "\(done) dari \(all.count) selesai").txt(12, 400, .mute)
                Spacer()
                if done > 0 { Choice(title: "Bersihkan yang selesai", on: false) { withAnimation { model.data.tasks.removeAll { $0.done } } } }
            }
            .frame(height: 26)
        }
    }
    private func sorted(_ l: [TodoItem]) -> [TodoItem] {
        l.enumerated().sorted { a, b in
            if a.element.done != b.element.done { return !a.element.done }
            let x = a.element.due ?? .distantFuture, y = b.element.due ?? .distantFuture
            return x == y ? a.offset < b.offset : x < y
        }.map { $0.element }
    }
}

// MARK: - Salat

@MainActor
struct PrayerPage: View {
    @ObservedObject var model: AppModel
    @State private var reach = 0.0
    var body: some View {
        let c = model.data.city, now = Prayer.cityNow(c), t = Prayer.times(now, c), next = Prayer.next(c)
        VStack(spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Text(next.name + " " + Fmt.cityTime(next.at)).txt(34, 300)
                Text(Fmt.until(next.at.timeIntervalSince(now)) + " lagi").txt(13.5, 400, .mute)
                Spacer()
                Choice(title: c.name, on: false) { model.open("settings") }
            }
            .frame(height: 44)
            .rise(0)
            SunPathView(reach: reach, now: Prayer.dayFraction(now), times: t.map { Prayer.dayFraction($0) }, accent: model.accent).padding(.bottom, 6)
            Hair().padding(.bottom, 8)
            HStack(spacing: 0) {
                ForEach(0..<6, id: \.self) { i in
                    let on = Prayer.names[i] == next.name
                    VStack(spacing: 1) {
                        Text(Prayer.names[i]).txt(12, 400, on ? model.accent : .mute)
                        Text(Fmt.cityTime(t[i])).txt(17, on ? 600 : 400, on ? .ink : .mute)
                    }
                    .frame(maxWidth: .infinity)
                    .rise(i + 1)
                }
            }
        }
        .onAppear { withAnimation(.easeOut(duration: 1.3).delay(0.12)) { reach = 1 } }
    }
}

// MARK: - Air

@MainActor
struct WaterPage: View {
    @ObservedObject var model: AppModel
    @State private var last = 0
    @State private var grown = false
    var body: some View {
        let v = model.waterToday, goal = max(1, model.data.waterGoal)
        HStack(spacing: 34) {
            TankView(level: min(1, Double(v) / Double(goal))).frame(width: 124).padding(.vertical, 4)
            VStack(alignment: .leading, spacing: 0) {
                CountNumber(target: Double(v), size: 46) { Fmt.litre(Int(($0 / 10).rounded()) * 10) }.padding(.top, -6).rise(0)
                Text(status(v, goal)).txt(13.5, 400, .mute).rise(1)
                Spacer(minLength: 0)
                HStack(spacing: 6) {
                    ForEach([200, 330, 600], id: \.self) { ml in
                        Button(action: { model.addWater(ml); last = ml }) { Text("+\(ml)").txt(13).frame(width: 62, height: 36) }.buttonStyle(SoftButton(fill: .card)).help("\(ml) ml")
                    }
                    if last > 0 { SymbolButton(symbol: "arrow.uturn.backward", label: "Batalkan catatan terakhir", size: 12, color: .ink) { model.addWater(-last); last = 0 } }
                }
                .rise(2)
            }
            .padding(.vertical, 8)
            Spacer(minLength: 0)
            HStack(alignment: .bottom, spacing: 0) { ForEach(0..<7, id: \.self) { i in bar(i, goal) } }.frame(width: 182)
        }
        .onAppear { grown = true }
    }
    private func status(_ v: Int, _ goal: Int) -> String {
        if v >= goal { return "Target " + Fmt.litre(goal) + " tercapai" }
        return Fmt.litre(goal - v) + " lagi menuju " + Fmt.litre(goal)
    }
    private func bar(_ i: Int, _ goal: Int) -> some View {
        let day = Calendar.current.date(byAdding: .day, value: i - 6, to: model.now) ?? model.now
        let v = model.data.water[Fmt.key(day)] ?? 0
        let f = min(1, Double(v) / Double(goal))
        let color: Color = i == 6 ? Color(hex: "A9DDF5") : (v > 0 ? Color.white.opacity(0.44) : .cardHi)
        return VStack(spacing: 8) {
            Spacer(minLength: 0)
            Capsule().fill(color).frame(width: 3, height: grown ? max(3, CGFloat(f) * 150) : 0).animation(.easeOut(duration: 0.6).delay(0.12 + Double(i) * 0.04), value: grown)
            Text(Fmt.date(day, "EEE")).txt(11, 400, i == 6 ? .ink : .mute)
        }
        .frame(maxWidth: .infinity)
        .help(Fmt.date(day, "EEEE") + ", " + Fmt.litre(v))
    }
}

// MARK: - Rak

@MainActor
struct ShelfPage: View {
    @ObservedObject var model: AppModel
    @State private var note = ""
    var body: some View {
        let files = model.data.shelf
        VStack(spacing: 4) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Color.white.opacity(0.3), style: StrokeStyle(lineWidth: 1.2, dash: [5, 5]))
                if files.isEmpty { Blank("Seret file ke notch untuk menaruhnya di sini. Seret keluar lagi kapan pun dibutuhkan.") } else {
                    ScrollView(showsIndicators: false) {
                        LazyVGrid(columns: Array(repeating: GridItem(.fixed(98), spacing: 4), count: 6), alignment: .leading, spacing: 4) {
                            ForEach(files, id: \.self) { p in ShelfItem(model: model, path: p) }
                        }
                        .padding(8)
                    }
                }
            }
            HStack {
                Text(files.isEmpty ? "" : (note.isEmpty ? "\(files.count) item" : note)).txt(12, 400, .mute)
                Spacer()
                if !files.isEmpty {
                    Choice(title: "Salin semua", on: false) {
                        let urls = files.filter { FileManager.default.fileExists(atPath: $0) }.map { URL(fileURLWithPath: $0) as NSURL }
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.writeObjects(urls)
                        note = "\(urls.count) file disalin"
                    }
                    Choice(title: "Kosongkan", on: false) { withAnimation { model.data.shelf.removeAll() } }
                }
            }
            .frame(height: 26)
        }
    }
}

@MainActor
struct ShelfItem: View {
    @ObservedObject var model: AppModel
    let path: String
    var body: some View {
        let ok = FileManager.default.fileExists(atPath: path)
        let name = (path as NSString).lastPathComponent
        ZStack(alignment: .topTrailing) {
            VStack(spacing: 5) {
                if ok { Image(nsImage: NSWorkspace.shared.icon(forFile: path)).resizable().frame(width: 34, height: 34) }
                else { Image(systemName: "questionmark.circle").font(.system(size: 22)).foregroundColor(.mute).frame(width: 34, height: 34) }
                Text(name).txt(11.5, 400, ok ? .ink : .mute).truncationMode(.middle)
            }
            .padding(6)
            .frame(width: 98, height: 74)
            .contentShape(Rectangle())
            .onTapGesture { if ok { NSWorkspace.shared.open(URL(fileURLWithPath: path)) } }
            .onDrag { NSItemProvider(object: URL(fileURLWithPath: path) as NSURL) }
            .help(ok ? path : "File sudah dipindah atau dihapus")
            .lift()
            SymbolButton(symbol: "xmark", label: "Keluarkan dari rak: " + name, size: 8) { withAnimation { model.data.shelf.removeAll { $0 == path } } }
        }
    }
}

// MARK: - Papan klip

@MainActor
struct ClipPage: View {
    @ObservedObject var model: AppModel
    @State private var note = "Klik untuk menyalin lagi"
    var body: some View {
        VStack(spacing: 4) {
            if model.clips.isEmpty { Blank("Teks yang kamu salin muncul di sini. Hanya disimpan di memori, hilang saat Poni ditutup.") } else {
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 0) {
                        ForEach(Array(model.clips.enumerated()), id: \.element) { i, s in
                            Button(action: { model.copy(s); note = "Tersalin" }) {
                                Text(String(s.prefix(160)).split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")).txt(13).frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 8).frame(height: 33)
                            }
                            .buttonStyle(SoftButton())
                            .help(String(s.prefix(400)))
                            .rise(i)
                            Hair()
                        }
                    }
                }
            }
            HStack {
                Text(!model.data.clipOn ? "Riwayat dimatikan di Pengaturan" : (model.clips.isEmpty ? "" : note)).txt(12, 400, .mute)
                Spacer()
                if !model.clips.isEmpty { Choice(title: "Hapus riwayat", on: false) { withAnimation { model.clips.removeAll() } } }
            }
            .frame(height: 26)
        }
    }
}

// MARK: - Keuangan

@MainActor
struct MoneyPage: View {
    @ObservedObject var model: AppModel
    @State private var problem = ""
    var body: some View {
        let cal = Calendar.current
        let list = model.data.money.filter { cal.isDate($0.at, equalTo: model.now, toGranularity: .month) }.sorted { $0.at > $1.at }
        let out = -list.filter { $0.amount < 0 }.reduce(0) { $0 + $1.amount }
        let income = list.filter { $0.amount > 0 }.reduce(0) { $0 + $1.amount }
        let total = Fmt.rp(out)
        HStack(alignment: .top, spacing: 36) {
            VStack(alignment: .leading, spacing: 0) {
                Text("Keluar di " + Fmt.date(model.now, "MMMM")).txt(13, 400, .mute)
                CountNumber(target: Double(out), size: total.count > 13 ? 24 : 32) { Fmt.rp(Int($0.rounded())) }
                Spacer(minLength: 0)
                pair("Masuk", Fmt.rp(income))
                Hair()
                pair("Selisih", Fmt.rp(income - out))
            }
            .padding(.top, 6)
            .frame(width: 216)
            .rise(0)
            VStack(alignment: .leading, spacing: 0) {
                Field(hint: "kopi 15rb, gaji +5jt, bensin 20.000", submit: { s in
                    guard let m = Parse.money(s, now: Date()) else { problem = "Nominalnya belum terbaca. Contoh: kopi 15rb"; return false }
                    problem = ""
                    withAnimation(.spring(response: 0.35)) { model.data.money.append(m) }
                    return true
                })
                Text(problem).txt(12, 400, model.accent).padding(.leading, 12).frame(height: 20)
                if list.isEmpty { Blank("Belum ada catatan bulan ini.") } else {
                    ScrollView(showsIndicators: false) { VStack(spacing: 0) { ForEach(Array(list.enumerated()), id: \.element.id) { i, m in line(m).rise(i) } } }
                }
            }
        }
    }
    private func pair(_ a: String, _ b: String) -> some View { HStack { Text(a).txt(13, 400, .mute); Spacer(); Text(b).txt(13.5) }.frame(height: 28) }
    private func line(_ m: MoneyItem) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                Text(m.text).txt(13.5)
                Spacer(minLength: 8)
                Text(Fmt.date(m.at, "d MMM")).txt(12, 400, .mute).padding(.trailing, 18)
                Text((m.amount > 0 ? "+" : "") + Fmt.num(Double(m.amount))).txt(13.5, 400, m.amount > 0 ? .good : .ink)
                SymbolButton(symbol: "xmark", label: "Hapus: " + m.text, size: 9) { withAnimation { model.data.money.removeAll { $0.id == m.id } } }
            }
            .frame(height: 33)
            Hair()
        }
        .transition(.move(edge: .top).combined(with: .opacity))
    }
}

// MARK: - Kalender

@MainActor
struct CalendarPage: View {
    @ObservedObject var model: AppModel
    @State private var month = Date()
    @State private var chosen = Calendar.current.startOfDay(for: Date())
    private let cal = Calendar.current

    var body: some View {
        let agenda = model.data.tasks.filter { t in t.due.map { cal.isDate($0, inSameDayAs: chosen) } ?? false }.sorted { ($0.due ?? .distantPast) < ($1.due ?? .distantPast) }
        HStack(alignment: .top, spacing: 36) {
            VStack(spacing: 4) {
                HStack(spacing: 0) {
                    Text(Fmt.date(month, "MMMM yyyy")).txt(15, 600).padding(.leading, 13)
                    Spacer()
                    SymbolButton(symbol: "chevron.left", label: "Bulan sebelumnya", size: 10) { shift(-1) }
                    Choice(title: "Hari ini", on: false) { month = Date(); chosen = cal.startOfDay(for: Date()) }
                    SymbolButton(symbol: "chevron.right", label: "Bulan berikutnya", size: 10) { shift(1) }
                }
                .frame(height: 30)
                HStack(spacing: 0) { ForEach(["Sen", "Sel", "Rab", "Kam", "Jum", "Sab", "Min"], id: \.self) { Text($0).txt(11, 400, .mute).frame(maxWidth: .infinity) } }
                ForEach(0..<6, id: \.self) { w in HStack(spacing: 0) { ForEach(0..<7, id: \.self) { d in cell(w * 7 + d).frame(maxWidth: .infinity) } } }
            }
            .frame(width: 304)
            VStack(alignment: .leading, spacing: 4) {
                Text(cal.isDateInToday(chosen) ? "Hari ini" : Fmt.date(chosen, "EEEE, d MMMM")).txt(15, 600).frame(height: 30)
                if agenda.isEmpty { Blank("Tidak ada agenda.") } else {
                    ScrollView(showsIndicators: false) { VStack(spacing: 0) { ForEach(agenda) { TaskRow(model: model, item: $0) } } }
                }
                Field(hint: "Tambah agenda, misalnya: rapat 10:30", submit: { s in model.addTask(s, day: chosen); return true })
            }
        }
    }
    private func shift(_ n: Int) { withAnimation(.easeOut(duration: 0.2)) { month = cal.date(byAdding: .month, value: n, to: month) ?? month } }
    private func date(_ index: Int) -> Date? {
        guard let first = cal.date(from: cal.dateComponents([.year, .month], from: month)), let days = cal.range(of: .day, in: .month, for: first) else { return nil }
        let lead = (cal.component(.weekday, from: first) + 5) % 7      // Senin = 0
        let n = index - lead
        return n >= 0 && n < days.count ? cal.date(byAdding: .day, value: n, to: first) : nil
    }
    @ViewBuilder private func cell(_ index: Int) -> some View {
        if let d = date(index) {
            let on = cal.isDate(d, inSameDayAs: chosen), today = cal.isDateInToday(d)
            let has = model.data.tasks.contains { t in t.due.map { cal.isDate($0, inSameDayAs: d) } ?? false }
            let color: Color = on ? Color(hex: "0B0B0C") : (today ? model.accent : .ink)
            Button(action: { withAnimation(.easeOut(duration: 0.15)) { chosen = cal.startOfDay(for: d) } }) {
                Text("\(cal.component(.day, from: d))").txt(12.5, on || today ? 600 : 400, color).frame(width: 30, height: 30)
                    .overlay(Circle().fill(on ? Color(hex: "0B0B0C") : model.accent).frame(width: 3, height: 3).opacity(has ? 1 : 0).padding(.bottom, 3), alignment: .bottom)
            }
            .buttonStyle(SoftButton(fill: on ? .ink : .clear, radius: 15))
            .accessibilityLabel(Fmt.date(d, "d MMMM") + (has ? ", ada agenda" : ""))
        } else { Color.clear.frame(width: 30, height: 30) }
    }
}

// MARK: - Cuaca

@MainActor
struct WeatherPage: View {
    @ObservedObject var model: AppModel
    var body: some View {
        if let w = model.weather {
            VStack(spacing: 0) {
                HStack(alignment: .top, spacing: 20) {
                    BigNumber(text: "\(Int(w.temp.rounded()))°", size: 72).padding(.top, -14).rise(0)
                    VStack(alignment: .leading, spacing: 2) { Text(WeatherNow.text(w.code)).txt(17, 600); Text(model.data.city.name).txt(13.5, 400, .mute) }.padding(.top, 18).rise(1)
                    Spacer()
                    VStack(spacing: 0) {
                        fact("Terasa", "\(Int(w.feels.rounded()))°")
                        fact("Rentang", "\(Int(w.low.rounded()))° sampai \(Int(w.high.rounded()))°")
                        fact("Lembap", "\(Int(w.hum))%")
                        fact("Angin", "\(Int(w.wind.rounded())) km/jam")
                    }
                    .frame(width: 170)
                    .rise(2)
                }
                Spacer(minLength: 0)
                Hair().padding(.bottom, 12)
                HStack(spacing: 0) {
                    ForEach(w.hours) { h in
                        VStack(spacing: 5) {
                            Text(h.id == 0 ? "Kini" : h.hour).txt(12, 400, .mute)
                            Icon(name: WeatherNow.icon(h.code, h.day), size: 20)
                            Text("\(h.temp)°").txt(14, 600)
                            Text("\(h.rain)%").txt(11.5, 400, .mute).help("Peluang hujan")
                        }
                        .frame(maxWidth: .infinity)
                        .rise(h.id + 2)
                    }
                }
            }
        } else if !model.weatherError { SkeletonView() } else {
            VStack(spacing: 14) {
                Text(model.weatherError ? "Cuaca belum bisa dimuat. Periksa koneksi internet." : "Memuat cuaca").font(Fonts.font(13)).foregroundColor(.mute)
                if model.weatherError { Button(action: { model.loadWeather(force: true) }) { Text("Coba lagi").txt(13).padding(.horizontal, 14).frame(height: 32) }.buttonStyle(SoftButton(fill: .card)) }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
    private func fact(_ a: String, _ b: String) -> some View { HStack { Text(a).txt(13, 400, .mute); Spacer(); Text(b).txt(13) }.frame(height: 22) }
}

// MARK: - Kontrol

@MainActor
struct ControlPage: View {
    @ObservedObject var model: AppModel
    @State private var volume: Double?
    @State private var bright: Double?
    @State private var muted: Bool?
    @State private var mic: Bool?

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                Button(action: { if let m = muted { Sound.setMuted(!m, input: false); read() } }) { Icon(name: muted == true ? "bisu" : "suara", size: 20).frame(width: 30, height: 26) }.buttonStyle(SoftButton()).help("Bisukan suara").accessibilityLabel("Bisukan suara")
                SlideBar(label: "Volume", value: volume ?? 0, live: { volume = $0; Sound.setVolume($0) }).disabled(volume == nil).opacity(volume == nil ? 0.4 : 1)
                Text(volumeText).txt(12.5, 400, .mute).frame(width: 44, alignment: .trailing)
            }
            if let b = bright {
                HStack(spacing: 8) {
                    Icon(name: "matahari", size: 20).frame(width: 30, height: 26)
                    SlideBar(label: "Kecerahan layar", value: b, live: { bright = $0; Display.setBrightness($0) })
                    Text("\(Int((b * 100).rounded()))%").txt(12.5, 400, .mute).frame(width: 44, alignment: .trailing)
                }
            }
            HStack(spacing: 6) {
                tile("mik", micText, on: mic == false) { if let m = mic { Sound.setMuted(!m, input: true); read() } }.disabled(mic == nil).opacity(mic == nil ? 0.4 : 1)
                tile("kopi", "Tetap nyala", on: model.awake) { model.setAwake(!model.awake) }
                tile("tangkap", "Tangkap layar") { model.fold(); Shell.run("/usr/bin/open", ["-a", "Screenshot"]) }
                tile("kunci", "Kunci") { model.fold(); Display.lock() }
                tile("bulan", "Tidur") { model.fold(); Shell.run("/usr/bin/pmset", ["sleepnow"]) }
            }
            HStack(spacing: 6) {
                tile("wifi", "Wi-Fi") { Shell.open("x-apple.systempreferences:com.apple.wifi-settings-extension") }
                tile("bluetooth", "Bluetooth") { Shell.open("x-apple.systempreferences:com.apple.BluetoothSettings") }
                tile("layar", "Layar") { Shell.open("x-apple.systempreferences:com.apple.Displays-Settings.extension") }
                tile("aktivitas", "Activity Monitor") { Shell.run("/usr/bin/open", ["-a", "Activity Monitor"]) }
                tile("folder", "Finder") { Shell.run("/usr/bin/open", [NSHomeDirectory()]) }
            }
            Spacer(minLength: 0)
        }
        .onAppear { read(); bright = Display.brightness }
        .onChange(of: model.now) { _ in read() }
    }
    private var micText: String {
        guard let m = mic else { return "Mikrofon" }
        return m ? "Mikrofon mati" : "Mikrofon aktif"
    }
    private var volumeText: String {
        guard let v = volume else { return "-" }
        if muted == true { return "Bisu" }
        let p = Int((v * 100).rounded())
        return "\(p)%"
    }
    private func read() {
        volume = Sound.volume
        muted = Sound.muted(input: false)
        mic = Sound.muted(input: true)
    }
    private func tile(_ icon: String, _ label: String, on: Bool = false, _ act: @escaping () -> Void) -> some View {
        let c: Color = on ? Color(hex: "0B0B0C") : .ink
        return Button(action: act) {
            VStack(spacing: 5) { Icon(name: icon, size: 22, color: c); Text(label).txt(11.5, 400, c) }.frame(maxWidth: .infinity).frame(height: 66)
        }
        .buttonStyle(SoftButton(fill: on ? .ink : .card, radius: 12))
        .lift()
    }
}

// MARK: - Pengaturan

@MainActor
struct Stepper2: View {
    let label: String
    let unit: String
    let step: Int
    let range: ClosedRange<Int>
    @Binding var value: Int
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                Text(label).txt(13)
                Spacer()
                SymbolButton(symbol: "minus", label: "Kurangi " + label, size: 10) { value = max(range.lowerBound, value - step) }
                Text("\(value) " + unit).txt(13).frame(minWidth: 62)
                SymbolButton(symbol: "plus", label: "Tambah " + label, size: 10) { value = min(range.upperBound, value + step) }
            }
            .frame(height: 32)
            Hair()
        }
    }
}

@MainActor
struct SwitchRow: View {
    let label: String
    let accent: Color
    let on: Bool
    let set: (Bool) -> Void
    var body: some View {
        VStack(spacing: 0) {
            Button(action: { withAnimation(.spring(response: 0.26, dampingFraction: 0.7)) { set(!on) } }) {
                HStack {
                    Text(label).txt(13)
                    Spacer()
                    ZStack(alignment: on ? .trailing : .leading) {
                        Capsule().fill(on ? accent : Color.cardHi)
                        Circle().fill(on ? Color(hex: "0B0B0C") : Color.mute).frame(width: 14, height: 14).padding(2)
                    }
                    .frame(width: 30, height: 18)
                }
                .frame(height: 32)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityValue(on ? "Aktif" : "Mati")
            Hair()
        }
    }
}

@MainActor
struct SettingsPage: View {
    @ObservedObject var model: AppModel
    @State private var found: [City] = []
    @State private var note = ""
    @State private var login = Login.on
    static let accents = [Option("E6DFD0", "Gading"), Option("E3B778", "Kuningan"), Option("D9938A", "Terakota"), Option("A7C3A5", "Sage"), Option("93B5D6", "Biru baja"), Option("B5A8D8", "Lavendel")]

    var body: some View {
        ScrollView(showsIndicators: false) {
            HStack(alignment: .top, spacing: 48) {
                left
                right
            }
        }
    }
    private var left: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button(action: { model.open("idle") }) {
                HStack { Text("Isi notch saat diam").txt(13); Spacer(); Image(systemName: "chevron.right").font(.system(size: 9, weight: .semibold)).foregroundColor(.mute) }.frame(height: 35).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Hair()
            Button(action: { model.open("sync") }) {
                HStack { Text("Sinkron antarperangkat").txt(13); Spacer(); Text(SyncState.shared.needsLogin ? "Belum masuk" : "Tersambung").txt(13, 400, .mute); Image(systemName: "chevron.right").font(.system(size: 9, weight: .semibold)).foregroundColor(.mute) }.frame(height: 35).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Hair()
            HStack { Text("Kota").txt(13); Spacer(); Text(model.data.city.name).txt(13) }.frame(height: 35)
            Hair().padding(.bottom, 10)
            Field(hint: "Cari kota, Return untuk seluruh dunia", submit: { q in search(q); return false }, changed: { q in
                note = ""
                found = q.isEmpty ? [] : Array(Cities.all.filter { $0.name.localizedCaseInsensitiveContains(q) }.prefix(4))
            })
            if !note.isEmpty { Text(note).txt(12.5, 400, .mute).padding(.leading, 12).padding(.top, 6) }
            ForEach(Array(found.enumerated()), id: \.offset) { _, c in
                Button(action: { model.setCity(c); found = [] }) { Text(c.name).txt(13).padding(.horizontal, 12).frame(maxWidth: .infinity, alignment: .leading).frame(height: 28) }.buttonStyle(SoftButton())
            }
            Hair().padding(.top, 12)
            HStack(spacing: 6) {
                Text("Warna aksen").txt(13)
                Spacer()
                ForEach(SettingsPage.accents) { a in
                    Button(action: { withAnimation { model.data.accent = a.id } }) {
                        Circle().fill(Color(hex: a.id)).frame(width: 14, height: 14).padding(4).overlay(Circle().stroke(Color.ink, lineWidth: model.data.accent == a.id ? 1.5 : 0))
                    }
                    .buttonStyle(SoftButton(radius: 99))
                    .help(a.name)
                    .accessibilityLabel("Warna " + a.name)
                }
            }
            .frame(height: 39)
            Hair().padding(.bottom, 12)
            Text("Tab yang tampil").txt(13).padding(.bottom, 6)
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(34), spacing: 4), count: 7), alignment: .leading, spacing: 4) {
                ForEach(PageInfo.all.filter { !$0.sub }) { p in
                    let on = !model.data.hidden.contains(p.id)
                    Button(action: { togglePage(p.id) }) { Icon(name: p.icon, size: 19).frame(width: 32, height: 32).opacity(on ? 1 : 0.32) }
                        .buttonStyle(SoftButton())
                        .help(p.title)
                        .accessibilityLabel(p.title + (on ? ", tampil" : ", tersembunyi"))
                }
            }
            .padding(.leading, -7)
        }
        .frame(maxWidth: .infinity)
    }
    private var right: some View {
        VStack(alignment: .leading, spacing: 0) {
            toggle("Efek cahaya dan latar hidup", \.scene)
            toggle("Buka cukup dengan menyorot", \.hoverOpen)
            toggle("Kabari waktu salat", \.prayerAlert)
            toggle("Bunyi pengingat", \.sound)
            SwitchRow(label: "Riwayat papan klip", accent: model.accent, on: model.data.clipOn) { v in model.data.clipOn = v; if !v { model.clips.removeAll() } }
            SwitchRow(label: "Jalan saat Mac menyala", accent: model.accent, on: login) { v in _ = Login.set(v); login = Login.on }
            Stepper2(label: "Lama fokus", unit: "mnt", step: 5, range: 5...120, value: minutes(\.focusMin))
            Stepper2(label: "Lama istirahat", unit: "mnt", step: 1, range: 1...60, value: minutes(\.breakMin))
            Stepper2(label: "Target air", unit: "ml", step: 250, range: 500...6000, value: $model.data.waterGoal)
            UpdateRow(update: UpdateState.shared)
            Hair()
            Text("Control+Option+N membuka Poni dari mana saja").txt(12, 400, .mute).padding(.vertical, 10)
        }
        .frame(maxWidth: .infinity)
    }
    private func toggle(_ label: String, _ key: WritableKeyPath<AppData, Bool>) -> some View {
        SwitchRow(label: label, accent: model.accent, on: model.data[keyPath: key]) { v in model.data[keyPath: key] = v }
    }
    private func minutes(_ key: WritableKeyPath<AppData, Int>) -> Binding<Int> {
        Binding(get: { model.data[keyPath: key] }, set: { v in
            model.data[keyPath: key] = v
            if !model.focusActive { model.resetFocus(model.fBreak) }
        })
    }
    private func togglePage(_ id: String) {
        withAnimation {
            if let i = model.data.hidden.firstIndex(of: id) { model.data.hidden.remove(at: i) }
            else if model.pages.count > 1 { model.data.hidden.append(id) }
        }
    }
    private func search(_ q: String) {
        note = "Mencari"
        found = []
        Task { @MainActor in
            do {
                let r = try await WeatherAPI.search(q)
                found = r
                note = r.isEmpty ? "Kota tidak ditemukan" : ""
            } catch { note = "Pencarian butuh koneksi internet" }
        }
    }
}

// MARK: - Isi saat diam

@MainActor
struct IdlePage: View {
    @ObservedObject var model: AppModel
    @State private var chosen = 1
    private let keys: [WritableKeyPath<AppData, String>] = [\.slotL, \.slotC, \.slotR]
    private let names = ["Kiri", "Tengah", "Kanan"]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 2) {
                SymbolButton(symbol: "chevron.left", label: "Kembali ke Pengaturan", size: 11) { model.open("settings") }.padding(.leading, -8)
                Text("Isi notch saat diam").txt(15, 600)
            }
            .frame(height: 30)
            stage.padding(.top, 6).padding(.bottom, 12)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 5), spacing: 4) {
                ForEach(AppModel.slotOptions.filter { $0.id != "baterai" || model.battery != nil }) { o in
                    Choice(title: o.name, on: model.data[keyPath: keys[chosen]] == o.id) { pick(o.id) }
                }
            }
            if model.hasNotch { Text("Layarmu punya notch kamera, jadi isi Tengah dipindah ke sisi yang kosong.").txt(11.5, 400, .mute).padding(.top, 6) }
            Spacer(minLength: 0)
            Hair()
            HStack { Text("Setelah didiamkan").txt(13); Spacer(); group(Idle.rests, model.data.rest) { model.data.rest = $0 } }.frame(height: 37)
            Hair()
            if model.data.rest != "tetap" { Stepper2(label: "Berubah setelah", unit: "dtk", step: 5, range: 5...300, value: $model.data.restSec) }
            if model.data.rest == "mata" { eyesRow } else if model.data.rest == "animasi" { animRow }
        }
        .animation(.easeOut(duration: 0.2), value: model.data.rest)
    }

    private var stage: some View {
        ZStack(alignment: .top) {
            RoundedRectangle(cornerRadius: 12, style: .continuous).fill(LinearGradient(colors: [Color(hex: "4B5158"), Color(hex: "24262A")], startPoint: .top, endPoint: .bottom))
            NotchShape().fill(Color.black).frame(width: 482, height: 46)
            HStack(spacing: 6) {
                ForEach(0..<3, id: \.self) { i in
                    Button(action: { withAnimation(.easeOut(duration: 0.15)) { chosen = i } }) {
                        let s = model.slot(model.data[keyPath: keys[i]])
                        ZStack {
                            if s.text.isEmpty { Image(systemName: "plus").font(.system(size: 11)).foregroundColor(chosen == i ? .ink : .mute) } else { SlotLabel(slot: s, accent: model.accent) }
                        }
                        .frame(width: 142, height: 34)
                        .overlay(Capsule().fill(model.accent).frame(width: 18, height: 2).opacity(chosen == i ? 1 : 0), alignment: .bottom)
                    }
                    .buttonStyle(SoftButton())
                    .help(names[i])
                    .accessibilityLabel(names[i])
                }
            }
            .padding(.top, 4)
        }
        .frame(height: 70)
    }
    private func pick(_ id: String) {
        // Satu isi hanya tampil di satu posisi: bila sudah dipakai di tempat lain, keduanya bertukar.
        let old = model.data[keyPath: keys[chosen]]
        var d = model.data
        if !id.isEmpty { for i in 0..<3 where i != chosen && d[keyPath: keys[i]] == id { d[keyPath: keys[i]] = old } }
        d[keyPath: keys[chosen]] = id
        withAnimation { model.data = d }
    }
    private func group(_ l: [Option], _ now: String, _ set: @escaping (String) -> Void) -> some View {
        HStack(spacing: 0) { ForEach(l) { o in Choice(title: o.name, on: o.id == now) { withAnimation { set(o.id) } } } }
            .padding(2)
            .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Color.card))
    }
    private var pill: some View { IdleView(model: model, width: 96).frame(width: 104, height: 28).background(Capsule().fill(Color.black)).clipShape(Capsule()) }
    private var animRow: some View {
        HStack { pill; Spacer(minLength: 6); group(Idle.anims, model.data.anim) { model.data.anim = $0 } }.frame(height: 42)
    }
    private var eyesRow: some View {
        HStack(spacing: 12) {
            pill
            Spacer(minLength: 0)
            HStack(spacing: 0) {
                ForEach(Idle.eyes) { o in
                    let on = o.id == model.data.eyeStyle
                    let c: Color = model.data.eyeAccent ? model.accent : (on ? .ink : .mute)
                    Button(action: { withAnimation { model.data.eyeStyle = o.id } }) {
                        Canvas { g, size in drawEyes(g, CGPoint(x: size.width / 2, y: size.height / 2), o.id, c, EyePose()) }.frame(width: 44, height: 26)
                    }
                    .buttonStyle(SoftButton(fill: on ? .cardHi : .clear, radius: 7))
                    .help(o.name)
                    .accessibilityLabel("Mata " + o.name)
                }
            }
            .padding(2)
            .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Color.card))
            SwitchRow(label: "Aksen", accent: model.accent, on: model.data.eyeAccent) { model.data.eyeAccent = $0 }.frame(width: 84)
        }
        .frame(height: 42)
    }
}

// MARK: - Sinkron

@MainActor
struct SyncPage: View {
    @ObservedObject var model: AppModel
    @ObservedObject var sync: SyncState

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 2) {
                SymbolButton(symbol: "chevron.left", label: "Kembali ke Pengaturan", size: 11) { model.open("settings") }.padding(.leading, -8)
                Text("Sinkron antarperangkat").txt(15, 600)
            }
            .frame(height: 30)
            Text(sync.status).font(Fonts.font(13)).foregroundColor(.mute).lineSpacing(3).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 6) {
                if sync.needsLogin { button("Masuk dengan Google", .ink, Color(hex: "0B0B0C")) { if let u = sync.login() { NSWorkspace.shared.open(u) } } }
                else { button("Sinkronkan", .card, .ink) { sync.now() } }
                if sync.on { button("Keluar", .clear, .mute) { sync.logout() } }
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    private func button(_ title: String, _ fill: Color, _ color: Color, _ act: @escaping () -> Void) -> some View {
        Button(action: act) { Text(title).txt(13, 600, color).padding(.horizontal, 16).frame(height: 36) }.buttonStyle(SoftButton(fill: fill))
    }
}

@MainActor
struct UpdateRow: View {
    @ObservedObject var update: UpdateState
    var body: some View {
        HStack(spacing: 8) {
            Text("Versi " + UpdateState.current + (update.status.isEmpty ? "" : ". " + update.status)).txt(12.5, 400, .mute)
            Spacer(minLength: 4)
            Button(action: { if update.ready != nil { update.install() } else { Task { await update.check(true) } } }) {
                Text(update.ready != nil ? "Perbarui sekarang" : "Periksa update").txt(12.5, 600).padding(.horizontal, 11).frame(height: 27)
            }
            .buttonStyle(SoftButton(fill: .card))
        }
        .frame(height: 42)
    }
}
