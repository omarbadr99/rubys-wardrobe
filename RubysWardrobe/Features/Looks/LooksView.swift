import SwiftData
import SwiftUI

/// The Looks tab: a monthly calendar, her lookbooks, and her wishlist.
/// Settings sit behind ··· here.
struct LooksView: View {
    enum Tab: String, CaseIterable { case calendar = "Calendar", lookbooks = "Lookbooks", wishlist = "Wishlist" }

    @State private var tab: Tab = .calendar
    @State private var showSettings = false

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                Color.clear.frame(width: 36, height: 36)
                Spacer()
                HStack(spacing: 22) {
                    ForEach(Tab.allCases, id: \.self) { t in
                        Button { withAnimation(.easeOut(duration: 0.15)) { tab = t } } label: {
                            VStack(spacing: 6) {
                                Caps(t.rawValue, size: 10, weight: tab == t ? .semibold : .regular, color: tab == t ? Theme.ink : Theme.muted)
                                Rectangle().fill(tab == t ? Theme.ink : Color.clear).frame(height: 1)
                            }
                            .fixedSize()
                        }
                        .buttonStyle(.plain)
                    }
                }
                Spacer()
                Button { showSettings = true } label: {
                    Image(systemName: "ellipsis").font(.system(size: 15)).frame(width: 36, height: 36)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Settings")
            }
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, Theme.gutter - 8)
            .frame(height: 48)

            switch tab {
            case .calendar: CalendarTab()
            case .lookbooks: LookbooksTab()
            case .wishlist: WishlistTab()
            }
        }
        .background(Theme.bg)
        .toolbar(.hidden, for: .navigationBar)
        .fullScreenCover(isPresented: $showSettings) {
            SettingsView { showSettings = false }
        }
    }
}

// MARK: - Calendar

struct CalendarTab: View {
    @Environment(AppState.self) private var app
    @Environment(\.modelContext) private var context
    @Query private var looks: [Look]
    @Query private var items: [Item]

    @State private var month: Date = Calendar.current.dateInterval(of: .month, for: Date())?.start ?? Date()
    @State private var selectedDay: DaySelection?
    @State private var openLook: Look?

    struct DaySelection: Identifiable { let id: Date }

    private var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.firstWeekday = 2
        return c
    }

    private func look(on day: Date) -> Look? {
        looks.filter { $0.day.map { calendar.isDate($0, inSameDayAs: day) } ?? false }
            .sorted { $0.createdAt > $1.createdAt }
            .first
    }

    /// The days to draw: leading blanks, then each day of the month.
    private var cells: [Date?] {
        guard let range = calendar.range(of: .day, in: .month, for: month) else { return [] }
        let weekday = calendar.component(.weekday, from: month)
        let leading = (weekday - calendar.firstWeekday + 7) % 7
        let days = range.compactMap { calendar.date(byAdding: .day, value: $0 - 1, to: month) }
        return Array(repeating: nil, count: leading) + days
    }

    var body: some View {
        let byID = items.byID
        ScrollView {
            VStack(spacing: 14) {
                HStack {
                    Button { shiftMonth(-1) } label: { Image(systemName: "chevron.left").font(.system(size: 13, weight: .light)) }
                        .buttonStyle(.plain)
                    Spacer()
                    Caps(month.formatted(.dateTime.month(.wide).year()), size: 10, weight: .semibold)
                    Spacer()
                    Button { shiftMonth(1) } label: { Image(systemName: "chevron.right").font(.system(size: 13, weight: .light)) }
                        .buttonStyle(.plain)
                }
                .foregroundStyle(Theme.ink)
                .padding(.top, 8)

                let columns = Array(repeating: GridItem(.flexible(), spacing: 2), count: 7)
                LazyVGrid(columns: columns, spacing: 2) {
                    ForEach(["M", "T", "W", "T", "F", "S", "S"].indices, id: \.self) { i in
                        Caps(["M", "T", "W", "T", "F", "S", "S"][i], size: 8, color: Theme.muted).padding(.bottom, 6)
                    }
                    ForEach(Array(cells.enumerated()), id: \.offset) { _, day in
                        if let day {
                            dayCell(day, look: look(on: day), items: byID)
                                .onTapGesture { selectedDay = DaySelection(id: day.startOfDay) }
                        } else {
                            Color.clear.frame(height: 78)
                        }
                    }
                }
            }
            .padding(.horizontal, Theme.gutter)
            .padding(.bottom, 140)
        }
        .sheet(item: $selectedDay) { sel in
            DaySheet(day: sel.id, look: look(on: sel.id), items: byID,
                     onCreate: {
                        selectedDay = nil
                        app.canvasRequest = CanvasRequest(day: sel.id)
                     },
                     onChange: { look in
                        selectedDay = nil
                        app.canvasRequest = CanvasRequest(editLookID: look.uid)
                     },
                     onOpen: { look in
                        selectedDay = nil
                        openLook = look
                     },
                     onRemove: { look in
                        look.day = nil
                        try? context.save()
                        selectedDay = nil
                     })
                .presentationDetents([.medium, .large])
                .presentationCornerRadius(16)
        }
        .fullScreenCover(item: $openLook) { look in
            LookDetailView(look: look, items: byID) { edit in
                openLook = nil
                if edit { app.canvasRequest = CanvasRequest(editLookID: look.uid) }
            }
        }
    }

    private func dayCell(_ day: Date, look: Look?, items: [UUID: Item]) -> some View {
        let isToday = calendar.isDateInToday(day)
        return VStack(spacing: 2) {
            Text(day.formatted(.dateTime.day()))
                .font(.system(size: 10, weight: isToday ? .semibold : .regular))
                .foregroundStyle(isToday ? Color.white : Theme.ink)
                .frame(width: 18, height: 18)
                .background(isToday ? Theme.ink : Color.clear)
            VStack(spacing: -4) {
                ForEach(Array((look?.orderedPieces ?? []).prefix(3)), id: \.uid) { piece in
                    if let item = items[piece.itemID] {
                        StoredImage(file: item.thumbFile).frame(width: 22, height: 20)
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 78)
        .contentShape(Rectangle())
    }

    private func shiftMonth(_ by: Int) {
        month = calendar.date(byAdding: .month, value: by, to: month) ?? month
    }
}

/// Tap a day: the look as she arranged it, or a way to plan one.
struct DaySheet: View {
    let day: Date
    let look: Look?
    let items: [UUID: Item]
    var onCreate: () -> Void
    var onChange: (Look) -> Void
    var onOpen: (Look) -> Void
    var onRemove: (Look) -> Void

    var body: some View {
        VStack(spacing: 0) {
            Caps(day.formatted(.dateTime.weekday(.wide).day().month(.wide)), size: 11, weight: .semibold)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, Theme.gutter)
                .padding(.top, 26)
            if let look {
                LookPreview(look: look, items: items)
                    .frame(maxWidth: .infinity)
                    .frame(height: 300)
                    .padding(.horizontal, 40)
                    .padding(.vertical, 12)
                Spacer(minLength: 0)
                StickyFooter {
                    Button("Change") { onChange(look) }.buttonStyle(SharpButtonStyle(kind: .secondary))
                    Button("Open") { onOpen(look) }.buttonStyle(SharpButtonStyle(kind: .primary))
                }
                Button { onRemove(look) } label: {
                    Caps("Remove from this day", size: 9, color: Theme.coral).padding(.vertical, 8)
                }
                .buttonStyle(.plain)
                .padding(.bottom, 8)
            } else {
                Spacer()
                Caps("Nothing planned", size: 10, color: Theme.muted)
                Spacer()
                StickyFooter {
                    Button("Create a look", action: onCreate).buttonStyle(SharpButtonStyle(kind: .primary))
                }
            }
        }
        .background(Theme.bg)
    }
}

/// A saved look, read-only. EDIT opens it on the canvas (which saves with UPDATE).
struct LookDetailView: View {
    let look: Look
    let items: [UUID: Item]
    /// true when she tapped Edit.
    var onClose: (Bool) -> Void

    var body: some View {
        VStack(spacing: 0) {
            TopBar {
                Button { onClose(false) } label: {
                    Image(systemName: "xmark").font(.system(size: 15, weight: .light)).frame(width: 36, height: 36, alignment: .leading)
                }
                .buttonStyle(.plain)
            } center: {
                VStack(spacing: 3) {
                    if let day = look.day {
                        Caps(day.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)), size: 10, weight: .semibold)
                    }
                    if let book = look.lookbook {
                        Caps(book.name, size: 8, color: Theme.muted)
                    }
                }
            } trailing: {
                EmptyView()
            }
            .foregroundStyle(Theme.ink)
            LookPreview(look: look, items: items)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(16)
            StickyFooter {
                Button("Edit") { onClose(true) }.buttonStyle(SharpButtonStyle(kind: .primary))
            }
        }
        .background(Theme.bg)
    }
}

// MARK: - Lookbooks

struct LookbooksTab: View {
    @Query(sort: \Lookbook.createdAt) private var lookbooks: [Lookbook]
    @Query private var items: [Item]
    @State private var open: Lookbook?

    var body: some View {
        let byID = items.byID
        let books = lookbooks.filter { !($0.looks ?? []).isEmpty }
        ScrollView {
            if books.isEmpty {
                VStack(spacing: 10) {
                    Text("Lookbooks").font(Theme.display(30)).foregroundStyle(Theme.ink)
                    Text("When you save a look, choose a lookbook (or make a new one) and it will appear here.")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.muted)
                        .multilineTextAlignment(.center)
                }
                .padding(.horizontal, 40)
                .padding(.top, 120)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(books.enumerated()), id: \.element.uid) { index, book in
                        Button { open = book } label: {
                            VStack(alignment: .leading, spacing: 14) {
                                HStack(alignment: .lastTextBaseline, spacing: 14) {
                                    Caps(String(format: "%02d", index + 1), size: 10, color: Theme.muted)
                                    Text(book.name).font(Theme.display(28)).foregroundStyle(Theme.ink)
                                    Spacer()
                                    let n = book.looks?.count ?? 0
                                    Caps("\(n) \(n == 1 ? "look" : "looks")", size: 9, color: Theme.muted)
                                }
                                if let cover = book.sortedLooks.first {
                                    LookPreview(look: cover, items: byID).frame(height: 250)
                                }
                            }
                            .padding(.vertical, 22)
                            .overlay(alignment: .top) {
                                if index > 0 { Rectangle().fill(Theme.line).frame(height: 1) }
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, Theme.gutter)
                .padding(.bottom, 140)
            }
        }
        .fullScreenCover(item: $open) { book in
            LookbookSpreadView(book: book, items: byID) { open = nil }
        }
    }
}

/// A lookbook as spreads: one look per page, "Look 01/", and page dots.
struct LookbookSpreadView: View {
    let book: Lookbook
    let items: [UUID: Item]
    var onClose: () -> Void

    @State private var page = 0

    var body: some View {
        let looks = book.sortedLooks
        VStack(spacing: 0) {
            TopBar {
                Button(action: onClose) {
                    Image(systemName: "chevron.left").font(.system(size: 15, weight: .light)).frame(width: 36, height: 36, alignment: .leading)
                }
                .buttonStyle(.plain)
            } center: {
                Caps(book.name, size: 10, weight: .semibold)
            } trailing: {
                EmptyView()
            }
            .foregroundStyle(Theme.ink)
            TabView(selection: $page) {
                ForEach(Array(looks.enumerated()), id: \.element.uid) { index, look in
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Look \(String(format: "%02d", index + 1))/").font(Theme.display(38)).foregroundStyle(Theme.ink)
                        if let day = look.day {
                            Caps(day.formatted(.dateTime.day().month(.wide)), size: 9, color: Theme.muted)
                        }
                        LookPreview(look: look, items: items)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                    .padding(.horizontal, Theme.gutter)
                    .tag(index)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            if looks.count > 1 {
                PageDots(count: looks.count, current: page).padding(.vertical, 18)
            }
        }
        .background(Theme.bg)
    }
}

// MARK: - Wishlist

struct WishlistTab: View {
    @Environment(\.modelContext) private var context
    @Environment(AppState.self) private var app
    @Query(filter: #Predicate<Item> { $0.isWishlist }, sort: \Item.createdAt, order: .reverse) private var wishlist: [Item]

    @State private var selecting = false
    @State private var selected: Set<UUID> = []
    @State private var confirmRemove = false

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 3)

    var body: some View {
        VStack(spacing: 0) {
            if wishlist.isEmpty {
                VStack(spacing: 10) {
                    Text("Wishlist").font(Theme.display(30)).foregroundStyle(Theme.ink)
                    Text("Pieces you add to your wishlist show up here.")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.muted)
                }
                .padding(.top, 120)
                Spacer()
            } else {
                HStack {
                    Spacer()
                    BarButton(title: selecting ? "Cancel" : "Select") {
                        selecting.toggle()
                        selected = []
                    }
                }
                .padding(.horizontal, Theme.gutter)
                ScrollView {
                    LazyVGrid(columns: columns, spacing: 14) {
                        ForEach(wishlist) { item in
                            if selecting {
                                PickerTile(item: item, checked: selected.contains(item.uid))
                                    .onTapGesture {
                                        if selected.contains(item.uid) { selected.remove(item.uid) } else { selected.insert(item.uid) }
                                    }
                            } else {
                                NavigationLink(value: item) { ClosetTile(item: item) }.buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(.horizontal, Theme.gutter)
                    .padding(.bottom, selecting ? 20 : 140)
                }
                if selecting {
                    StickyFooter {
                        Button("Remove") { confirmRemove = true }
                            .buttonStyle(SharpButtonStyle(kind: .secondary))
                            .disabled(selected.isEmpty)
                        Button(selected.isEmpty ? "Mark as bought" : "Mark \(selected.count) as bought") { markBought() }
                            .buttonStyle(SharpButtonStyle(kind: .primary))
                            .disabled(selected.isEmpty)
                    }
                    .padding(.bottom, 70)
                }
            }
        }
        .sheet(isPresented: $confirmRemove) {
            DeleteConfirmSheet(
                title: selected.count == 1 ? "Remove this piece?" : "Remove \(selected.count) pieces?",
                message: "They will be removed from your wishlist and from any looks they are in.",
                confirm: "Remove"
            ) {
                confirmRemove = false
                remove()
            } onCancel: {
                confirmRemove = false
            }
            .presentationDetents([.height(250)])
            .presentationCornerRadius(16)
        }
    }

    private func markBought() {
        let count = selected.count
        for item in wishlist where selected.contains(item.uid) { item.isWishlist = false }
        try? context.save()
        selected = []
        selecting = false
        app.say(count == 1 ? "Moved into your closet" : "\(count) moved into your closet")
    }

    private func remove() {
        let doomed = wishlist.filter { selected.contains($0.uid) }
        for item in doomed { ImportPipeline.delete(item, in: context) }
        selected = []
        selecting = false
        app.say(doomed.count == 1 ? "Piece removed" : "\(doomed.count) pieces removed")
    }
}
