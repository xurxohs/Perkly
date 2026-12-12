// «Момент» = событие, у которого известны начало и конец во времени.
// Здесь вся логика «идёт сейчас», «через 40 мин» и окон ленты.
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

    /// Если время окончания не указано, считаем, что момент длится 3 часа.
    static let defaultDuration: TimeInterval = 3 * 60 * 60
    /// «Сейчас» = идёт или начнётся в ближайшие 3 часа.
    static let upcomingHorizon: TimeInterval = 3 * 60 * 60

    func isLive(at now: Date) -> Bool {
        start <= now && now < end
    }

    func isOver(at now: Date) -> Bool {
        end <= now
    }

    func matches(_ window: MomentWindow, now: Date, calendar: Calendar = .current) -> Bool {
        guard !isOver(at: now) else { return false }
        switch window {
        case .now:
            return isLive(at: now) || start.timeIntervalSince(now) <= Self.upcomingHorizon
        case .today:
            return isLive(at: now) || calendar.isDate(start, inSameDayAs: now)
        case .tonight:
            guard let evening = calendar.date(bySettingHour: 18, minute: 0, second: 0, of: now),
                  let nightEnd = calendar.date(byAdding: .hour, value: 11, to: evening) else { return false }
            // Пересекается с интервалом 18:00–05:00.
            return start < nightEnd && end > evening
        case .weekend:
            // Текущие выходные (с этой минуты) или ближайшие следующие.
            let range: DateInterval
            if calendar.isDateInWeekend(now), let current = calendar.dateIntervalOfWeekend(containing: now) {
                range = DateInterval(start: now, end: current.end)
            } else if let next = calendar.nextWeekend(startingAfter: now, direction: .forward) {
                range = next
            } else {
                return false
            }
            return start < range.end && end > range.start
        }
    }

    /// Короткая подпись для бейджа на карточке.
    func badge(now: Date) -> String {
        if isLive(at: now) {
            let left = end.timeIntervalSince(now)
            return left < 60 * 60 ? "Идёт · ещё \(Int(left / 60)) мин" : "Идёт сейчас"
        }
        let until = start.timeIntervalSince(now)
        if until < 60 * 60 {
            return "Через \(max(1, Int(until / 60))) мин"
        }
        if until < 6 * 60 * 60 {
            return "Через \(Int(until / 3600)) ч"
        }
        let formatter = DateFormatter()
        formatter.locale = L10n.locale
        formatter.dateFormat = Calendar.current.isDateInToday(start) ? "HH:mm" : "d MMM, HH:mm"
        return formatter.string(from: start)
    }
}

extension Event {
    /// Начало: день из `date` плюс `startTime` ("19:00"). Без времени берём полдень.
    var timing: MomentTiming? {
        guard let day = eventDate else { return nil }
        let calendar = Calendar.current
        let start = Self.combine(day: day, time: startTime, calendar: calendar)
            ?? calendar.date(bySettingHour: 12, minute: 0, second: 0, of: day)
            ?? day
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
