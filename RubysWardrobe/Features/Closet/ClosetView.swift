import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct ClosetView: View {
    var onAddPieces: () -> Void

    @Query(sort: \Item.createdAt, order: .reverse) private var items: [Item]
    @Query(sort: \CustomCategory.createdAt) private var customCategories: [CustomCategory]

    /// The selected category tab (nil = All).
    @State private var category: String?
    @State private var searching = false
    @State private var query = ""
    @State private var showPalette = false
    @State private var sliderValue = 0.5
    @State private var colourFilter: PaletteStop?
    @State private var brandFilter: Set<String> = []
    @State private var sort: ClosetSort = .newest
    @State private var showFilters = false
    @State private var restoring = false
    @Environment(\.modelContext) private var context
    @Environment(AppState.self) private var app
    @FocusState private var searchFocused: Bool

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 3)

    var body: some View {
        Group {
            if items.isEmpty {
                EmptyClosetView(onAddPieces: onAddPieces, onRestore: { restoring = true })
                    .fileImporter(isPresented: $restoring, allowedContentTypes: [.folder]) { result in
                        guard case .success(let url) = result else { return }
                        do {
                            let count = try BackupService.restore(from: url, into: context)
                            app.say("Restored \(count) pieces")
                        } catch {
                            app.say(error.localizedDescription)
                        }
                    }
            } else {
                content
            }
        }
        .background(Theme.bg)
        .toolbar(.hidden, for: .navigationBar)
    }

    // MARK: - Filtering

    /// Pieces in the current tab that match the search text and brands. The
    /// colour slider is built from these, so it only offers colours in view.
    private var inView: [Item] {
        items.filter { item in
            (category == nil || item.categoryDisplay == category)
                && item.matches(query)
                && (brandFilter.isEmpty || brandFilter.contains(item.brand))
        }
    }

    private var shown: [Item] {
        var list = inView
        if let colourFilter { list = list.filter { colourFilter.members.contains($0.uid) } }
        if sort == .colour { list.sort { PaletteBuilder.colourOrder($0.rgb, $1.rgb) } }
        return list
    }

    /// Her brands in the current tab, for the filter sheet.
    private var brandsInTab: [String] {
        let names = items
            .filter { category == nil || $0.categoryDisplay == category }
            .map { $0.brand.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        return Array(Set(names)).sorted()
    }

    private var filtersActive: Bool { !brandFilter.isEmpty || sort != .newest }

    private var palette: [PaletteStop] {
        PaletteBuilder.build(from: inView.map { ($0.uid, $0.rgb) })
    }

    /// Only categories that have pieces get a tab, in the usual order.
    private var categoriesInUse: [String] {
        let used = Set(items.map(\.categoryDisplay))
        let ordered = Categories.all(custom: customCategories).map(\.name).filter { used.contains($0) }
        let others = used.subtracting(ordered).sorted()
        return ordered + others
    }

    // MARK: - Layout

    private var content: some View {
        VStack(spacing: 0) {
            header
            if searching || colourFilter != nil || filtersActive { searchBar }
            ScrollView {
                if shown.isEmpty {
                    emptyResults
                } else {
                    LazyVGrid(columns: columns, spacing: 14) {
                        ForEach(shown) { item in
                            NavigationLink(value: item) { ClosetTile(item: item) }
                                .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, Theme.gutter)
                    .padding(.top, 8)
                    .padding(.bottom, 160)
                }
            }
            .scrollDismissesKeyboard(.immediately)
        }
        .overlay(alignment: .bottom) {
            if showPalette && palette.count >= 2 {
                PaletteSlider(stops: palette, value: $sliderValue, onPick: { colourFilter = $0 }) {
                    withAnimation(.easeOut(duration: 0.2)) { showPalette = false }
                }
                .padding(.horizontal, 32)
                .padding(.bottom, 96)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .onChange(of: category) { _, _ in colourFilter = nil }
        .onChange(of: categoriesInUse) { _, inUse in
            if let category, !inUse.contains(category) { self.category = nil }
        }
        .sheet(isPresented: $showFilters) {
            FilterSheet(palette: palette, brands: brandsInTab, colour: $colourFilter, brandFilter: $brandFilter, sort: $sort)
                .presentationDetents([.medium, .large])
                .presentationCornerRadius(16)
        }
    }

    private var header: some View {
        HStack(spacing: 14) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 18) {
                    tabButton(nil, title: "All")
                    ForEach(categoriesInUse, id: \.self) { c in tabButton(c, title: c) }
                }
                .padding(.leading, Theme.gutter)
                .padding(.trailing, 8)
            }
            Button {
                withAnimation(.easeOut(duration: 0.2)) { searching.toggle() }
                searchFocused = searching
                if !searching { query = "" }
            } label: {
                Image(systemName: "magnifyingglass").font(.system(size: 15, weight: .light))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Search")
            if palette.count >= 2 {
                Button {
                    withAnimation(.easeOut(duration: 0.2)) { showPalette.toggle() }
                } label: {
                    PaletteDot(stops: palette)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Colour")
            }
        }
        .foregroundStyle(Theme.ink)
        .padding(.trailing, Theme.gutter)
        .frame(height: 48)
    }

    private func tabButton(_ value: String?, title: String) -> some View {
        let selected = category == value
        return Button {
            withAnimation(.easeOut(duration: 0.15)) { category = value }
        } label: {
            VStack(spacing: 5) {
                Caps(title, size: 10, weight: selected ? .semibold : .regular, color: selected ? Theme.ink : Theme.muted)
                Rectangle().fill(selected ? Theme.ink : Color.clear).frame(height: 1)
            }
            .fixedSize()
        }
        .buttonStyle(.plain)
    }

    private var searchBar: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass").font(.system(size: 13, weight: .light)).foregroundStyle(Theme.muted)
            TextField("Search by brand", text: $query)
                .font(.system(size: 13))
                .focused($searchFocused)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
            if let colourFilter {
                ColourTag(color: colourFilter.color) { self.colourFilter = nil }
            }
            Button { showFilters = true } label: {
                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 13, weight: .light))
                    .foregroundStyle(Theme.ink)
                    .overlay(alignment: .topTrailing) {
                        if filtersActive {
                            Circle().fill(Theme.ink).frame(width: 5, height: 5).offset(x: 3, y: -2)
                        }
                    }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Filters")
            if searching {
                Button {
                    query = ""
                    searching = false
                    searchFocused = false
                } label: {
                    Image(systemName: "xmark").font(.system(size: 11)).foregroundStyle(Theme.muted)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.vertical, 10)
        .overlay(alignment: .bottom) { Rectangle().fill(Theme.line).frame(height: 1) }
        .padding(.horizontal, Theme.gutter)
        .padding(.bottom, 6)
    }

    private var emptyResults: some View {
        VStack(spacing: 10) {
            Caps("Nothing matches", size: 10, weight: .medium)
            Caps("Try another word or colour", size: 9, color: Theme.muted)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 120)
    }
}

/// One piece in the grid: the cutout, and a caption only when it has a status.
struct ClosetTile: View {
    let item: Item

    var body: some View {
        VStack(spacing: 4) {
            StoredImage(file: item.thumbFile)
                .padding(6)
                .aspectRatio(1, contentMode: .fit)
                .frame(maxWidth: .infinity)
            Caps(item.isWishlist ? "Wishlist" : " ", size: 8, color: Theme.muted)
        }
        .contentShape(Rectangle())
    }
}

/// The little colour button in the header: a ring of her colours.
struct PaletteDot: View {
    let stops: [PaletteStop]

    var body: some View {
        Circle()
            .strokeBorder(
                AngularGradient(colors: stops.map(\.color.color) + [stops.first?.color.color ?? Theme.ink], center: .center),
                lineWidth: 4
            )
            .frame(width: 17, height: 17)
    }
}

struct EmptyClosetView: View {
    var onAddPieces: () -> Void
    var onRestore: () -> Void = {}

    var body: some View {
        VStack(spacing: 14) {
            HStack(spacing: 22) {
                Image(systemName: "tshirt")
                Image(systemName: "handbag")
                Image(systemName: "shoe")
            }
            .font(.system(size: 34, weight: .ultraLight))
            .foregroundStyle(Theme.line)
            .padding(.bottom, 10)
            Text("Your closet").font(Theme.display(34)).foregroundStyle(Theme.ink)
            Text("Add your first pieces, or bring back a backup.")
                .font(.system(size: 13))
                .foregroundStyle(Theme.muted)
            Button(action: onAddPieces) {
                HStack(spacing: 8) {
                    Image(systemName: "plus").font(.system(size: 12))
                    Text("Add pieces")
                }
            }
            .buttonStyle(SharpButtonStyle(kind: .primary))
            .frame(width: 280)
            .padding(.top, 12)
            Button("Restore backup", action: onRestore)
                .buttonStyle(SharpButtonStyle(kind: .secondary))
                .frame(width: 280)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.bottom, 80)
    }
}
