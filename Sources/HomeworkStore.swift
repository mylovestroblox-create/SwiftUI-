import Foundation

struct Homework: Identifiable, Codable, Hashable {
    var id = UUID()
    var subject: String
    var text: String
    var due: Date
    var done = false
}

struct Grade: Identifiable, Codable, Hashable {
    var id = UUID()
    var subject: String
    var slot: Int
    var date: Date
    var value: Int
}

final class HomeworkStore: ObservableObject {
    @Published var items: [Homework] = [] { didSet { save() } }
    @Published var grades: [Grade] = [] { didSet { saveGrades() } }
    private let key = "homework.v1"
    private let gradesKey = "grades.v1"

    init() {
        if let data = UserDefaults.standard.data(forKey: key),
           let decoded = try? JSONDecoder().decode([Homework].self, from: data) {
            items = decoded
        }
        if let data = UserDefaults.standard.data(forKey: gradesKey),
           let decoded = try? JSONDecoder().decode([Grade].self, from: data) {
            grades = decoded
        }
    }

    func grade(for lesson: Lesson, on day: Date) -> Int? {
        grades.first { $0.subject == lesson.subject && $0.slot == lesson.slot
                       && Calendar.current.isDate($0.date, inSameDayAs: day) }?.value
    }

    /// Нажатие на ту же оценку второй раз снимает её.
    func setGrade(_ value: Int, for lesson: Lesson, on day: Date) {
        if let i = grades.firstIndex(where: { $0.subject == lesson.subject && $0.slot == lesson.slot
                                              && Calendar.current.isDate($0.date, inSameDayAs: day) }) {
            if grades[i].value == value { grades.remove(at: i) } else { grades[i].value = value }
        } else {
            grades.append(Grade(subject: lesson.subject, slot: lesson.slot, date: day, value: value))
        }
    }

    var pendingCount: Int { items.filter { !$0.done }.count }

    func add(_ hw: Homework) { items.append(hw) }

    func toggle(_ hw: Homework) {
        guard let i = items.firstIndex(where: { $0.id == hw.id }) else { return }
        items[i].done.toggle()
    }

    func delete(_ list: [Homework]) {
        let ids = Set(list.map(\.id))
        items.removeAll { ids.contains($0.id) }
    }

    func pending(subject: String, on day: Date) -> [Homework] {
        items.filter { !$0.done && $0.subject == subject && Calendar.current.isDate($0.due, inSameDayAs: day) }
    }

    func pending(subject: String, weekday: Int) -> [Homework] {
        items.filter { !$0.done && $0.subject == subject && Calendar.current.component(.weekday, from: $0.due) == weekday }
    }

    private func saveGrades() {
        if let data = try? JSONEncoder().encode(grades) {
            UserDefaults.standard.set(data, forKey: gradesKey)
        }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(items) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }
}
