import SwiftData
import SwiftUI
import UniformTypeIdentifiers

struct ClosetView: View {
    var onAddPieces: () -> Void

    @Query(sort: \Item.createdAt, order: .reverse) private var items: [Item]
    @Query(sort: \CustomCategory.createdAt) private var customCategories: [CustomCategory]

    /// The selected category tab (nil = All).
    @State private var category: String?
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

    /// What a category page shows. The colour applies to the page in view.
    private func shown(in tab: String?) -> [Item] {
        var list = items.filter { item in
            (tab == nil || item.categoryDisplay == tab)
                && item.matches(query)
                && (brandFilter.isEmpty || brandFilter.contains(item.brand))
        }
        if tab == category, let colourFilter { list = list.filter { colourFilter.members.contains($0.uid) } }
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
            searchBar
            TabRow(tabs: tabs, selection: $category)
                .padding(.top, 4)
            // One page per category: swipe sideways to move between them.
            TabView(selection: $category) {
                ForEach(tabs) { tab in
                    grid(shown(in: tab.id)).tag(tab.id)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
        }
        .overlay(alignment: .bottom) {
            if showPalette && palette.count >= 2 {
                // Opens and closes at once: no slide, so × feels immediate.
                PaletteSlider(stops: palette, value: $sliderValue, onPick: { colourFilter = $0 }) {
                    showPalette = false
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 96)
                .transition(.identity)
            }
        }
        .onChange(of: category) { _, _ in colourFilter = nil }
        .onChange(of: categoriesInUse) { _, inUse in
            if let category, !inUse.contains(category) { self.category = nil }
        }
        .sheet(isPresented: $showFilters) {
            FilterSheet(palette: palette, brands: brandsInTab, colour: $colourFilter, brandFilter: $brandFilter, sort: $sort)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
                .presentationCornerRadius(16)
        }
    }

    private func grid(_ list: [Item]) -> some View {
        ScrollView {
            if list.isEmpty {
                emptyResults
            } else {
                LazyVGrid(columns: columns, spacing: 14) {
                    ForEach(list) { item in
                        NavigationLink(value: Route.item(item)) { ClosetTile(item: item) }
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

    private var tabs: [TabItem<String?>] {
        [TabItem(id: nil, title: "All")] + categoriesInUse.map { TabItem(id: $0, title: $0) }
    }

    /// Full-width search on top (like Cosmos): colour and filters live
    /// inside it. The category tabs scroll underneath.
    private var searchBar: some View {
        SearchField(text: $query, focus: $searchFocused) {
            if !query.isEmpty {
                Button { query = "" } label: {
                    Image(systemName: "xmark.circle.fill").font(.system(size: 15)).foregroundStyle(Theme.line)
                        .frame(width: 32, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search")
            }
            if let colourFilter {
                ColourTag(color: colourFilter.color) { self.colourFilter = nil }
            } else if palette.count >= 2 {
                Button { showPalette.toggle() } label: {
                    PaletteDot(stops: palette)
                        .frame(width: 40, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Colour")
            }
            Button { showFilters = true } label: {
                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 16, weight: .light))
                    .foregroundStyle(Theme.ink)
                    .overlay(alignment: .topTrailing) {
                        if filtersActive {
                            Circle().fill(Theme.ink).frame(width: 6, height: 6).offset(x: 4, y: -3)
                        }
                    }
                    .frame(width: 40, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Filters")
        }
        .padding(.top, 14)
    }

    private var emptyResults: some View {
        VStack(spacing: 10) {
            Caps("Nothing matches", size: 11, weight: .medium)
            Caps("Try another word or colour", size: 10, color: Theme.muted)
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
            WishlistCaption(isWishlist: item.isWishlist)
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
            .frame(width: 20, height: 20)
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
