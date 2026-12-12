// Окна ленты и подписи времени: «Идёт сейчас», «Через 40 мин».
// Какие моменты попадают в окно, решает backend (GET /moments).
import Foundation

enum MomentWindow: String, CaseIterable, Identifiable {
    case now
    case today
    case tonight
    case weekend

    var id: String { rawValue }

    var title: String {
        switch self {
        case .now: return "Сейчас"
        case .today: return "Сегодня"
        case .tonight: return "Вечером"
        case .weekend: return "Выходные"
        }
    }
}

struct MomentTiming {
    let start: Date
    let end: Date
    /// false, если у события не указано время начала: тогда оно идёт весь день.
    var timeKnown: Bool = true

    /// Если время окончания не указано, считаем, что момент длится 3 часа.
    static let defaultDuration: TimeInterval = 3 * 60 * 60

    func isLive(at now: Date) -> Bool {
        start <= now && now < end
    }

    func isOver(at now: Date) -> Bool {
        end <= now
    }

    /// Короткая подпись для бейджа на карточке.
    func badge(now: Date) -> String {
        if isLive(at: now) {
            guard timeKnown else { return "Сегодня" }
            let left = end.timeIntervalSince(now)
            return left < 60 * 60 ? "Идёт · ещё \(Int(left / 60)) мин" : "Идёт сейчас"
        }
        let until = start.timeIntervalSince(now)
        if timeKnown, until < 60 * 60 {
            return "Через \(max(1, Int(until / 60))) мин"
        }
        if timeKnown, until < 6 * 60 * 60 {
            return "Через \(Int(until / 3600)) ч"
        }
        let formatter = DateFormatter()
        formatter.locale = L10n.locale
        if timeKnown {
            formatter.dateFormat = Calendar.current.isDateInToday(start) ? "HH:mm" : "d MMM, HH:mm"
        } else {
            formatter.dateFormat = "d MMM"
        }
        return formatter.string(from: start)
    }
}

extension Event {
    /// Время события на клиенте (для «Моего плана»). Правила те же, что на backend:
    /// день из `date` плюс `startTime`; "00:00" означает «время неизвестно» = весь день.
    var timing: MomentTiming? {
        guard let day = eventDate else { return nil }
        let calendar = Calendar.current
        let dayStart = calendar.startOfDay(for: day)
        guard let start = Self.combine(day: day, time: startTime, calendar: calendar),
              start != dayStart else {
            let end = calendar.date(byAdding: .day, value: 1, to: dayStart) ?? dayStart
            return MomentTiming(start: dayStart, end: end, timeKnown: false)
        }
        var end = endTime.flatMap { Self.combine(day: day, time: $0, calendar: calendar) }
            ?? start.addingTimeInterval(MomentTiming.defaultDuration)
        if end <= start {
            // Вечеринка до утра: окончание на следующий день.
            end = calendar.date(byAdding: .day, value: 1, to: end) ?? start.addingTimeInterval(MomentTiming.defaultDuration)
        }
        return MomentTiming(start: start, end: end)
    }

    private static func combine(day: Date, time: String, calendar: Calendar) -> Date? {
        let parts = time.split(separator: ":").compactMap { Int($0.trimmingCharacters(in: .whitespaces)) }
        guard parts.count >= 2, (0..<24).contains(parts[0]), (0..<60).contains(parts[1]) else { return nil }
        return calendar.date(bySettingHour: parts[0], minute: parts[1], second: 0, of: day)
    }
}
