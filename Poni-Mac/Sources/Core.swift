// Data, perhitungan, dan pembacaan teks. Tidak ada kode tampilan di sini.
import Foundation

// Versi satu tipe dari sin dan cos: mempercepat pemeriksaan tipe pada rumus panjang.
func sn(_ v: Double) -> Double { Foundation.sin(v) }
func cs(_ v: Double) -> Double { Foundation.cos(v) }

struct TodoItem: Codable, Identifiable, Equatable {
    var id = UUID()
    var text: String
    var done = false
    var due: Date? = nil
    var timed = false      // true = punya jam, jadi pengingat
    var notified = false
}

struct MoneyItem: Codable, Identifiable, Equatable {
    var id = UUID()
    var text: String
    var amount: Int        // negatif = pengeluaran
    var at: Date
}

struct City: Codable, Equatable {
    var name: String
    var lat: Double
    var lon: Double
    var tz: Double
}

struct AppData: Codable {
    var city = City(name: "Jakarta", lat: -6.2, lon: 106.816, tz: 7)
    var accent = "E6DFD0"
    var focusMin = 25
    var breakMin = 5
    var waterGoal = 2000
    var hoverOpen = false
    var sound = true
    var prayerAlert = true
    var clipOn = true
    var scene = true
    var lastPage = "home"
    var slotL = ""
    var slotC = "jam"
    var slotR = ""
    var rest = "animasi"   // animasi, mata, garis, tetap
    var restSec = 20
    var anim = "acak"
    var eyeStyle = "kapsul"
    var eyeAccent = false
    var hidden: [String] = []
    var tasks: [TodoItem] = []
    var money: [MoneyItem] = []
    var shelf: [String] = []
    var water: [String: Int] = [:]
    var sessions: [String: Int] = [:]

    init() {}

    // Kolom yang belum ada di berkas lama memakai nilai bawaan.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func get<T: Decodable>(_ key: CodingKeys, _ fallback: T) -> T {
            if let v = try? c.decode(T.self, forKey: key) { return v }
            return fallback
        }
        city = get(.city, city)
        accent = get(.accent, accent)
        focusMin = get(.focusMin, focusMin)
        breakMin = get(.breakMin, breakMin)
        waterGoal = get(.waterGoal, waterGoal)
        hoverOpen = get(.hoverOpen, hoverOpen)
        sound = get(.sound, sound)
        prayerAlert = get(.prayerAlert, prayerAlert)
        clipOn = get(.clipOn, clipOn)
        scene = get(.scene, scene)
        lastPage = get(.lastPage, lastPage)
        slotL = get(.slotL, slotL)
        slotC = get(.slotC, slotC)
        slotR = get(.slotR, slotR)
        rest = get(.rest, rest)
        restSec = get(.restSec, restSec)
        anim = get(.anim, anim)
        eyeStyle = get(.eyeStyle, eyeStyle)
        eyeAccent = get(.eyeAccent, eyeAccent)
        hidden = get(.hidden, hidden)
        tasks = get(.tasks, tasks)
        money = get(.money, money)
        shelf = get(.shelf, shelf)
        water = get(.water, water)
        sessions = get(.sessions, sessions)
    }
}

enum Disk {
    static var folder: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("Poni", isDirectory: true)
    }
    static var file: URL { folder.appendingPathComponent("poni.json") }

    static func load() -> AppData {
        guard let raw = try? Data(contentsOf: file) else { return AppData() }
        if let d = try? JSONDecoder().decode(AppData.self, from: raw) { return d }
        // Jangan pernah menimpa data yang gagal dibaca: sisihkan dulu.
        let stamp = Int(Date().timeIntervalSince1970)
        try? FileManager.default.copyItem(at: file, to: folder.appendingPathComponent("poni.rusak-\(stamp).json"))
        return AppData()
    }
    static func save(_ d: AppData) {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        guard let raw = try? JSONEncoder().encode(d) else { return }
        try? raw.write(to: file, options: .atomic)
    }
}

// MARK: - Tanggal dan angka

enum Fmt {
    static let idLocale = Locale(identifier: "id_ID")
    static let utc = TimeZone(secondsFromGMT: 0)!

    private static func make(_ format: String, _ zone: TimeZone) -> DateFormatter {
        let f = DateFormatter()
        f.locale = idLocale
        f.timeZone = zone
        f.dateFormat = format
        return f
    }
    private static var cache: [String: DateFormatter] = [:]
    static func date(_ d: Date, _ format: String) -> String {
        if let f = cache[format] { return f.string(from: d) }
        let f = make(format, TimeZone.current)
        cache[format] = f
        return f.string(from: d)
    }
    private static let cityHM = make("HH.mm", utc)
    /// Jam pada waktu kota (lihat Prayer.cityNow).
    static func cityTime(_ d: Date) -> String { cityHM.string(from: d) }

    private static let dayKey: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()
    static func key(_ d: Date) -> String { dayKey.string(from: d) }

    private static let number: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.locale = idLocale
        f.maximumFractionDigits = 6
        return f
    }()
    static func num(_ v: Double) -> String { number.string(from: NSNumber(value: v)) ?? "\(v)" }
    static func rp(_ v: Int) -> String { (v < 0 ? "-Rp" : "Rp") + num(Double(abs(v))) }
    static func litre(_ ml: Int) -> String { num((Double(ml) / 10).rounded() / 100) + " L" }

    static func until(_ s: TimeInterval) -> String {
        let m = max(0, Int((s / 60).rounded(.up)))
        return m < 60 ? "\(m) mnt" : "\(m / 60) j \(m % 60) mnt"
    }
    static func clock(_ s: TimeInterval) -> String {
        let t = Int(max(0, s).rounded(.up))
        if t >= 3600 { return String(format: "%d:%02d:%02d", t / 3600, t / 60 % 60, t % 60) }
        return String(format: "%02d:%02d", t / 60, t % 60)
    }
    static func due(_ t: TodoItem) -> String {
        guard let d = t.due else { return "" }
        let cal = Calendar.current
        let n = cal.dateComponents([.day], from: cal.startOfDay(for: Date()), to: cal.startOfDay(for: d)).day ?? 0
        var day = date(d, "d MMM")
        if n == 0 { day = "Hari ini" } else if n == 1 { day = "Besok" } else if n == -1 { day = "Kemarin" }
        return t.timed ? day + " " + date(d, "HH.mm") : day
    }
}

// MARK: - Kota

enum Cities {
    static let all: [City] = [
        City(name: "Jakarta", lat: -6.2, lon: 106.816, tz: 7), City(name: "Bogor", lat: -6.595, lon: 106.816, tz: 7),
        City(name: "Depok", lat: -6.4, lon: 106.819, tz: 7), City(name: "Tangerang", lat: -6.178, lon: 106.63, tz: 7),
        City(name: "Bekasi", lat: -6.235, lon: 106.99, tz: 7), City(name: "Bandung", lat: -6.917, lon: 107.619, tz: 7),
        City(name: "Cirebon", lat: -6.732, lon: 108.552, tz: 7), City(name: "Tasikmalaya", lat: -7.327, lon: 108.22, tz: 7),
        City(name: "Serang", lat: -6.12, lon: 106.15, tz: 7), City(name: "Semarang", lat: -6.967, lon: 110.417, tz: 7),
        City(name: "Surakarta", lat: -7.575, lon: 110.824, tz: 7), City(name: "Yogyakarta", lat: -7.797, lon: 110.37, tz: 7),
        City(name: "Purwokerto", lat: -7.424, lon: 109.234, tz: 7), City(name: "Tegal", lat: -6.869, lon: 109.14, tz: 7),
        City(name: "Surabaya", lat: -7.257, lon: 112.752, tz: 7), City(name: "Malang", lat: -7.98, lon: 112.63, tz: 7),
        City(name: "Kediri", lat: -7.848, lon: 112.018, tz: 7), City(name: "Jember", lat: -8.172, lon: 113.7, tz: 7),
        City(name: "Banda Aceh", lat: 5.548, lon: 95.324, tz: 7), City(name: "Medan", lat: 3.595, lon: 98.672, tz: 7),
        City(name: "Padang", lat: -0.947, lon: 100.417, tz: 7), City(name: "Pekanbaru", lat: 0.507, lon: 101.448, tz: 7),
        City(name: "Batam", lat: 1.13, lon: 104.053, tz: 7), City(name: "Jambi", lat: -1.61, lon: 103.613, tz: 7),
        City(name: "Palembang", lat: -2.976, lon: 104.775, tz: 7), City(name: "Bengkulu", lat: -3.8, lon: 102.265, tz: 7),
        City(name: "Bandar Lampung", lat: -5.45, lon: 105.267, tz: 7), City(name: "Pangkalpinang", lat: -2.133, lon: 106.117, tz: 7),
        City(name: "Pontianak", lat: -0.027, lon: 109.333, tz: 7), City(name: "Palangka Raya", lat: -2.21, lon: 113.92, tz: 7),
        City(name: "Banjarmasin", lat: -3.317, lon: 114.59, tz: 8), City(name: "Samarinda", lat: -0.502, lon: 117.154, tz: 8),
        City(name: "Balikpapan", lat: -1.265, lon: 116.831, tz: 8), City(name: "Denpasar", lat: -8.65, lon: 115.217, tz: 8),
        City(name: "Mataram", lat: -8.583, lon: 116.117, tz: 8), City(name: "Kupang", lat: -10.172, lon: 123.607, tz: 8),
        City(name: "Makassar", lat: -5.147, lon: 119.432, tz: 8), City(name: "Palu", lat: -0.9, lon: 119.87, tz: 8),
        City(name: "Kendari", lat: -3.972, lon: 122.515, tz: 8), City(name: "Manado", lat: 1.474, lon: 124.842, tz: 8),
        City(name: "Gorontalo", lat: 0.544, lon: 123.058, tz: 8), City(name: "Ambon", lat: -3.695, lon: 128.181, tz: 9),
        City(name: "Ternate", lat: 0.79, lon: 127.384, tz: 9), City(name: "Sorong", lat: -0.876, lon: 131.255, tz: 9),
        City(name: "Manokwari", lat: -0.861, lon: 134.062, tz: 9), City(name: "Jayapura", lat: -2.533, lon: 140.717, tz: 9),
        City(name: "Merauke", lat: -8.493, lon: 140.402, tz: 9)
    ]
}

// MARK: - Jadwal salat

enum Prayer {
    static let names = ["Subuh", "Terbit", "Zuhur", "Asar", "Magrib", "Isya"]
    private static func rad(_ d: Double) -> Double { d * .pi / 180 }
    private static func deg(_ r: Double) -> Double { r * 180 / .pi }
    private static func fix(_ a: Double, _ m: Double) -> Double {
        let r = a.truncatingRemainder(dividingBy: m)
        return r < 0 ? r + m : r
    }

    /// Waktu setempat di kota, disimpan seolah-olah UTC supaya tidak bergantung zona waktu Mac.
    static func cityNow(_ c: City) -> Date { Date().addingTimeInterval(c.tz * 3600) }
    static func dayStart(_ d: Date) -> Date { Date(timeIntervalSince1970: (d.timeIntervalSince1970 / 86400).rounded(.down) * 86400) }
    static func dayFraction(_ d: Date) -> Double { d.timeIntervalSince(dayStart(d)) / 86400 }

    private static func sun(_ jd: Double) -> (decl: Double, eqt: Double) {
        let D = jd - 2451545.0
        let g = fix(357.529 + 0.98560028 * D, 360)
        let q = fix(280.459 + 0.98564736 * D, 360)
        let L = fix(q + 1.915 * sn(rad(g)) + 0.020 * sn(rad(2 * g)), 360)
        let e = 23.439 - 0.00000036 * D
        let ra = fix(deg(atan2(cs(rad(e)) * sn(rad(L)), cs(rad(L)))) / 15, 24)
        var eqt = q / 15 - ra
        if eqt > 12 { eqt -= 24 }
        if eqt < -12 { eqt += 24 }
        return (deg(asin(sn(rad(e)) * sn(rad(L)))), eqt)
    }

    // Kriteria Kemenag RI: Subuh 20°, Isya 18°, Asar mazhab Syafi'i, ihtiyat 2 menit.
    static func times(_ date: Date, _ c: City) -> [Date] {
        let start = dayStart(date)
        let jd0 = start.timeIntervalSince1970 / 86400 + 2440587.5 - c.lon / 360
        let guess: [Double] = [5, 6, 12, 15, 18, 19]
        var out: [Date] = []
        for i in 0..<6 {
            let s = sun(jd0 + guess[i] / 24)
            let noon = 12 - s.eqt
            var h = noon
            if i != 2 {
                var angle = 0.833
                if i == 0 { angle = 20 }
                if i == 5 { angle = 18 }
                if i == 3 { angle = -deg(atan(1 / (1 + tan(rad(abs(c.lat - s.decl)))))) }
                let top = -sn(rad(angle)) - sn(rad(s.decl)) * sn(rad(c.lat))
                let x = top / (cs(rad(s.decl)) * cs(rad(c.lat)))
                let off = deg(acos(max(-1, min(1, x)))) / 15
                h = i < 2 ? noon - off : noon + off
            }
            let minutes = (h + c.tz - c.lon / 15) * 60
            let m = i == 1 ? (minutes - 2).rounded(.down) : (minutes + 2).rounded(.up)
            out.append(start.addingTimeInterval(m * 60))
        }
        return out
    }

    /// Terbit bukan waktu salat, jadi tidak dihitung sebagai "berikutnya".
    static func next(_ c: City) -> (name: String, at: Date) {
        let now = cityNow(c)
        for d in 0..<2 {
            let t = times(now.addingTimeInterval(Double(d) * 86400), c)
            for i in 0..<6 where i != 1 && t[i] > now { return (names[i], t[i]) }
        }
        return (names[0], now)
    }
}

// MARK: - Cuaca (Open-Meteo, tanpa kunci)

struct HourForecast: Identifiable {
    let id: Int
    let hour: String
    let temp: Int
    let rain: Int
    let code: Int
    let day: Bool
}

struct WeatherNow {
    var temp = 0.0, feels = 0.0, hum = 0.0, wind = 0.0, high = 0.0, low = 0.0
    var code = 0
    var day = true
    var hours: [HourForecast] = []
    var utcOffset = 7.0

    static func text(_ c: Int) -> String {
        if c == 0 { return "Cerah" }
        if c <= 2 { return "Cerah berawan" }
        if c == 3 { return "Berawan" }
        if c <= 48 { return "Berkabut" }
        if c <= 57 { return "Gerimis" }
        if c <= 67 { return "Hujan" }
        if c <= 77 { return "Salju" }
        if c <= 82 { return "Hujan deras" }
        if c <= 86 { return "Salju" }
        return "Badai petir"
    }
    static func icon(_ c: Int, _ day: Bool) -> String {
        if c <= 1 { return day ? "matahari" : "bulan" }
        if c <= 48 { return "awan" }
        if c <= 94 { return "hujan" }
        return "petir"
    }
}

enum WeatherAPI {
    private struct Reply: Decodable {
        struct Cur: Decodable {
            let temperature_2m: Double, apparent_temperature: Double, relative_humidity_2m: Double, wind_speed_10m: Double
            let weather_code: Int, is_day: Int
        }
        struct Hourly: Decodable {
            let time: [String]
            let temperature_2m: [Double?]
            let precipitation_probability: [Double?]
            let weather_code: [Int?]
            let is_day: [Int?]
        }
        struct Daily: Decodable {
            let temperature_2m_max: [Double?]
            let temperature_2m_min: [Double?]
        }
        let utc_offset_seconds: Double
        let current: Cur
        let hourly: Hourly
        let daily: Daily
    }
    private struct Found: Decodable {
        struct Item: Decodable { let name: String, latitude: Double, longitude: Double }
        let results: [Item]?
    }

    static func load(_ c: City) async throws -> WeatherNow {
        var u = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
        u.queryItems = [
            URLQueryItem(name: "latitude", value: "\(c.lat)"), URLQueryItem(name: "longitude", value: "\(c.lon)"),
            URLQueryItem(name: "timezone", value: "auto"), URLQueryItem(name: "forecast_days", value: "2"), URLQueryItem(name: "forecast_hours", value: "8"),
            URLQueryItem(name: "current", value: "temperature_2m,apparent_temperature,relative_humidity_2m,wind_speed_10m,weather_code,is_day"),
            URLQueryItem(name: "hourly", value: "temperature_2m,precipitation_probability,weather_code,is_day"),
            URLQueryItem(name: "daily", value: "temperature_2m_max,temperature_2m_min")
        ]
        let (raw, _) = try await URLSession.shared.data(from: u.url!)
        let r = try JSONDecoder().decode(Reply.self, from: raw)
        var w = WeatherNow()
        w.temp = r.current.temperature_2m
        w.feels = r.current.apparent_temperature
        w.hum = r.current.relative_humidity_2m
        w.wind = r.current.wind_speed_10m
        w.code = r.current.weather_code
        w.day = r.current.is_day == 1
        w.high = (r.daily.temperature_2m_max.first ?? nil) ?? w.temp
        w.low = (r.daily.temperature_2m_min.first ?? nil) ?? w.temp
        w.utcOffset = r.utc_offset_seconds / 3600
        let h = r.hourly
        let count = [h.time.count, h.temperature_2m.count, h.precipitation_probability.count, h.weather_code.count, h.is_day.count, 8].min() ?? 0
        for i in 0..<count {
            let label = String(h.time[i].suffix(5).prefix(2))
            let t = Int((h.temperature_2m[i] ?? 0).rounded())
            let rain = Int(h.precipitation_probability[i] ?? 0)
            w.hours.append(HourForecast(id: i, hour: label, temp: t, rain: rain, code: h.weather_code[i] ?? 0, day: (h.is_day[i] ?? 1) == 1))
        }
        return w
    }

    static func search(_ q: String) async throws -> [City] {
        var u = URLComponents(string: "https://geocoding-api.open-meteo.com/v1/search")!
        u.queryItems = [URLQueryItem(name: "count", value: "5"), URLQueryItem(name: "language", value: "id"), URLQueryItem(name: "name", value: q)]
        let (raw, _) = try await URLSession.shared.data(from: u.url!)
        let r = try JSONDecoder().decode(Found.self, from: raw)
        return (r.results ?? []).map { City(name: $0.name, lat: $0.latitude, lon: $0.longitude, tz: ($0.longitude / 15).rounded()) }
    }
}

// MARK: - Membaca teks

enum Parse {
    /// Isi tiap kelompok regex, atau nil bila tidak cocok.
    static func match(_ s: String, _ pattern: String) -> [String]? {
        guard let re = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return nil }
        let ns = s as NSString
        guard let m = re.firstMatch(in: s, options: [], range: NSRange(location: 0, length: ns.length)) else { return nil }
        return (0..<m.numberOfRanges).map { i in
            let r = m.range(at: i)
            return r.location == NSNotFound ? "" : ns.substring(with: r)
        }
    }

    /// "telepon Budi 15:30" menjadi tugas dengan pengingat.
    static func task(_ raw: String, day: Date?, now: Date) -> TodoItem {
        let s = raw.trimmingCharacters(in: .whitespaces)
        var t = TodoItem(text: s)
        let cal = Calendar.current
        if let g = match(s, #"^(.*?\S)\s+(?:(?:jam|pukul)\s+)?([01]?\d|2[0-3])[:.]([0-5]\d)$"#), let h = Int(g[2]), let m = Int(g[3]) {
            let base = cal.startOfDay(for: day ?? now)
            var d = cal.date(bySettingHour: h, minute: m, second: 0, of: base) ?? base
            if day == nil && d <= now { d = cal.date(byAdding: .day, value: 1, to: d) ?? d }
            t.text = g[1]
            t.due = d
            t.timed = true
            t.notified = d <= now
        } else if let day = day {
            t.due = cal.startOfDay(for: day)
        }
        return t
    }

    /// "kopi 15rb", "gaji +5jt", "bensin 20.000", "makan 1,5jt". Angka terakhir dianggap nominal.
    static func money(_ s: String, now: Date) -> MoneyItem? {
        guard let g = match(s, #"^(.*?)(\+)?\s*(?:rp\.?\s*)?(\d[\d.,]*)\s*(rb|ribu|k|jt|juta)?\b([^\d]*)$"#) else { return nil }
        var n = g[3].trimmingCharacters(in: CharacterSet(charactersIn: ".,"))
        let unit = g[4].lowercased()
        let grouped = match(n, #"^\d{1,3}([.,]\d{3})+$"#) != nil
        if unit.isEmpty || grouped {
            n = n.replacingOccurrences(of: ".", with: "").replacingOccurrences(of: ",", with: "")
        } else {
            n = n.replacingOccurrences(of: ",", with: ".")
        }
        guard var v = Double(n) else { return nil }
        if unit.hasPrefix("j") { v *= 1_000_000 } else if !unit.isEmpty { v *= 1_000 }
        if v < 1 || v > 1e15 { return nil }
        let words = (g[1] + " " + g[5]).split(separator: " ").joined(separator: " ")
        let income = !g[2].isEmpty || match(words, #"^(gaji|terima|masuk|pemasukan|jual|dapat|bonus)\b"#) != nil
        let label = words.isEmpty ? (income ? "Pemasukan" : "Pengeluaran") : words
        return MoneyItem(text: label, amount: Int(v.rounded()) * (income ? 1 : -1), at: now)
    }

    /// Kalkulator kecil: + - * / dan kurung.
    static func calc(_ s: String) -> Double? {
        let chars = Array(s.replacingOccurrences(of: ",", with: ".").filter { !$0.isWhitespace })
        var i = 0
        func atom() -> Double? {
            guard i < chars.count else { return nil }
            if chars[i] == "-" { i += 1; guard let v = atom() else { return nil }; return -v }
            if chars[i] == "(" {
                i += 1
                guard let v = sum(), i < chars.count, chars[i] == ")" else { return nil }
                i += 1
                return v
            }
            var t = ""
            while i < chars.count, chars[i].isNumber || chars[i] == "." { t.append(chars[i]); i += 1 }
            return Double(t)
        }
        func product() -> Double? {
            guard var v = atom() else { return nil }
            while i < chars.count, chars[i] == "*" || chars[i] == "/" {
                let op = chars[i]
                i += 1
                guard let r = atom() else { return nil }
                if op == "*" { v *= r } else { v /= r }
            }
            return v
        }
        func sum() -> Double? {
            guard var v = product() else { return nil }
            while i < chars.count, chars[i] == "+" || chars[i] == "-" {
                let op = chars[i]
                i += 1
                guard let r = product() else { return nil }
                if op == "+" { v += r } else { v -= r }
            }
            return v
        }
        guard let v = sum(), i == chars.count, v.isFinite else { return nil }
        return v
    }
}
