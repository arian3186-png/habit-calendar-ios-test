import Foundation

/// Календарный день без привязки к времени суток и смещениям часовых поясов.
struct DayKey: Hashable, Comparable, Codable, Sendable, Identifiable {
    let year: Int
    let month: Int
    let day: Int

    var id: Int { compactInt }

    /// Компактное числовое представление вида YYYYMMDD для сортировки и индексации.
    var compactInt: Int {
        year * 10_000 + month * 100 + day
    }

    /// Строковое представление вида YYYY-MM-DD.
    var isoString: String {
        String(format: "%04d-%02d-%02d", year, month, day)
    }

    static func < (lhs: DayKey, rhs: DayKey) -> Bool {
        lhs.compactInt < rhs.compactInt
    }

    static func from(compactInt: Int) -> DayKey? {
        guard compactInt >= 1900_01_01, compactInt <= 9999_12_31 else { return nil }
        let year = compactInt / 10_000
        let month = (compactInt / 100) % 100
        let day = compactInt % 100
        return validated(year: year, month: month, day: day)
    }

    static func from(isoString: String) -> DayKey? {
        let parts = isoString.split(separator: "-")
        guard parts.count == 3,
              let year = Int(parts[0]),
              let month = Int(parts[1]),
              let day = Int(parts[2]) else {
            return nil
        }
        return validated(year: year, month: month, day: day)
    }

    private static func validated(year: Int, month: Int, day: Int) -> DayKey? {
        guard (1...12).contains(month), (1...31).contains(day) else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .gmt
        let components = DateComponents(year: year, month: month, day: day)
        guard let date = calendar.date(from: components) else { return nil }
        let resolved = calendar.dateComponents([.year, .month, .day], from: date)
        guard resolved.year == year, resolved.month == month, resolved.day == day else {
            return nil
        }
        return DayKey(year: year, month: month, day: day)
    }
}
