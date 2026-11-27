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

/// "‹  DECEMBER 2026  ›" with 44 point arrows.
struct MonthHeader: View {
    let month: Date
    var onShift: (Int) -> Void

    var body: some View {
        HStack(spacing: 0) {
            IconButton(systemName: "chevron.left", label: "Previous month") { onShift(-1) }
            Spacer(minLength: 0)
            Caps(month.formatted(.dateTime.month(.wide).year()), size: 11, weight: .semibold)
            Spacer(minLength: 0)
            IconButton(systemName: "chevron.right", label: "Next month") { onShift(1) }
        }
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

    init(selection: Binding<Date?>) {
        _selection = selection
        _month = State(initialValue: MonthGrid.start(of: selection.wrappedValue ?? Date()))
    }

    var body: some View {
        VStack(spacing: 4) {
            MonthHeader(month: month) { shift($0) }
            WeekdayLetters()
            let cells = MonthGrid.cells(for: month)
            let columns = Array(repeating: GridItem(.flexible(), spacing: 0), count: 7)
            LazyVGrid(columns: columns, spacing: 2) {
                ForEach(Array(cells.enumerated()), id: \.offset) { _, day in
                    if let day {
                        let on = selection.map { MonthGrid.calendar.isDate($0, inSameDayAs: day) } ?? false
                        let today = MonthGrid.calendar.isDateInToday(day)
                        Button { selection = on ? nil : day.startOfDay } label: {
                            Text(day.formatted(.dateTime.day()))
                                .font(.system(size: 14, weight: today ? .semibold : .regular))
                                .foregroundStyle(on ? Color.white : Theme.ink)
                                .frame(width: 40, height: 40)
                                .background(on ? Theme.ink : Color.clear)
                                .overlay(Rectangle().stroke(today && !on ? Theme.line : Color.clear, lineWidth: 1))
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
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
        withAnimation(.easeOut(duration: 0.2)) { month = MonthGrid.shift(month, by: by) }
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
