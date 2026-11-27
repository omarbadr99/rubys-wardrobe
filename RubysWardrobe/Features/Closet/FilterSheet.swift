import SwiftUI

enum ClosetSort: String, CaseIterable, Identifiable {
    case newest = "Newest"
    case colour = "Colour"
    var id: String { rawValue }
}

/// Filters for the closet: colour (her own palette), brand and order.
/// Changes are drafts until APPLY. Category stays in the tabs.
struct FilterSheet: View {
    let palette: [PaletteStop]
    let brands: [String]
    @Binding var colour: PaletteStop?
    @Binding var brandFilter: Set<String>
    @Binding var sort: ClosetSort

    @Environment(\.dismiss) private var dismiss
    @State private var draftColour: PaletteStop?
    @State private var draftBrands: Set<String>
    @State private var draftSort: ClosetSort
    @State private var slider = 0.5

    init(palette: [PaletteStop], brands: [String], colour: Binding<PaletteStop?>, brandFilter: Binding<Set<String>>, sort: Binding<ClosetSort>) {
        self.palette = palette
        self.brands = brands
        _colour = colour
        _brandFilter = brandFilter
        _sort = sort
        _draftColour = State(initialValue: colour.wrappedValue)
        _draftBrands = State(initialValue: brandFilter.wrappedValue)
        _draftSort = State(initialValue: sort.wrappedValue)
    }

    var body: some View {
        VStack(spacing: 0) {
            TopBar {
                EmptyView()
            } center: {
                Caps("Filters", size: 11, weight: .semibold)
            } trailing: {
                IconButton(systemName: "xmark", label: "Close filters") { dismiss() }
            }
            .padding(.top, 8)

            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    if palette.count >= 2 {
                        section("Colour") {
                            if let draftColour {
                                ColourTag(color: draftColour.color) { self.draftColour = nil }
                            }
                        } content: {
                            PaletteSlider(stops: palette, value: $slider, onPick: { draftColour = $0 })
                        }
                    }
                    if !brands.isEmpty {
                        section("Brand") { EmptyView() } content: {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    ForEach(brands, id: \.self) { brand in brandChip(brand) }
                                }
                                .padding(.vertical, 1)
                            }
                        }
                    }
                    section("Sort by") { EmptyView() } content: {
                        HStack(spacing: 22) {
                            ForEach(ClosetSort.allCases) { option in
                                TextTab(title: option.rawValue, selected: draftSort == option) { draftSort = option }
                            }
                        }
                    }
                }
                .padding(.horizontal, Theme.gutter)
                .padding(.vertical, 16)
            }

            StickyFooter {
                Button("Reset") {
                    draftColour = nil
                    draftBrands = []
                    draftSort = .newest
                }
                .buttonStyle(SharpButtonStyle(kind: .secondary))
                Button("Apply") {
                    colour = draftColour
                    brandFilter = draftBrands
                    sort = draftSort
                    dismiss()
                }
                .buttonStyle(SharpButtonStyle(kind: .primary))
            }
        }
        .background(Theme.bg)
    }

    private func section<Accessory: View, Content: View>(
        _ title: String,
        @ViewBuilder accessory: () -> Accessory,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Caps(title, size: 10, color: Theme.muted)
                Spacer()
                accessory()
            }
            .frame(minHeight: 44)
            content()
        }
    }

    private func brandChip(_ brand: String) -> some View {
        let on = draftBrands.contains(brand)
        return Button {
            if on { draftBrands.remove(brand) } else { draftBrands.insert(brand) }
        } label: {
            Caps(brand, size: 10, weight: .medium, color: on ? .white : Theme.ink)
                .padding(.horizontal, 12)
                .frame(height: 36)
                .background(on ? Theme.ink : Theme.bg)
                .overlay(Rectangle().stroke(Theme.ink, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}
