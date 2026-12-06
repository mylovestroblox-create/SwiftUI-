import Foundation
import SwiftUI

struct Lesson: Identifiable, Hashable {
    let slot: Int
    let subject: String
    let room: String?
    var id: String { "\(slot)-\(subject)" }
    var start: Int { Schedule.starts[slot] }   // минуты от полуночи
    var end: Int { Schedule.ends[slot] }
}

enum DayStatus {
    case dayOff
    case before(Lesson, Int)                 // первый урок, секунд до начала
    case lesson(Lesson, Int, Int, Lesson?)   // урок, осталось, всего, следующий
    case brk(Lesson, Int, Int)               // следующий урок, осталось, всего
    case finished
}

enum Schedule {
    static let starts = [0, 11*60+50, 12*60+40, 13*60+30, 14*60+30, 15*60+20, 16*60+10, 17*60, 17*60+50]
    static let ends   = [0, 12*60+30, 13*60+20, 14*60+10, 15*60+10, 16*60, 16*60+50, 17*60+40, 18*60+30]

    static let dayNames = [2: "Понедельник", 3: "Вторник", 4: "Среда", 5: "Четверг", 6: "Пятница"]
    static let shortNames = [2: "Пн", 3: "Вт", 4: "Ср", 5: "Чт", 6: "Пт"]

    private static func L(_ s: Int, _ n: String, _ r: String? = "36") -> Lesson {
        Lesson(slot: s, subject: n, room: r)
    }

    // Ключ: weekday по Calendar (2 = понедельник ... 6 = пятница)
    static let week: [Int: [Lesson]] = [
        2: [L(1,"Разговор о важном"), L(2,"География","46"), L(3,"Литература"), L(4,"Алгебра"),
            L(5,"История"), L(6,"Русский язык"), L(7,"Труд"), L(8,"Труд")],
        3: [L(1,"История","29"), L(2,"Родная литература","43"), L(3,"Русский язык","43"),
            L(4,"ИЗО"), L(5,"Геометрия"), L(6,"Музыка","22")],
        4: [L(2,"География","46"), L(3,"История","36"), L(4,"Английский язык"),
            L(5,"Русский язык"), L(6,"Родной язык"), L(7,"Физкультура"), L(8,"Физкультура")],
        5: [L(1,"Английский язык","45"), L(2,"Биология","45"), L(3,"Физика","29а"),
            L(4,"Физика","29а"), L(5,"Вероятность и статистика"), L(6,"Алгебра")],
        6: [L(1,"Английский язык","11"), L(2,"Литература","36"), L(3,"Алгебра"),
            L(4,"Геометрия"), L(5,"Русский язык"), L(6,"Информатика","25")]
    ]

    static var allSubjects: [String] {
        Array(Set(week.values.flatMap { $0.map(\.subject) })).sorted()
    }

    static func hm(_ minutes: Int) -> String {
        String(format: "%d:%02d", minutes / 60, minutes % 60)
    }

    static func secondsOfDay(_ d: Date) -> Int {
        let c = Calendar.current.dateComponents([.hour, .minute, .second], from: d)
        return (c.hour ?? 0) * 3600 + (c.minute ?? 0) * 60 + (c.second ?? 0)
    }

    static func status(at date: Date) -> DayStatus {
        let wd = Calendar.current.component(.weekday, from: date)
        guard let lessons = week[wd], let first = lessons.first, let last = lessons.last else { return .dayOff }
        let sod = secondsOfDay(date)
        if sod >= last.end * 60 { return .finished }
        if sod < first.start * 60 { return .before(first, first.start * 60 - sod) }
        for (i, l) in lessons.enumerated() {
            if sod >= l.start * 60 && sod < l.end * 60 {
                let next = i + 1 < lessons.count ? lessons[i + 1] : nil
                return .lesson(l, l.end * 60 - sod, (l.end - l.start) * 60, next)
            }
            if i + 1 < lessons.count {
                let n = lessons[i + 1]
                if sod >= l.end * 60 && sod < n.start * 60 {
                    return .brk(n, n.start * 60 - sod, (n.start - l.end) * 60)
                }
            }
        }
        return .finished
    }

    /// Какой день показывать: сегодня, пока идут уроки, иначе ближайший учебный.
    static func displayDay(at date: Date) -> (date: Date, lessons: [Lesson], isToday: Bool) {
        let cal = Calendar.current
        let wd = cal.component(.weekday, from: date)
        if let l = week[wd], let last = l.last, secondsOfDay(date) < last.end * 60 {
            return (date, l, true)
        }
        for offset in 1...7 {
            if let d = cal.date(byAdding: .day, value: offset, to: date),
               let l = week[cal.component(.weekday, from: d)] {
                return (d, l, false)
            }
        }
        return (date, [], false)
    }

    /// Ближайшая дата (после сегодня), когда будет урок по предмету.
    static func nextDate(for subject: String, after date: Date = Date()) -> Date {
        let cal = Calendar.current
        for offset in 1...14 {
            if let d = cal.date(byAdding: .day, value: offset, to: date),
               let l = week[cal.component(.weekday, from: d)],
               l.contains(where: { $0.subject == subject }) {
                return cal.startOfDay(for: d)
            }
        }
        return cal.startOfDay(for: date)
    }

    static func style(_ subject: String) -> (symbol: String, color: Color) {
        switch subject {
        case "Разговор о важном": return ("bubble.left.and.bubble.right.fill", .orange)
        case "География": return ("globe.europe.africa.fill", .teal)
        case "Литература", "Родная литература": return ("book.fill", .purple)
        case "Алгебра", "Геометрия", "Вероятность и статистика": return ("function", .blue)
        case "История": return ("building.columns.fill", .brown)
        case "Русский язык", "Родной язык": return ("character.book.closed.fill", .red)
        case "Английский язык": return ("textformat.abc", .indigo)
        case "Труд": return ("hammer.fill", .gray)
        case "ИЗО": return ("paintpalette.fill", .pink)
        case "Музыка": return ("music.note", .pink)
        case "Физкультура": return ("figure.run", .green)
        case "Биология": return ("leaf.fill", .green)
        case "Физика": return ("atom", .cyan)
        case "Информатика": return ("desktopcomputer", .yellow)
        default: return ("book", .gray)
        }
    }

    /// Формат обратного отсчёта: меньше 10 минут: м:сс, иначе минуты.
    static func countdown(_ s: Int) -> String {
        if s < 600 { return String(format: "%d:%02d", s / 60, s % 60) }
        let mins = (s + 59) / 60
        if mins >= 60 { return String(format: "%d ч %02d мин", mins / 60, mins % 60) }
        return "\(mins) мин"
    }
}
