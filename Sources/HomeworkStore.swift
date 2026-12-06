import Foundation

struct Homework: Identifiable, Codable, Hashable {
    var id = UUID()
    var subject: String
    var text: String
    var due: Date
    var done = false
}

final class HomeworkStore: ObservableObject {
    @Published var items: [Homework] = [] { didSet { save() } }
    private let key = "homework.v1"

    init() {
        if let data = UserDefaults.standard.data(forKey: key),
           let decoded = try? JSONDecoder().decode([Homework].self, from: data) {
            items = decoded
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

    private func save() {
        if let data = try? JSONEncoder().encode(items) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }
}
