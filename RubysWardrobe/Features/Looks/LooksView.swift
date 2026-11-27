import SwiftData
import SwiftUI

/// The Looks tab: a monthly calendar, her lookbooks, and her wishlist.
/// Settings sit behind the gear here.
struct LooksView: View {
    enum Tab: String, CaseIterable { case calendar = "Calendar", lookbooks = "Lookbooks", wishlist = "Wishlist" }

    @State private var tab: Tab = .calendar

    var body: some View {
        VStack(spacing: 0) {
            TopBar {
                Color.clear.frame(width: 44, height: 44)
            } center: {
                HStack(spacing: 20) {
                    ForEach(Tab.allCases, id: \.self) { t in
                        TextTab(title: t.rawValue, selected: tab == t) {
                            withAnimation(.easeOut(duration: 0.15)) { tab = t }
                        }
                    }
                }
            } trailing: {
                NavigationLink(value: Route.settings) {
                    Image(systemName: "gearshape")
                        .font(.system(size: 17, weight: .light))
                        .foregroundStyle(Theme.ink)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Settings")
            }

            switch tab {
            case .calendar: CalendarTab()
            case .lookbooks: LookbooksTab()
            case .wishlist: WishlistTab()
            }
        }
        .background(Theme.bg)
        .toolbar(.hidden, for: .navigationBar)
    }
}

// MARK: - Calendar

/// The month across the whole screen. Each day shows its look as she styled
/// it; empty days show a faint outfit. Swipe sideways to change month.
struct CalendarTab: View {
    @Environment(AppState.self) private var app
    @Environment(\.modelContext) private var context
    @Query private var looks: [Look]
    @Query private var items: [Item]

    @State private var choosingMonth: MonthChoice?
    @State private var jumpTarget: Date?
    @State private var todayVisible = true
    /// The month at the top of the scroll; its name sits in the header.
    @State private var topMonth: Date?
    @State private var selectedDay: DaySelection?
    @State private var openLook: Look?

    struct DaySelection: Identifiable { let id: Date }
    struct MonthChoice: Identifiable { let id: Date }

    private var thisMonth: Date { MonthGrid.start(of: Date()) }
    /// How far ahead the calendar runs.
    private static let monthsAhead = 24

    /// Every month from when she joined to two years from now.
    private var months: [Date] {
        let start = Joined.month
        let end = MonthGrid.shift(MonthGrid.start(of: Date()), by: Self.monthsAhead)
        var list: [Date] = []
        var m = start
        while m <= end {
            list.append(m)
            m = MonthGrid.shift(m, by: 1)
        }
        return list
    }

    var body: some View {
        let byID = items.byID
        let byDay = looks.byDay
        let headerMonth = topMonth ?? thisMonth
        VStack(spacing: 0) {
            // The month in view stays here until the next one reaches the top.
            Button { choosingMonth = MonthChoice(id: headerMonth) } label: {
                HStack(spacing: 6) {
                    Caps(headerMonth.formatted(.dateTime.month(.wide).year()), size: 12, weight: .semibold)
                    Image(systemName: "chevron.down").font(.system(size: 10)).foregroundStyle(Theme.ink)
                }
                .padding(.horizontal, 12)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Choose month, \(headerMonth.formatted(.dateTime.month(.wide).year()))")
            .animation(nil, value: headerMonth)
            WeekdayLetters()
                .padding(.horizontal, 12)
                .overlay(alignment: .bottom) { Rectangle().fill(Theme.line).frame(height: 1) }
            GeometryReader { outer in
                let cellWidth = (outer.size.width - 24) / 7
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 0) {
                            ForEach(months, id: \.self) { month in
                                monthBlock(month, cellWidth: cellWidth, byDay: byDay, items: byID)
                                    .id(month)
                            }
                        }
                        .scrollTargetLayout()
                        .padding(.horizontal, 12)
                        .padding(.bottom, 140)
                    }
                    .scrollIndicators(.hidden)
                    .scrollPosition(id: $topMonth, anchor: .top)
                    .coordinateSpace(name: "calendar")
                    .onPreferenceChange(TodayFrameKey.self) { frame in
                        let visible = frame.map { $0.maxY > 0 && $0.minY < outer.size.height } ?? false
                        if visible != todayVisible {
                            withAnimation(.easeOut(duration: 0.2)) { todayVisible = visible }
                        }
                    }
                    .onAppear {
                        DispatchQueue.main.async { proxy.scrollTo(thisMonth, anchor: .top) }
                    }
                    .onChange(of: jumpTarget) { _, target in
                        guard let target else { return }
                        withAnimation(.easeInOut(duration: 0.35)) { proxy.scrollTo(target, anchor: .top) }
                        jumpTarget = nil
                    }
                }
            }
            .clipped()
        }
        .overlay(alignment: .bottomLeading) {
            if !todayVisible {
                Button { jumpTarget = thisMonth } label: {
                    Caps("Today", size: 11, weight: .semibold)
                        .padding(.horizontal, 16)
                        .frame(height: 40)
                        .background(Theme.bg)
                        .overlay(Rectangle().stroke(Theme.ink, lineWidth: 1))
                        .shadow(color: .black.opacity(0.08), radius: 10, y: 3)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.leading, Theme.gutter)
                .padding(.bottom, 92)
                .transition(.opacity)
            }
        }
        .sheet(item: $choosingMonth) { choice in
            MonthYearSheet(selected: choice.id, minMonth: Joined.month) { picked in
                choosingMonth = nil
                let target = max(MonthGrid.start(of: picked), Joined.month)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { jumpTarget = target }
            }
            .presentationDetents([.height(440)])
            .presentationDragIndicator(.visible)
            .presentationCornerRadius(16)
        }
        .sheet(item: $selectedDay) { sel in
            DaySheet(day: sel.id, look: byDay[sel.id], items: byID,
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
                .presentationDetents([.fraction(0.7), .large])
                .presentationDragIndicator(.visible)
                .presentationCornerRadius(16)
        }
        .fullScreenCover(item: $openLook) { look in
            LookDetailView(look: look, items: byID) { edit in
                openLook = nil
                if edit { app.canvasRequest = CanvasRequest(editLookID: look.uid) }
            }
        }
    }

    /// The month's short name, then its weeks.
    private func monthBlock(_ month: Date, cellWidth: CGFloat, byDay: [Date: Look], items: [UUID: Item]) -> some View {
        let cells = MonthGrid.cells(for: month)
        let padded = cells + Array(repeating: nil, count: (7 - cells.count % 7) % 7)
        let rows = stride(from: 0, to: padded.count, by: 7).map { Array(padded[$0..<$0 + 7]) }
        let height = max(80, cellWidth * 1.75)
        return VStack(spacing: 0) {
            // Short name on the left, like "DEC 26"; the full name is in the header.
            Caps(month.formatted(.dateTime.month(.abbreviated).year(.twoDigits)), size: 11, weight: .semibold)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, 8)
                .padding(.top, 22)
                .padding(.bottom, 10)
            ForEach(rows.indices, id: \.self) { r in
                HStack(spacing: 0) {
                    ForEach(0..<7, id: \.self) { c in
                        if let day = rows[r][c], !Joined.allows(day) {
                            Text(day.formatted(.dateTime.day()))
                                .font(.system(size: 12))
                                .foregroundStyle(Theme.line)
                                .padding(.top, 6)
                                .frame(maxWidth: .infinity, alignment: .top)
                                .frame(height: height, alignment: .top)
                        } else if let day = rows[r][c] {
                            dayCell(day, look: byDay[day.startOfDay], items: items)
                                .frame(maxWidth: .infinity)
                                .frame(height: height)
                                .contentShape(Rectangle())
                                .onTapGesture { selectedDay = DaySelection(id: day.startOfDay) }
                        } else {
                            Color.clear.frame(maxWidth: .infinity).frame(height: height)
                        }
                    }
                }
                .overlay(alignment: .top) { Rectangle().fill(Theme.line).frame(height: 1) }
            }
        }
    }

    @ViewBuilder
    private func dayCell(_ day: Date, look: Look?, items: [UUID: Item]) -> some View {
        let isToday = MonthGrid.calendar.isDateInToday(day)
        let cell = VStack(spacing: 2) {
            Text(day.formatted(.dateTime.day()))
                .font(.system(size: 12, weight: isToday ? .semibold : .regular))
                .foregroundStyle(isToday ? Color.white : Theme.ink)
                .frame(width: 22, height: 22)
                .background(isToday ? Theme.ink : Color.clear)
                .padding(.top, 6)
            Group {
                if let look, !(look.pieces ?? []).isEmpty {
                    LookPreview(look: look, items: items, margin: 0.03)
                } else {
                    CanvasBoard { _ in OutfitSilhouette(opacity: 0.035) }
                        .padding(.horizontal, 6)
                        .padding(.vertical, 8)
                }
            }
            .padding(.horizontal, 1)
            .padding(.bottom, 4)
        }
        if isToday {
            // Reports where today sits, so the Today button shows only when it is off screen.
            cell
                .background(GeometryReader { geo in
                    Color.clear.preference(key: TodayFrameKey.self, value: geo.frame(in: .named("calendar")))
                })
        } else {
            cell
        }
    }
}

/// Where today's cell is in the calendar scroll (nil when it is not drawn).
private struct TodayFrameKey: PreferenceKey {
    static let defaultValue: CGRect? = nil
    static func reduce(value: inout CGRect?, nextValue: () -> CGRect?) {
        if let next = nextValue() { value = next }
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
            Caps(day.formatted(.dateTime.weekday(.wide).day().month(.wide)), size: 12, weight: .semibold)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, Theme.gutter)
                .padding(.top, 30)
                .padding(.bottom, 8)
            if let look {
                LookPreview(look: look, items: items)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.horizontal, Theme.gutter)
                    .padding(.vertical, 8)
                StickyFooter {
                    Button("Change") { onChange(look) }.buttonStyle(SharpButtonStyle(kind: .secondary))
                    Button("Open") { onOpen(look) }.buttonStyle(SharpButtonStyle(kind: .primary))
                }
                Button { onRemove(look) } label: {
                    Caps("Remove from this day", size: 10, weight: .medium, color: Theme.coral)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.bottom, 4)
            } else {
                CanvasBoard { _ in OutfitSilhouette(opacity: 0.05) }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.horizontal, Theme.gutter)
                    .overlay { Caps("Nothing planned", size: 10, color: Theme.muted) }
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
                IconButton(systemName: "xmark", label: "Close") { onClose(false) }
            } center: {
                VStack(spacing: 4) {
                    if let day = look.day {
                        Caps(day.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)), size: 11, weight: .semibold)
                    }
                    if let book = look.lookbook {
                        Caps(book.name, size: 10, color: Theme.muted)
                    }
                }
            } trailing: {
                ShareLookButton(look: look, items: items)
            }
            LookPreview(look: look, items: items)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.horizontal, Theme.gutter)
                .padding(.vertical, 12)
            StickyFooter {
                Button("Edit") { onClose(true) }.buttonStyle(SharpButtonStyle(kind: .primary))
            }
        }
        .background(Theme.bg)
    }
}

// MARK: - Lookbooks

/// The default lookbook: every look she saves is in it, whatever lookbook
/// she picks. She can rename it.
enum AllLooks {
    static let key = "allLooksName"
    static let defaultName = "All my looks"
}

extension Array where Element == Look {
    /// Planned looks by day, then the rest by when they were made.
    var bookOrder: [Look] {
        sorted { ($0.day ?? $0.createdAt) < ($1.day ?? $1.createdAt) }
    }
}

struct LookbooksTab: View {
    @Query(sort: \Lookbook.createdAt) private var lookbooks: [Lookbook]
    @Query private var looks: [Look]
    @Query private var items: [Item]
    @AppStorage(AllLooks.key) private var allName = AllLooks.defaultName

    var body: some View {
        let byID = items.byID
        let books = lookbooks.filter { !($0.looks ?? []).isEmpty }
        ScrollView {
            if looks.isEmpty {
                VStack(spacing: 12) {
                    Text("Lookbooks").font(Theme.display(32)).foregroundStyle(Theme.ink)
                    Text("Every look you save lands in \(allName). Choose a lookbook when you save to group looks, like a trip.")
                        .font(.system(size: 14))
                        .foregroundStyle(Theme.muted)
                        .multilineTextAlignment(.center)
                }
                .padding(.horizontal, 40)
                .padding(.top, 120)
            } else {
                VStack(spacing: 40) {
                    NavigationLink(value: Route.lookbook(nil)) {
                        cover(name: allName, looks: looks.bookOrder, index: 0, items: byID)
                    }
                    .buttonStyle(.plain)
                    ForEach(Array(books.enumerated()), id: \.element.uid) { index, book in
                        NavigationLink(value: Route.lookbook(book)) {
                            cover(name: book.name, looks: book.sortedLooks, index: index + 1, items: byID)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, Theme.gutter)
                .padding(.top, 16)
                .padding(.bottom, 140)
            }
        }
    }

    /// The first look on a warm panel, then the number, name and count.
    private func cover(name: String, looks: [Look], index: Int, items: [UUID: Item]) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            ZStack {
                Theme.warm
                if let first = looks.last {
                    LookPreview(look: first, items: items).padding(28)
                }
            }
            .frame(height: 360)
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Caps(String(format: "%02d", index + 1), size: 10, color: Theme.muted)
                Text(name).font(Theme.display(26)).foregroundStyle(Theme.ink).lineLimit(1)
                Spacer(minLength: 8)
                Caps("\(looks.count) \(looks.count == 1 ? "look" : "looks")", size: 10, color: Theme.muted)
            }
        }
        .contentShape(Rectangle())
    }
}

/// A lookbook pushed from the Lookbooks tab (nil is All my looks).
struct LookbookPage: View {
    let book: Lookbook?
    var onClose: () -> Void
    @Query private var items: [Item]
    @Query private var allLooks: [Look]
    @AppStorage(AllLooks.key) private var allName = AllLooks.defaultName

    var body: some View {
        LookbookSpreadView(
            title: book?.name ?? allName,
            looks: book?.sortedLooks ?? allLooks.bookOrder,
            items: items.byID,
            onRename: { name in
                if let book { book.name = name } else { allName = name }
            },
            onClose: onClose
        )
    }
}

/// A lookbook as spreads (one look per page, swipe) or as a two-column
/// grid of every look. The icon at the top switches between them.
struct LookbookSpreadView: View {
    let title: String
    let looks: [Look]
    let items: [UUID: Item]
    var onRename: (String) -> Void
    var onClose: () -> Void

    @AppStorage("lookbookGrid") private var grid = false
    @State private var page = 0
    @State private var renaming = false
    @State private var newName = ""

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 12), count: 2)

    var body: some View {
        VStack(spacing: 0) {
            TopBar {
                IconButton(systemName: "chevron.left", label: "Back", action: onClose)
            } center: {
                Button {
                    newName = title
                    renaming = true
                } label: {
                    HStack(spacing: 6) {
                        Caps(title, size: 11, weight: .semibold).lineLimit(1)
                        Image(systemName: "pencil").font(.system(size: 10, weight: .light)).foregroundStyle(Theme.muted)
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Rename \(title)")
                .padding(.horizontal, 92)
            } trailing: {
                HStack(spacing: 0) {
                    IconButton(systemName: grid ? "rectangle.portrait" : "square.grid.2x2",
                               label: grid ? "Show one look at a time" : "Show all looks") {
                        withAnimation(.easeInOut(duration: 0.2)) { grid.toggle() }
                    }
                    if !grid, looks.indices.contains(page) {
                        ShareLookButton(look: looks[page], items: items)
                    } else {
                        Color.clear.frame(width: 44, height: 44)
                    }
                }
            }

            if looks.isEmpty {
                Spacer()
                Caps("No looks yet", size: 10, color: Theme.muted)
                Spacer()
            } else if grid {
                gridView
            } else {
                spreads
            }
        }
        .background(Theme.bg)
        .sheet(isPresented: $renaming) {
            VStack(alignment: .leading, spacing: 18) {
                Caps("Rename lookbook", size: 11, weight: .semibold)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 28)
                UnderlineField(label: "Name", text: $newName, placeholder: title)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, Theme.gutter)
            .safeAreaInset(edge: .bottom) {
                StickyFooter {
                    Button("Cancel") { renaming = false }.buttonStyle(SharpButtonStyle(kind: .secondary))
                    Button("Save") {
                        let name = newName.trimmingCharacters(in: .whitespaces)
                        if !name.isEmpty { onRename(name) }
                        renaming = false
                    }
                    .buttonStyle(SharpButtonStyle(kind: .primary))
                }
            }
            .presentationDetents([.height(260)])
            .presentationCornerRadius(16)
        }
    }

    private var spreads: some View {
        VStack(spacing: 0) {
            TabView(selection: $page) {
                ForEach(Array(looks.enumerated()), id: \.element.uid) { index, look in
                    VStack(spacing: 8) {
                        Text("Look \(String(format: "%02d", index + 1))").font(Theme.display(34)).foregroundStyle(Theme.ink)
                        Caps(look.day.map { $0.formatted(.dateTime.day().month(.wide).year()) } ?? " ", size: 10, color: Theme.muted)
                        LookPreview(look: look, items: items)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .padding(.top, 12)
                    }
                    .padding(.horizontal, Theme.gutter)
                    .padding(.top, 12)
                    .tag(index)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            PageDots(count: min(looks.count, 12), current: min(page, 11))
                .opacity(looks.count > 1 ? 1 : 0)
                .frame(height: 44)
                .padding(.bottom, 8)
        }
    }

    /// Every look, two to a row. Tap one to open it as a spread.
    private var gridView: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 20) {
                ForEach(Array(looks.enumerated()), id: \.element.uid) { index, look in
                    Button {
                        page = index
                        withAnimation(.easeInOut(duration: 0.2)) { grid = false }
                    } label: {
                        VStack(alignment: .leading, spacing: 8) {
                            ZStack {
                                Theme.warm
                                LookPreview(look: look, items: items).padding(14)
                            }
                            .aspectRatio(0.75, contentMode: .fit)
                            HStack(spacing: 8) {
                                Caps("Look \(String(format: "%02d", index + 1))", size: 10, weight: .semibold)
                                Spacer(minLength: 0)
                                if let day = look.day {
                                    Caps(day.formatted(.dateTime.day().month(.abbreviated)), size: 9, color: Theme.muted)
                                }
                            }
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, Theme.gutter)
            .padding(.top, 12)
            .padding(.bottom, 40)
        }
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
                VStack(spacing: 12) {
                    Text("Wishlist").font(Theme.display(32)).foregroundStyle(Theme.ink)
                    Text("Pieces you add to your wishlist show up here.")
                        .font(.system(size: 14))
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
                .padding(.horizontal, Theme.gutter - 8)
                ScrollView {
                    LazyVGrid(columns: columns, spacing: 14) {
                        ForEach(wishlist) { item in
                            if selecting {
                                PickerTile(item: item, checked: selected.contains(item.uid))
                                    .onTapGesture {
                                        if selected.contains(item.uid) { selected.remove(item.uid) } else { selected.insert(item.uid) }
                                    }
                            } else {
                                NavigationLink(value: Route.item(item)) { ClosetTile(item: item) }.buttonStyle(.plain)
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
            .presentationDetents([.height(260)])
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
