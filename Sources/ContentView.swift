import SwiftUI

struct ContentView: View {
    @StateObject private var store = HomeworkStore()

    var body: some View {
        TabView {
            TodayView()
                .tabItem { Label("Сегодня", systemImage: "clock.fill") }
            WeekView()
                .tabItem { Label("Неделя", systemImage: "calendar") }
            HomeworkView()
                .tabItem { Label("Домашка", systemImage: "checklist") }
                .badge(store.pendingCount)
        }
        .environmentObject(store)
        .tint(.indigo)
    }
}

// MARK: - Сегодня

struct TodayView: View {
    @EnvironmentObject var store: HomeworkStore
    @State private var target: LessonTarget?

    var body: some View {
        NavigationStack {
            TimelineView(.periodic(from: .now, by: 1)) { ctx in
                content(now: ctx.date)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Расписание")
            .sheet(item: $target) { LessonDetailView(target: $0) }
        }
    }

    private func content(now: Date) -> some View {
        let status = Schedule.status(at: now)
        let day = Schedule.displayDay(at: now)
        let sod = Schedule.secondsOfDay(now)
        let nextID = day.isToday ? day.lessons.first(where: { sod < $0.start * 60 })?.id : day.lessons.first?.id
        let wd = Calendar.current.component(.weekday, from: day.date)

        return ScrollView {
            VStack(spacing: 22) {
                HeroCard(status: status)

                VStack(alignment: .leading, spacing: 10) {
                    Text(day.isToday ? "Сегодня · \(Schedule.dayNames[wd] ?? "")" : "Далее · \(Schedule.dayNames[wd] ?? "")")
                        .font(.headline)
                        .padding(.horizontal, 4)

                    ForEach(day.lessons) { lesson in
                        let phase: LessonPhase = {
                            guard day.isToday else { return lesson.id == nextID ? .next : .normal }
                            if sod >= lesson.end * 60 { return .past }
                            if sod >= lesson.start * 60 { return .current }
                            return lesson.id == nextID ? .next : .normal
                        }()
                        LessonRow(lesson: lesson, phase: phase,
                                  homework: store.pending(subject: lesson.subject, on: day.date),
                                  grade: store.grade(for: lesson, on: day.date))
                            .onTapGesture { target = LessonTarget(lesson: lesson, date: day.date) }
                    }
                }
            }
            .padding(16)
        }
    }
}

struct HeroCard: View {
    let status: DayStatus

    var body: some View {
        let info = hero
        VStack(alignment: .leading, spacing: 6) {
            Text(info.caption)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white.opacity(0.85))
            Text(info.big)
                .font(.system(size: 60, weight: .bold, design: .rounded))
                .monospacedDigit()
                .minimumScaleFactor(0.5)
                .lineLimit(1)
                .foregroundStyle(.white)
            Text(info.sub)
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.9))
            if let p = info.progress {
                ProgressView(value: min(max(p, 0), 1))
                    .tint(.white)
                    .padding(.top, 8)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .background(
            LinearGradient(colors: info.colors, startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: 28, style: .continuous)
        )
        .shadow(color: info.colors[0].opacity(0.35), radius: 14, y: 8)
    }

    private struct Info {
        var caption: String
        var big: String
        var sub: String
        var progress: Double?
        var colors: [Color]
    }

    private func roomText(_ l: Lesson) -> String { l.room.map { ", каб. \($0)" } ?? "" }

    private var hero: Info {
        switch status {
        case .dayOff:
            return Info(caption: "Выходной", big: "Отдых", sub: "Уроков сегодня нет",
                        progress: nil, colors: [.blue, .indigo])
        case .before(let first, let s):
            return Info(caption: "До начала уроков", big: Schedule.countdown(s),
                        sub: "Первый урок: \(first.subject) в \(Schedule.hm(first.start))\(roomText(first))",
                        progress: nil, colors: [.indigo, .purple])
        case .lesson(let l, let rem, let total, let next):
            let tail = next.map { " · дальше \($0.subject)" } ?? " · последний урок"
            return Info(caption: "Идёт урок · \(l.subject)", big: Schedule.countdown(rem),
                        sub: "до звонка\(tail)",
                        progress: 1 - Double(rem) / Double(total), colors: [.green, .teal])
        case .brk(let n, let rem, let total):
            return Info(caption: "Перемена", big: Schedule.countdown(rem),
                        sub: "до звонка · \(n.subject)\(roomText(n))",
                        progress: 1 - Double(rem) / Double(total), colors: [.orange, .pink])
        case .finished:
            return Info(caption: "Уроки закончились", big: "Свобода", sub: "Хорошего вечера",
                        progress: nil, colors: [Color(.systemGray), .blue])
        }
    }
}

enum LessonPhase { case past, current, next, normal }

struct LessonRow: View {
    let lesson: Lesson
    let phase: LessonPhase
    let homework: [Homework]
    var grade: Int? = nil

    var body: some View {
        let st = Schedule.style(lesson.subject)
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .trailing, spacing: 2) {
                Text(Schedule.hm(lesson.start)).font(.subheadline.weight(.bold))
                Text(Schedule.hm(lesson.end)).font(.caption).foregroundStyle(.secondary)
            }
            .monospacedDigit()
            .frame(width: 48, alignment: .trailing)

            RoundedRectangle(cornerRadius: 2).fill(st.color).frame(width: 4)

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(lesson.subject).font(.body.weight(.semibold))
                    Spacer(minLength: 8)
                    if let r = lesson.room {
                        Text("каб. \(r)")
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 8).padding(.vertical, 3)
                            .background(st.color.opacity(0.15), in: Capsule())
                            .foregroundStyle(st.color)
                    }
                    if let g = grade { GradeBadge(value: g) }
                }
                if phase == .current {
                    Text("Идёт сейчас").font(.caption.weight(.semibold)).foregroundStyle(.green)
                } else if phase == .next {
                    Text("Следующий").font(.caption.weight(.semibold)).foregroundStyle(.blue)
                }
                ForEach(homework) { hw in
                    Label(hw.text, systemImage: "pencil.and.list.clipboard")
                        .font(.caption)
                        .foregroundStyle(.orange)
                        .lineLimit(2)
                }
            }
        }
        .padding(12)
        .opacity(phase == .past ? 0.45 : 1)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(phase == .current ? Color.green : (phase == .next ? Color.blue.opacity(0.6) : .clear), lineWidth: 2)
        )
    }
}

// MARK: - Неделя

struct WeekView: View {
    @EnvironmentObject var store: HomeworkStore
    @State private var target: LessonTarget?

    /// Дата выбранного дня в текущей неделе (Пн-Пт).
    private func date(for weekday: Int) -> Date {
        let cal = Calendar.current
        let today = Date()
        let wd = cal.component(.weekday, from: today)
        let mondayOffset = wd == 1 ? -6 : 2 - wd
        return cal.date(byAdding: .day, value: mondayOffset + (weekday - 2), to: today) ?? today
    }
    @State private var selected: Int = {
        let wd = Calendar.current.component(.weekday, from: Date())
        return (2...6).contains(wd) ? wd : 2
    }()

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    Picker("День", selection: $selected) {
                        ForEach(2...6, id: \.self) { d in
                            Text(Schedule.shortNames[d] ?? "").tag(d)
                        }
                    }
                    .pickerStyle(.segmented)

                    ForEach(Schedule.week[selected] ?? []) { lesson in
                        LessonRow(lesson: lesson, phase: .normal,
                                  homework: store.pending(subject: lesson.subject, weekday: selected),
                                  grade: store.grade(for: lesson, on: date(for: selected)))
                            .onTapGesture { target = LessonTarget(lesson: lesson, date: date(for: selected)) }
                    }
                }
                .padding(16)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle(Schedule.dayNames[selected] ?? "Неделя")
            .sheet(item: $target) { LessonDetailView(target: $0) }
        }
    }
}

// MARK: - Домашка

struct HomeworkView: View {
    @EnvironmentObject var store: HomeworkStore
    @State private var showAdd = false

    private var active: [Homework] { store.items.filter { !$0.done }.sorted { $0.due < $1.due } }
    private var done: [Homework] { store.items.filter { $0.done }.sorted { $0.due > $1.due } }

    var body: some View {
        NavigationStack {
            List {
                if store.items.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "checkmark.seal.fill").font(.system(size: 44)).foregroundStyle(.green)
                        Text("Заданий нет").font(.headline)
                        Text("Нажмите «+», чтобы добавить домашку").font(.subheadline).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 40)
                    .listRowBackground(Color.clear)
                }
                if !active.isEmpty {
                    Section("К выполнению") {
                        ForEach(active) { HomeworkRow(hw: $0) }
                            .onDelete { idx in store.delete(idx.map { active[$0] }) }
                    }
                }
                if !done.isEmpty {
                    Section("Сделано") {
                        ForEach(done) { HomeworkRow(hw: $0) }
                            .onDelete { idx in store.delete(idx.map { done[$0] }) }
                    }
                }
            }
            .navigationTitle("Домашка")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button { showAdd = true } label: { Image(systemName: "plus.circle.fill") }
                }
            }
            .sheet(isPresented: $showAdd) { AddHomeworkView() }
        }
    }
}

struct HomeworkRow: View {
    @EnvironmentObject var store: HomeworkStore
    let hw: Homework

    private var dueText: String {
        let cal = Calendar.current
        if cal.isDateInToday(hw.due) { return "Сегодня" }
        if cal.isDateInTomorrow(hw.due) { return "Завтра" }
        let f = DateFormatter()
        f.locale = Locale(identifier: "ru_RU")
        f.dateFormat = "EEE, d MMM"
        return f.string(from: hw.due)
    }

    private var overdue: Bool { !hw.done && hw.due < Calendar.current.startOfDay(for: Date()) }

    var body: some View {
        let st = Schedule.style(hw.subject)
        HStack(spacing: 12) {
            Button { withAnimation { store.toggle(hw) } } label: {
                Image(systemName: hw.done ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(hw.done ? .green : st.color)
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 3) {
                Text(hw.subject).font(.subheadline.weight(.semibold)).foregroundStyle(st.color)
                Text(hw.text).strikethrough(hw.done).foregroundStyle(hw.done ? .secondary : .primary)
                Text(overdue ? "Просрочено · \(dueText)" : "К \(dueText)")
                    .font(.caption)
                    .foregroundStyle(overdue ? .red : .secondary)
            }
        }
        .padding(.vertical, 4)
    }
}

struct AddHomeworkView: View {
    @EnvironmentObject var store: HomeworkStore
    @Environment(\.dismiss) private var dismiss

    @State private var subject = Schedule.allSubjects.first ?? ""
    @State private var text = ""
    @State private var due = Schedule.nextDate(for: Schedule.allSubjects.first ?? "")

    var body: some View {
        NavigationStack {
            Form {
                Section("Предмет") {
                    Picker("Предмет", selection: $subject) {
                        ForEach(Schedule.allSubjects, id: \.self) { Text($0).tag($0) }
                    }
                }
                Section("Что задали") {
                    TextField("Например, №245, стр. 60", text: $text, axis: .vertical)
                        .lineLimit(2...6)
                }
                Section {
                    DatePicker("Срок", selection: $due, displayedComponents: .date)
                        .environment(\.locale, Locale(identifier: "ru_RU"))
                } footer: {
                    Text("По умолчанию срок ставится на ближайший урок по этому предмету.")
                }
            }
            .onChange(of: subject) { new in due = Schedule.nextDate(for: new) }
            .navigationTitle("Новое задание")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Отмена") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Добавить") {
                        store.add(Homework(subject: subject, text: text.trimmingCharacters(in: .whitespacesAndNewlines), due: due))
                        dismiss()
                    }
                    .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

// MARK: - Оценка и задание по уроку

struct GradeBadge: View {
    let value: Int

    static func color(_ v: Int) -> Color {
        switch v {
        case 5: return .green
        case 4: return .teal
        case 3: return .orange
        default: return .red
        }
    }

    var body: some View {
        Text("\(value)")
            .font(.subheadline.weight(.bold))
            .foregroundStyle(.white)
            .frame(width: 26, height: 26)
            .background(GradeBadge.color(value), in: Circle())
    }
}

struct LessonTarget: Identifiable {
    let lesson: Lesson
    let date: Date
    var id: String { "\(lesson.id)-\(Int(Calendar.current.startOfDay(for: date).timeIntervalSince1970))" }
}

struct LessonDetailView: View {
    @EnvironmentObject var store: HomeworkStore
    @Environment(\.dismiss) private var dismiss

    let target: LessonTarget
    @State private var text = ""
    @State private var due: Date

    init(target: LessonTarget) {
        self.target = target
        _due = State(initialValue: Schedule.nextDate(for: target.lesson.subject, after: target.date))
    }

    private var current: Int? { store.grade(for: target.lesson, on: target.date) }
    private var trimmed: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var existing: [Homework] {
        store.items.filter { !$0.done && $0.subject == target.lesson.subject }.sorted { $0.due < $1.due }
    }

    private var dateText: String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ru_RU")
        f.dateFormat = "EEEE, d MMMM"
        return f.string(from: target.date)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Оценка") {
                    HStack(spacing: 12) {
                        ForEach([2, 3, 4, 5], id: \.self) { v in
                            let selected = current == v
                            Button {
                                store.setGrade(v, for: target.lesson, on: target.date)
                            } label: {
                                Text("\(v)")
                                    .font(.title2.weight(.bold))
                                    .frame(maxWidth: .infinity, minHeight: 52)
                                    .foregroundStyle(selected ? .white : GradeBadge.color(v))
                                    .background(selected ? GradeBadge.color(v) : GradeBadge.color(v).opacity(0.15),
                                                in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                            }
                            .buttonStyle(.borderless)
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section("Задали на дом") {
                    TextField("Например, №245, стр. 60", text: $text, axis: .vertical)
                        .lineLimit(2...5)
                    DatePicker("Срок", selection: $due, displayedComponents: .date)
                        .environment(\.locale, Locale(identifier: "ru_RU"))
                    Button {
                        store.add(Homework(subject: target.lesson.subject, text: trimmed, due: due))
                        text = ""
                    } label: {
                        Label("Добавить задание", systemImage: "plus.circle.fill")
                    }
                    .disabled(trimmed.isEmpty)
                }

                if !existing.isEmpty {
                    Section("Уже записано по предмету") {
                        ForEach(existing) { HomeworkRow(hw: $0) }
                    }
                }
            }
            .navigationTitle(target.lesson.subject)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Готово") { dismiss() } }
            }
            .safeAreaInset(edge: .top, spacing: 0) {
                Text(dateText.capitalized)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                    .background(.bar)
            }
        }
        .presentationDetents([.large])
    }
}
