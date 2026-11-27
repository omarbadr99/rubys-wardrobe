import SwiftData
import SwiftUI

/// One tab in a `TabRow`.
struct TabItem<ID: Hashable>: Identifiable {
    let id: ID
    let title: String
}

/// A row of underlined text tabs. Centred when they fit, scrolls sideways
/// when they don't, and keeps the selected tab in view.
struct TabRow<ID: Hashable>: View {
    let tabs: [TabItem<ID>]
    @Binding var selection: ID
    var spacing: CGFloat = 22

    var body: some View {
        GeometryReader { geo in
            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: spacing) {
                        ForEach(tabs) { tab in
                            TextTab(title: tab.title, selected: tab.id == selection) {
                                withAnimation(.easeOut(duration: 0.15)) { selection = tab.id }
                            }
                            .id(tab.id)
                        }
                    }
                    .padding(.horizontal, Theme.gutter)
                    .frame(minWidth: geo.size.width)
                }
                .onAppear { proxy.scrollTo(selection, anchor: .center) }
                .onChange(of: selection) { _, id in
                    withAnimation(.easeOut(duration: 0.2)) { proxy.scrollTo(id, anchor: .center) }
                }
            }
        }
        .frame(height: 44)
    }
}

/// A search field, 44 points tall, with a hairline under it. Anything after
/// the text field (colour tag, filters, close) goes in `trailing`.
struct SearchField<Trailing: View>: View {
    @Binding var text: String
    var placeholder = "Search by brand or category"
    var focus: FocusState<Bool>.Binding? = nil
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass").font(.system(size: 16, weight: .light)).foregroundStyle(Theme.muted)
            field
                .font(.system(size: 15))
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
            trailing
        }
        .frame(minHeight: 44)
        .overlay(alignment: .bottom) { Rectangle().fill(Theme.line).frame(height: 1) }
        .padding(.horizontal, Theme.gutter)
    }

    @ViewBuilder private var field: some View {
        if let focus {
            TextField(placeholder, text: $text).focused(focus)
        } else {
            TextField(placeholder, text: $text)
        }
    }
}

/// A faint flat lay (top, trousers, shoes, bag) drawn where the pieces
/// would sit on the canvas. Used on the empty canvas and empty days.
struct OutfitSilhouette: View {
    var opacity: Double = 0.07

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let side = w * CanvasMetrics.pieceShare
            ZStack {
                Image(systemName: "tshirt.fill").resizable().scaledToFit()
                    .frame(width: side * 1.05)
                    .position(x: w * 0.5, y: h * 0.22)
                Trousers()
                    .frame(width: side * 0.62, height: side * 1.05)
                    .position(x: w * 0.5, y: h * 0.54)
                Image(systemName: "shoe.fill").resizable().scaledToFit()
                    .frame(width: side * 0.62)
                    .position(x: w * 0.26, y: h * 0.84)
                Image(systemName: "handbag.fill").resizable().scaledToFit()
                    .frame(width: side * 0.58)
                    .position(x: w * 0.74, y: h * 0.8)
            }
            .foregroundStyle(Theme.ink.opacity(opacity))
        }
    }
}

/// A plain pair of trousers, for the silhouette.
struct Trousers: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX + r.width * 0.08, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX - r.width * 0.08, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.midX + r.width * 0.06, y: r.maxY))
        p.addLine(to: CGPoint(x: r.midX, y: r.minY + r.height * 0.28))
        p.addLine(to: CGPoint(x: r.midX - r.width * 0.06, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX, y: r.maxY))
        p.closeSubpath()
        return p
    }
}

/// Month maths shared by the calendar and the save sheet. Weeks start on Monday.
enum MonthGrid {
    static var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.firstWeekday = 2
        return c
    }

    static let weekdayLetters = ["M", "T", "W", "T", "F", "S", "S"]

    static func start(of date: Date) -> Date {
        calendar.dateInterval(of: .month, for: date)?.start ?? date.startOfDay
    }

    /// Leading blanks, then every day of the month.
    static func cells(for month: Date) -> [Date?] {
        let cal = calendar
        guard let range = cal.range(of: .day, in: .month, for: month) else { return [] }
        let weekday = cal.component(.weekday, from: month)
        let leading = (weekday - cal.firstWeekday + 7) % 7
        let days = range.compactMap { cal.date(byAdding: .day, value: $0 - 1, to: month) }
        return Array(repeating: nil, count: leading) + days
    }

    static func rows(for month: Date) -> Int {
        (cells(for: month).count + 6) / 7
    }

    static func shift(_ month: Date, by months: Int) -> Date {
        calendar.date(byAdding: .month, value: months, to: month) ?? month
    }
}

/// When she started: the day her first piece was added. The calendar does
/// not go back before that month, and earlier days cannot be planned.
enum Joined {
    static let key = "joinedAt"

    static var date: Date {
        let t = UserDefaults.standard.double(forKey: key)
        return t > 0 ? Date(timeIntervalSince1970: t).startOfDay : Date().startOfDay
    }

    static var month: Date { MonthGrid.start(of: date) }

    static func allows(_ day: Date) -> Bool { day.startOfDay >= date }

    /// Called at launch and after a restore: the earliest of what is stored,
    /// her first piece, any planned day, and today.
    @MainActor
    static func update(_ context: ModelContext) {
        var firstItem = FetchDescriptor<Item>(sortBy: [SortDescriptor(\.createdAt)])
        firstItem.fetchLimit = 1
        let itemDate = (try? context.fetch(firstItem))?.first?.createdAt
        let lookDays = ((try? context.fetch(FetchDescriptor<Look>())) ?? []).compactMap(\.day)
        let stored = UserDefaults.standard.double(forKey: key)
        let candidates = [itemDate, lookDays.min(), stored > 0 ? Date(timeIntervalSince1970: stored) : nil, Date()]
        if let earliest = candidates.compactMap({ $0 }).min() {
            UserDefaults.standard.set(earliest.startOfDay.timeIntervalSince1970, forKey: key)
        }
    }
}

/// "‹  DECEMBER 2026  ›" with 44 point arrows. Tap the month to jump.
struct MonthHeader: View {
    let month: Date
    var minMonth: Date? = nil
    var onTitle: (() -> Void)? = nil
    var onShift: (Int) -> Void

    private var atStart: Bool { minMonth.map { month <= $0 } ?? false }

    var body: some View {
        HStack(spacing: 0) {
            IconButton(systemName: "chevron.left", label: "Previous month") { onShift(-1) }
                .disabled(atStart)
                .opacity(atStart ? 0.2 : 1)
            Spacer(minLength: 0)
            if let onTitle {
                Button(action: onTitle) {
                    HStack(spacing: 6) {
                        Caps(month.formatted(.dateTime.month(.wide).year()), size: 11, weight: .semibold)
                        Image(systemName: "chevron.down").font(.system(size: 10, weight: .regular)).foregroundStyle(Theme.ink)
                    }
                    .padding(.horizontal, 12)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Choose month")
            } else {
                Caps(month.formatted(.dateTime.month(.wide).year()), size: 11, weight: .semibold)
            }
            Spacer(minLength: 0)
            IconButton(systemName: "chevron.right", label: "Next month") { onShift(1) }
        }
    }
}

/// Tap the month title: pick a year with the arrows, then a month.
struct MonthYearSheet: View {
    let selected: Date
    let minMonth: Date
    var onPick: (Date) -> Void

    @State private var year: Int
    private let cal = MonthGrid.calendar

    init(selected: Date, minMonth: Date, onPick: @escaping (Date) -> Void) {
        self.selected = selected
        self.minMonth = minMonth
        self.onPick = onPick
        _year = State(initialValue: MonthGrid.calendar.component(.year, from: selected))
    }

    private var minYear: Int { cal.component(.year, from: minMonth) }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                IconButton(systemName: "chevron.left", label: "Previous year") { year -= 1 }
                    .disabled(year <= minYear)
                    .opacity(year <= minYear ? 0.2 : 1)
                Spacer(minLength: 0)
                Caps(String(year), size: 13, weight: .semibold)
                Spacer(minLength: 0)
                IconButton(systemName: "chevron.right", label: "Next year") { year += 1 }
            }
            .padding(.horizontal, Theme.gutter - 12)
            .padding(.top, 24)

            let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 3)
            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(1...12, id: \.self) { m in
                    let date = cal.date(from: DateComponents(year: year, month: m, day: 1)) ?? selected
                    let isSelected = cal.isDate(date, equalTo: selected, toGranularity: .month)
                    let isNow = cal.isDate(date, equalTo: Date(), toGranularity: .month)
                    let allowed = date >= minMonth
                    Button { onPick(date) } label: {
                        Caps(cal.shortMonthSymbols[m - 1], size: 11, weight: isSelected ? .semibold : .regular,
                             color: isSelected ? .white : Theme.ink)
                            .frame(maxWidth: .infinity)
                            .frame(height: 52)
                            .background(isSelected ? Theme.ink : Color.clear)
                            .overlay(Rectangle().stroke(isNow && !isSelected ? Theme.ink : Theme.line, lineWidth: 1))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(!allowed)
                    .opacity(allowed ? 1 : 0.25)
                }
            }
            .padding(.horizontal, Theme.gutter)
            .padding(.top, 12)

            Spacer(minLength: 0)
            StickyFooter {
                Button("This month") { onPick(MonthGrid.start(of: Date())) }
                    .buttonStyle(SharpButtonStyle(kind: .secondary))
            }
        }
        .background(Theme.bg)
    }
}

/// The weekday letters over a 7-column grid.
struct WeekdayLetters: View {
    var body: some View {
        HStack(spacing: 0) {
            ForEach(MonthGrid.weekdayLetters.indices, id: \.self) { i in
                Caps(MonthGrid.weekdayLetters[i], size: 9, color: Theme.muted).frame(maxWidth: .infinity)
            }
        }
        .frame(height: 24)
    }
}

/// A small month to pick a day in (the save sheet). Tap a day to pick it,
/// tap it again to clear. Swipe sideways to change month.
struct MonthPicker: View {
    @Binding var selection: Date?
    @State private var month: Date
    @Query private var looks: [Look]

    init(selection: Binding<Date?>) {
        _selection = selection
        _month = State(initialValue: MonthGrid.start(of: selection.wrappedValue ?? Date()))
    }

    var body: some View {
        VStack(spacing: 4) {
            MonthHeader(month: month, minMonth: Joined.month, onShift: { shift($0) })
            WeekdayLetters()
            let cells = MonthGrid.cells(for: month)
            let planned = Set(looks.byDay.keys)
            let columns = Array(repeating: GridItem(.flexible(), spacing: 0), count: 7)
            LazyVGrid(columns: columns, spacing: 2) {
                ForEach(Array(cells.enumerated()), id: \.offset) { _, day in
                    if let day {
                        let on = selection.map { MonthGrid.calendar.isDate($0, inSameDayAs: day) } ?? false
                        let today = MonthGrid.calendar.isDateInToday(day)
                        let allowed = Joined.allows(day)
                        Button { selection = on ? nil : day.startOfDay } label: {
                            Text(day.formatted(.dateTime.day()))
                                .font(.system(size: 14, weight: today ? .semibold : .regular))
                                .foregroundStyle(on ? Color.white : (allowed ? Theme.ink : Theme.line))
                                .frame(width: 40, height: 40)
                                .background(on ? Theme.ink : Color.clear)
                                .overlay(Rectangle().stroke(today && !on ? Theme.line : Color.clear, lineWidth: 1))
                                .overlay(alignment: .bottom) {
                                    // A day that already has a look.
                                    if planned.contains(day.startOfDay) {
                                        Rectangle().fill(on ? Color.white : Theme.ink).frame(width: 4, height: 4).padding(.bottom, 5)
                                    }
                                }
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .disabled(!allowed)
                    } else {
                        Color.clear.frame(height: 44)
                    }
                }
            }
        }
        .contentShape(Rectangle())
        .gesture(monthSwipe { shift($0) })
    }

    private func shift(_ by: Int) {
        let next = MonthGrid.shift(month, by: by)
        guard next >= Joined.month else { return }
        withAnimation(.easeOut(duration: 0.2)) { month = next }
    }
}

/// A sideways swipe: left for the next month, right for the previous one.
func monthSwipe(_ onShift: @escaping (Int) -> Void) -> some Gesture {
    DragGesture(minimumDistance: 24)
        .onEnded { value in
            let dx = value.translation.width
            guard abs(dx) > 50, abs(dx) > abs(value.translation.height) * 1.5 else { return }
            onShift(dx < 0 ? 1 : -1)
        }
}

/// A short sheet with a title, a line and up to three stacked choices.
struct ChoiceSheet: View {
    struct Choice: Identifiable {
        let id = UUID()
        let title: String
        var kind: SharpButtonStyle.Kind = .secondary
        let action: () -> Void
    }

    let title: String
    var message: String?
    let choices: [Choice]

    var body: some View {
        VStack(spacing: 12) {
            Caps(title, size: 12, weight: .semibold).padding(.top, 28)
            if let message {
                Text(message)
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.muted)
                    .multilineTextAlignment(.center)
            }
            Spacer(minLength: 8)
            ForEach(choices) { choice in
                Button(choice.title, action: choice.action).buttonStyle(SharpButtonStyle(kind: choice.kind))
            }
        }
        .padding(.horizontal, Theme.gutter)
        .padding(.bottom, 16)
    }
}
