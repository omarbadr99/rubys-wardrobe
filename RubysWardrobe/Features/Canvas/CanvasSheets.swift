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
            Caps(item.isWishlist ? "Wishlist" : " ", size: 8, color: Theme.muted)
        }
        .contentShape(Rectangle())
    }
}

/// "+" on the canvas: her closet as a sheet, with category tabs and search.
struct AddPieceSheet: View {
    let items: [Item]
    var onPick: (Item) -> Void

    @Query(sort: \CustomCategory.createdAt) private var custom: [CustomCategory]
    @State private var category: String?
    @State private var query = ""

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 3)

    private var tabs: [String] {
        let used = Set(items.map(\.categoryDisplay))
        let ordered = Categories.all(custom: custom).map(\.name).filter { used.contains($0) }
        return ordered + used.subtracting(ordered).sorted()
    }

    private var shown: [Item] {
        items.filter { (category == nil || $0.categoryDisplay == category) && $0.matches(query) }
    }

    var body: some View {
        VStack(spacing: 0) {
            Capsule().fill(Theme.line).frame(width: 36, height: 4).padding(.top, 8)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 18) {
                    tab(nil, "All")
                    ForEach(tabs, id: \.self) { tab($0, $0) }
                }
                .padding(.horizontal, Theme.gutter)
            }
            .frame(height: 44)
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass").font(.system(size: 13, weight: .light)).foregroundStyle(Theme.muted)
                TextField("Search by brand", text: $query)
                    .font(.system(size: 13))
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
            }
            .padding(.vertical, 10)
            .overlay(alignment: .bottom) { Rectangle().fill(Theme.line).frame(height: 1) }
            .padding(.horizontal, Theme.gutter)
            ScrollView {
                if items.isEmpty {
                    Caps("Add pieces to your closet first", size: 9, color: Theme.muted).padding(.top, 80)
                } else {
                    LazyVGrid(columns: columns, spacing: 14) {
                        ForEach(shown) { item in
                            PickerTile(item: item).onTapGesture { onPick(item) }
                        }
                    }
                    .padding(.horizontal, Theme.gutter)
                    .padding(.vertical, 12)
                }
            }
            .scrollDismissesKeyboard(.immediately)
        }
        .background(Theme.bg)
    }

    private func tab(_ value: String?, _ title: String) -> some View {
        let on = category == value
        return Button { category = value } label: {
            VStack(spacing: 5) {
                Caps(title, size: 10, weight: on ? .semibold : .regular, color: on ? Theme.ink : Theme.muted)
                Rectangle().fill(on ? Theme.ink : Color.clear).frame(height: 1)
            }
            .fixedSize()
        }
        .buttonStyle(.plain)
    }
}

/// Tap a piece on the canvas: a short sheet of its category to swap it.
struct SwapSheet: View {
    let title: String
    let items: [Item]
    let currentID: UUID
    var onPick: (Item) -> Void

    @State private var query = ""
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 3)

    var body: some View {
        VStack(spacing: 0) {
            Capsule().fill(Theme.line).frame(width: 36, height: 4).padding(.top, 8)
            Caps(title, size: 10, weight: .semibold).padding(.vertical, 14)
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass").font(.system(size: 13, weight: .light)).foregroundStyle(Theme.muted)
                TextField("Search by brand", text: $query).font(.system(size: 13)).autocorrectionDisabled()
            }
            .padding(.vertical, 10)
            .overlay(alignment: .bottom) { Rectangle().fill(Theme.line).frame(height: 1) }
            .padding(.horizontal, Theme.gutter)
            ScrollView {
                LazyVGrid(columns: columns, spacing: 14) {
                    ForEach(items.filter { $0.matches(query) }) { item in
                        PickerTile(item: item, checked: item.uid == currentID)
                            .onTapGesture { onPick(item) }
                    }
                }
                .padding(.horizontal, Theme.gutter)
                .padding(.vertical, 12)
            }
        }
        .background(Theme.bg)
    }
}

/// Save: pick a lookbook (or make one) and a day. No name, no location.
struct SaveLookSheet: View {
    let lookbooks: [Lookbook]
    @Binding var lookbookID: UUID?
    @Binding var day: Date?
    let saveTitle: String
    var onSave: () -> Void

    @State private var pickingLookbook = false
    @State private var expanded = false

    private var lookbookName: String {
        lookbookID.flatMap { id in lookbooks.first { $0.uid == id }?.name } ?? "None"
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    VStack(alignment: .leading, spacing: 6) {
                        Caps("Lookbook", size: 9, color: Theme.muted)
                        Button { pickingLookbook = true } label: {
                            HStack {
                                Text(lookbookName).font(.system(size: 17))
                                    .foregroundStyle(lookbookID == nil ? Theme.muted : Theme.ink)
                                Spacer()
                                Image(systemName: "chevron.down").font(.system(size: 12, weight: .light))
                            }
                            .foregroundStyle(Theme.ink)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        Rectangle().fill(Theme.ink).frame(height: 1)
                    }
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Caps("Day", size: 9, color: Theme.muted)
                            Spacer()
                            if let day {
                                Caps(day.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)), size: 9, weight: .semibold)
                            }
                            Button { withAnimation(.easeOut(duration: 0.2)) { expanded.toggle() } } label: {
                                Image(systemName: expanded ? "chevron.up" : "chevron.down")
                                    .font(.system(size: 12, weight: .light))
                                    .frame(width: 30, height: 24, alignment: .trailing)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(expanded ? "Show week" : "Show month")
                        }
                        if expanded {
                            DatePicker("Day", selection: Binding(get: { day ?? Date() }, set: { day = $0.startOfDay }), displayedComponents: .date)
                                .datePickerStyle(.graphical)
                                .labelsHidden()
                                .tint(Theme.ink)
                        } else {
                            WeekStrip(selection: $day)
                        }
                    }
                }
                .padding(.horizontal, Theme.gutter)
                .padding(.top, 28)
            }
            StickyFooter {
                Button(saveTitle, action: onSave).buttonStyle(SharpButtonStyle(kind: .primary))
            }
        }
        .background(Theme.bg)
        .sheet(isPresented: $pickingLookbook) {
            LookbookPickerSheet(lookbooks: lookbooks, selection: $lookbookID) { pickingLookbook = false }
                .presentationDetents([.medium, .large])
                .presentationCornerRadius(16)
        }
    }
}

/// Seven days with arrows to move a week. Tap a day to pick it; tap again to clear.
struct WeekStrip: View {
    @Binding var selection: Date?
    @State private var weekStart: Date = WeekStrip.monday(of: Date())

    static func monday(of date: Date) -> Date {
        var cal = Calendar(identifier: .gregorian)
        cal.firstWeekday = 2
        return cal.dateInterval(of: .weekOfYear, for: date)?.start ?? date.startOfDay
    }

    var body: some View {
        HStack(spacing: 4) {
            Button { shift(-7) } label: { Image(systemName: "chevron.left").font(.system(size: 11, weight: .light)) }
                .buttonStyle(.plain).frame(width: 20)
            ForEach(0..<7, id: \.self) { offset in
                let date = Calendar.current.date(byAdding: .day, value: offset, to: weekStart) ?? weekStart
                let on = selection.map { Calendar.current.isDate($0, inSameDayAs: date) } ?? false
                Button {
                    selection = on ? nil : date.startOfDay
                } label: {
                    VStack(spacing: 6) {
                        Caps(date.formatted(.dateTime.weekday(.narrow)), size: 8, color: on ? .white : Theme.muted)
                        Text(date.formatted(.dateTime.day())).font(.system(size: 14))
                            .foregroundStyle(on ? Color.white : Theme.ink)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(on ? Theme.ink : Color.clear)
                    .overlay(Rectangle().stroke(Calendar.current.isDateInToday(date) && !on ? Theme.line : Color.clear, lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
            Button { shift(7) } label: { Image(systemName: "chevron.right").font(.system(size: 11, weight: .light)) }
                .buttonStyle(.plain).frame(width: 20)
        }
        .foregroundStyle(Theme.ink)
        .onAppear { if let selection { weekStart = WeekStrip.monday(of: selection) } }
    }

    private func shift(_ days: Int) {
        weekStart = Calendar.current.date(byAdding: .day, value: days, to: weekStart) ?? weekStart
    }
}

/// Choose a lookbook, or make a new one.
struct LookbookPickerSheet: View {
    let lookbooks: [Lookbook]
    @Binding var selection: UUID?
    var onDone: () -> Void

    @Environment(\.modelContext) private var context
    @State private var creating = false
    @State private var newName = ""

    var body: some View {
        VStack(spacing: 0) {
            Caps(creating ? "New lookbook" : "Lookbook", size: 10, weight: .semibold).padding(.vertical, 18)
            if creating {
                VStack(alignment: .leading, spacing: 18) {
                    UnderlineField(label: "Name", text: $newName, placeholder: "Paris in spring")
                    Caps("It will show under Looks → Lookbooks", size: 9, color: Theme.muted)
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
                        row(name: "None", detail: nil, selected: selection == nil) { selection = nil; onDone() }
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
                    if let detail { Caps(detail, size: 9, color: Theme.muted) }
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
