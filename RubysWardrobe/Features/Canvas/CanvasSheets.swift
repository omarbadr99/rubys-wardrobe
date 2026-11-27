import SwiftData
import SwiftUI

/// One piece in a picker grid: the cutout, a check when chosen, and a
/// caption only for wishlist pieces.
struct PickerTile: View {
    let item: Item
    var checked = false

    var body: some View {
        VStack(spacing: 4) {
            StoredImage(file: item.thumbFile)
                .padding(6)
                .aspectRatio(1, contentMode: .fit)
                .frame(maxWidth: .infinity)
                .overlay(alignment: .topTrailing) {
                    if checked {
                        Image(systemName: "checkmark")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(Color.white)
                            .frame(width: 20, height: 20)
                            .background(Circle().fill(Theme.ink))
                    }
                }
            WishlistCaption(isWishlist: item.isWishlist)
        }
        .contentShape(Rectangle())
    }
}

/// Her closet as a sheet, with category tabs and search. "+" on the canvas
/// opens it on All; tapping a piece opens it on that piece's category with
/// the piece checked, and every other tab (wishlist pieces too) is a tap away.
struct PiecePickerSheet: View {
    let items: [Item]
    var startCategory: String? = nil
    var currentID: UUID? = nil
    var onPick: (Item) -> Void

    @Query(sort: \CustomCategory.createdAt) private var custom: [CustomCategory]
    @State private var category: String?
    @State private var query = ""
    @State private var started = false

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 3)

    private var tabs: [TabItem<String?>] {
        let used = Set(items.map(\.categoryDisplay))
        let ordered = Categories.all(custom: custom).map(\.name).filter { used.contains($0) }
        let names = ordered + used.subtracting(ordered).sorted()
        return [TabItem(id: nil, title: "All")] + names.map { TabItem(id: $0, title: $0) }
    }

    private var shown: [Item] {
        items.filter { (category == nil || $0.categoryDisplay == category) && $0.matches(query) }
    }

    var body: some View {
        VStack(spacing: 0) {
            TabRow(tabs: tabs, selection: $category)
                .padding(.top, 22)
            SearchField(text: $query) { EmptyView() }
                .padding(.top, 4)
            ScrollView {
                if items.isEmpty {
                    Caps("Add pieces to your closet first", size: 10, color: Theme.muted).padding(.top, 80)
                } else if shown.isEmpty {
                    Caps("Nothing matches", size: 10, color: Theme.muted).padding(.top, 80)
                } else {
                    LazyVGrid(columns: columns, spacing: 14) {
                        ForEach(shown) { item in
                            PickerTile(item: item, checked: item.uid == currentID).onTapGesture { onPick(item) }
                        }
                    }
                    .padding(.horizontal, Theme.gutter)
                    .padding(.vertical, 14)
                }
            }
            .scrollDismissesKeyboard(.immediately)
        }
        .background(Theme.bg)
        .onAppear {
            guard !started else { return }
            started = true
            category = startCategory
        }
    }
}

/// Save: pick a lookbook (or make one) and a day. No name, no location.
struct SaveLookSheet: View {
    let lookbooks: [Lookbook]
    @Binding var lookbookID: UUID?
    @Binding var day: Date?
    let saveTitle: String
    var takenDays: Set<Date> = []
    @Binding var detent: PresentationDetent
    var onSave: () -> Void

    @AppStorage(AllLooks.key) private var allName = AllLooks.defaultName
    @State private var pickingLookbook = false
    @State private var expanded = false

    private var lookbookName: String {
        lookbookID.flatMap { id in lookbooks.first { $0.uid == id }?.name } ?? allName
    }

    /// "Replace" when the chosen day already has another look.
    private var buttonTitle: String {
        if let day, takenDays.contains(day.startOfDay) { return "Replace" }
        return saveTitle
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    VStack(alignment: .leading, spacing: 6) {
                        Caps("Lookbook", size: 10, color: Theme.muted)
                        Button { pickingLookbook = true } label: {
                            HStack(spacing: 0) {
                                Text(lookbookName).font(.system(size: 17))
                                    .foregroundStyle(Theme.ink)
                                Spacer()
                                Image(systemName: "chevron.down").font(.system(size: 16, weight: .light))
                                    .frame(width: 44, height: 44, alignment: .trailing)
                            }
                            .foregroundStyle(Theme.ink)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        Rectangle().fill(Theme.ink).frame(height: 1)
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        Button {
                            withAnimation(.easeOut(duration: 0.2)) { expanded.toggle() }
                            // The full month needs the full sheet.
                            detent = expanded ? .large : .medium
                        } label: {
                            HStack(spacing: 0) {
                                Caps("Day", size: 10, color: Theme.muted)
                                Spacer()
                                if let day {
                                    Caps(day.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)), size: 10, weight: .semibold)
                                }
                                Image(systemName: expanded ? "chevron.up" : "chevron.down")
                                    .font(.system(size: 16, weight: .light))
                                    .frame(width: 44, height: 44, alignment: .trailing)
                            }
                            .foregroundStyle(Theme.ink)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(expanded ? "Show week" : "Show month")
                        if expanded {
                            MonthPicker(selection: $day)
                        } else {
                            WeekStrip(selection: $day)
                        }
                    }
                }
                .padding(.horizontal, Theme.gutter)
                .padding(.top, 32)
            }
            StickyFooter {
                Button(buttonTitle, action: onSave).buttonStyle(SharpButtonStyle(kind: .primary))
            }
        }
        .background(Theme.bg)
        .sheet(isPresented: $pickingLookbook) {
            LookbookPickerSheet(lookbooks: lookbooks, selection: $lookbookID) { pickingLookbook = false }
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
                .presentationCornerRadius(16)
        }
    }
}

/// Seven days at a time. Swipe sideways (or use the arrows) to move a week;
/// it runs on for years ahead and back to the week she joined. Tap a day to
/// pick it; tap again to clear.
struct WeekStrip: View {
    @Binding var selection: Date?
    @State private var week: Int?
    @Query private var looks: [Look]
    @Query private var items: [Item]

    /// Week 0 is the week she joined.
    private let firstMonday = WeekStrip.monday(of: Joined.date)
    private let weeksAhead = 520

    static func monday(of date: Date) -> Date {
        var cal = Calendar(identifier: .gregorian)
        cal.firstWeekday = 2
        return cal.dateInterval(of: .weekOfYear, for: date)?.start ?? date.startOfDay
    }

    private func index(of date: Date) -> Int {
        let days = Calendar.current.dateComponents([.day], from: firstMonday, to: WeekStrip.monday(of: date)).day ?? 0
        return max(0, Int((Double(days) / 7).rounded()))
    }

    private var totalWeeks: Int { index(of: Date()) + weeksAhead }

    var body: some View {
        HStack(spacing: 0) {
            let atStart = (week ?? 0) <= 0
            IconButton(systemName: "chevron.left", label: "Previous week") { move(-1) }
                .disabled(atStart)
                .opacity(atStart ? 0.2 : 1)
            ScrollView(.horizontal) {
                LazyHStack(spacing: 0) {
                    ForEach(0..<totalWeeks, id: \.self) { w in
                        weekView(w).containerRelativeFrame(.horizontal)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollIndicators(.hidden)
            .scrollTargetBehavior(.paging)
            .scrollPosition(id: $week)
            .frame(height: 112)
            IconButton(systemName: "chevron.right", label: "Next week") { move(1) }
        }
        .foregroundStyle(Theme.ink)
        .onAppear {
            if week == nil { week = index(of: selection ?? Date()) }
        }
    }

    /// A week of days. Days that already have a look show it, small.
    private func weekView(_ w: Int) -> some View {
        let start = Calendar.current.date(byAdding: .day, value: w * 7, to: firstMonday) ?? firstMonday
        let byDay = looks.byDay
        let byID = items.byID
        return HStack(spacing: 0) {
            ForEach(0..<7, id: \.self) { offset in
                let date = Calendar.current.date(byAdding: .day, value: offset, to: start) ?? start
                let on = selection.map { Calendar.current.isDate($0, inSameDayAs: date) } ?? false
                let today = Calendar.current.isDateInToday(date)
                let allowed = Joined.allows(date)
                Button {
                    selection = on ? nil : date.startOfDay
                } label: {
                    VStack(spacing: 4) {
                        Caps(date.formatted(.dateTime.weekday(.narrow)), size: 9, color: Theme.muted)
                        Text(date.formatted(.dateTime.day()))
                            .font(.system(size: 14, weight: today || on ? .semibold : .regular))
                            .foregroundStyle(on ? Color.white : (allowed ? Theme.ink : Theme.line))
                            .frame(width: 28, height: 28)
                            .background(on ? Theme.ink : Color.clear)
                        Group {
                            if let look = byDay[date.startOfDay] {
                                LookPreview(look: look, items: byID, margin: 0.02)
                            } else {
                                Color.clear
                            }
                        }
                        .frame(height: 48)
                    }
                    .padding(.vertical, 6)
                    .frame(maxWidth: .infinity)
                    .frame(height: 112)
                    .overlay(Rectangle().stroke(on ? Theme.ink : (today ? Theme.line : Color.clear), lineWidth: 1))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(!allowed)
            }
        }
    }

    private func move(_ by: Int) {
        let next = min(max(0, (week ?? 0) + by), totalWeeks - 1)
        withAnimation(.easeInOut(duration: 0.25)) { week = next }
    }
}

/// Choose a lookbook, or make a new one.
struct LookbookPickerSheet: View {
    let lookbooks: [Lookbook]
    @Binding var selection: UUID?
    var onDone: () -> Void

    @Environment(\.modelContext) private var context
    @AppStorage(AllLooks.key) private var allName = AllLooks.defaultName
    @State private var creating = false
    @State private var newName = ""

    var body: some View {
        VStack(spacing: 0) {
            Caps(creating ? "New lookbook" : "Lookbook", size: 11, weight: .semibold).padding(.top, 28).padding(.bottom, 14)
            if creating {
                VStack(alignment: .leading, spacing: 18) {
                    UnderlineField(label: "Name", text: $newName, placeholder: "Paris in spring")
                    Caps("It will show under Looks, in Lookbooks", size: 10, color: Theme.muted)
                    Spacer()
                }
                .padding(.horizontal, Theme.gutter)
                StickyFooter {
                    Button("Back") { creating = false }.buttonStyle(SharpButtonStyle(kind: .secondary))
                    Button("Create", action: create).buttonStyle(SharpButtonStyle(kind: .primary))
                        .disabled(newName.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            } else {
                ScrollView {
                    VStack(spacing: 0) {
                        row(name: allName, detail: "Every look is kept here", selected: selection == nil) { selection = nil; onDone() }
                        ForEach(lookbooks) { book in
                            let count = book.looks?.count ?? 0
                            row(name: book.name, detail: "\(count) \(count == 1 ? "look" : "looks")", selected: selection == book.uid) {
                                selection = book.uid
                                onDone()
                            }
                        }
                        Button { creating = true } label: {
                            HStack(spacing: 10) {
                                Image(systemName: "plus").font(.system(size: 12))
                                Caps("New lookbook", size: 10, weight: .semibold)
                                Spacer()
                            }
                            .foregroundStyle(Theme.ink)
                            .padding(.vertical, 18)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, Theme.gutter)
                }
            }
        }
        .background(Theme.bg)
    }

    private func row(name: String, detail: String?, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(name).font(.system(size: 15)).foregroundStyle(Theme.ink)
                    if let detail { Caps(detail, size: 10, color: Theme.muted) }
                }
                Spacer()
                if selected { Image(systemName: "checkmark").font(.system(size: 13)).foregroundStyle(Theme.ink) }
            }
            .padding(.vertical, 14)
            .overlay(alignment: .bottom) { Rectangle().fill(Theme.line).frame(height: 1) }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func create() {
        let name = newName.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return }
        let book = Lookbook(name: name)
        context.insert(book)
        try? context.save()
        selection = book.uid
        onDone()
    }
}
