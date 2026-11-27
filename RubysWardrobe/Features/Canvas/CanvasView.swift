import SwiftData
import SwiftUI

/// What to open the canvas with.
struct CanvasRequest: Identifiable {
    let id = UUID()
    /// Start a new look with this piece already on the canvas.
    var startItemID: UUID?
    /// Edit this saved look (SAVE becomes UPDATE).
    var editLookID: UUID?
    /// Plan the new look on this day.
    var day: Date?
}

/// The Freeform-like canvas: pieces sit anywhere and drag to rearrange.
/// Tap a piece to swap it, hold for View details / Delete, + to add,
/// shuffle to try other pieces of the same kinds.
struct CanvasView: View {
    let request: CanvasRequest
    /// Called when the canvas closes, with a message for the toast.
    var onClose: (String?) -> Void

    struct Placed: Identifiable, Equatable {
        let id = UUID()
        var itemID: UUID
        var x: Double
        var y: Double
    }

    struct SwapTarget: Identifiable { let id: UUID }

    @Environment(\.modelContext) private var context
    @Query(sort: \Item.createdAt, order: .reverse) private var items: [Item]
    @Query private var looks: [Look]
    @Query(sort: \Lookbook.createdAt) private var lookbooks: [Lookbook]

    @State private var placed: [Placed] = []
    /// What the canvas held when it opened, to know if there is anything to lose.
    @State private var original: [Placed] = []
    @State private var loaded = false
    @State private var showAdd = false
    @State private var swapTarget: SwapTarget?
    @State private var detailsItem: Item?
    @State private var showSave = false
    @State private var saveDetent: PresentationDetent = .medium
    @State private var confirmClose = false
    @State private var lookbookID: UUID?
    @State private var day: Date?

    private var itemsByID: [UUID: Item] { items.byID }
    private var editingLook: Look? { request.editLookID.flatMap { id in looks.first { $0.uid == id } } }
    private var saveTitle: String { editingLook == nil ? "Save" : "Update" }

    /// Days that already have a different look. Saving onto one replaces it
    /// in the calendar; the old look stays in All my looks.
    private var takenDays: Set<Date> {
        Set(looks.filter { $0.uid != request.editLookID }.compactMap { $0.day?.startOfDay })
    }

    var body: some View {
        VStack(spacing: 0) {
            TopBar {
                IconButton(systemName: "xmark", label: "Close", action: close)
            } center: {
                IconButton(systemName: "shuffle", label: "Shuffle", size: 17, action: shuffle)
                    .disabled(placed.isEmpty)
                    .opacity(placed.isEmpty ? 0.3 : 1)
            } trailing: {
                BarButton(title: saveTitle, color: placed.isEmpty ? Theme.muted : Theme.ink, weight: .semibold) {
                    showSave = true
                }
                .disabled(placed.isEmpty)
            }

            canvas

            Button { showAdd = true } label: {
                Image(systemName: "plus")
                    .font(.system(size: 18, weight: .regular))
                    .foregroundStyle(Color.white)
                    .frame(width: 52, height: 52)
                    .background(Theme.ink)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Add a piece")
            .padding(.top, 8)
            .padding(.bottom, 12)
        }
        .background(Theme.bg)
        .onAppear(perform: load)
        .sheet(isPresented: $showAdd) {
            PiecePickerSheet(items: items) { item in
                add(item)
                showAdd = false
            }
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
            .presentationCornerRadius(16)
        }
        .sheet(item: $swapTarget) { target in
            if let index = placed.firstIndex(where: { $0.id == target.id }), let current = itemsByID[placed[index].itemID] {
                PiecePickerSheet(items: items, startCategory: current.categoryDisplay, currentID: current.uid) { item in
                    if let i = placed.firstIndex(where: { $0.id == target.id }) { placed[i].itemID = item.uid }
                    swapTarget = nil
                }
                .presentationDetents([.height(520), .large])
                .presentationDragIndicator(.visible)
                .presentationCornerRadius(16)
            }
        }
        .sheet(item: $detailsItem) { item in
            PieceDetailsSheet(item: item)
                .presentationDetents([.medium])
                .presentationDragIndicator(.visible)
                .presentationCornerRadius(16)
        }
        .onChange(of: showSave) { _, open in if open { saveDetent = .medium } }
        .sheet(isPresented: $showSave) {
            SaveLookSheet(
                lookbooks: lookbooks,
                lookbookID: $lookbookID,
                day: $day,
                saveTitle: saveTitle,
                takenDays: takenDays,
                detent: $saveDetent
            ) {
                showSave = false
                save()
            }
            .presentationDetents([.medium, .large], selection: $saveDetent)
            .presentationDragIndicator(.visible)
            .presentationCornerRadius(16)
        }
        .sheet(isPresented: $confirmClose) {
            ChoiceSheet(
                title: editingLook == nil ? "Save this look?" : "Save your changes?",
                message: editingLook == nil ? "If you close now, this look will be lost." : "If you close now, your changes will be lost.",
                choices: [
                    .init(title: saveTitle, kind: .primary) {
                        confirmClose = false
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { showSave = true }
                    },
                    .init(title: "Discard", kind: .destructive) {
                        confirmClose = false
                        onClose(nil)
                    },
                    .init(title: "Keep styling") { confirmClose = false },
                ]
            )
            .presentationDetents([.height(320)])
            .presentationCornerRadius(16)
        }
    }

    // MARK: - Canvas

    /// The board has the fixed canvas shape, so previews match it exactly.
    private var canvas: some View {
        GeometryReader { geo in
            let size = CanvasMetrics.fit(geo.size)
            let side = size.width * CanvasMetrics.pieceShare
            ZStack {
                if placed.isEmpty {
                    OutfitSilhouette(opacity: 0.07)
                    Caps("Tap + to add a piece", size: 10, color: Theme.muted)
                        .position(x: size.width / 2, y: size.height * 0.97)
                }
                ForEach(placed) { p in
                    if let item = itemsByID[p.itemID] {
                        StoredImage(file: item.thumbFile)
                            .frame(width: side, height: side)
                            .contentShape(Rectangle())
                            // Gestures and the menu belong to the piece itself, so a
                            // long press lifts only this piece, not the whole canvas.
                            .onTapGesture { swapTarget = SwapTarget(id: p.id) }
                            .gesture(
                                DragGesture(minimumDistance: 4, coordinateSpace: .named("canvas"))
                                    .onChanged { value in move(p.id, to: value.location, in: size) }
                            )
                            .contentShape(.contextMenuPreview, Rectangle())
                            .contextMenu {
                                Button { detailsItem = item } label: { Label("View details", systemImage: "info.circle") }
                                Button(role: .destructive) { remove(p.id) } label: { Label("Delete", systemImage: "trash") }
                            } preview: {
                                StoredImage(file: item.thumbFile)
                                    .padding(20)
                                    .frame(width: 240, height: 240)
                                    .background(Theme.bg)
                            }
                            .position(x: p.x * size.width, y: p.y * size.height)
                    }
                }
            }
            .frame(width: size.width, height: size.height)
            .coordinateSpace(name: "canvas")
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }

    private func close() {
        if placed.isEmpty || placed == original {
            onClose(nil)
        } else {
            confirmClose = true
        }
    }

    // MARK: - Actions

    private func load() {
        guard !loaded else { return }
        loaded = true
        if let look = editingLook {
            placed = look.orderedPieces.map { Placed(itemID: $0.itemID, x: $0.x, y: $0.y) }
            lookbookID = look.lookbook?.uid
            day = look.day
        } else {
            day = request.day
            if let id = request.startItemID, let item = itemsByID[id] { add(item) }
        }
        original = placed
    }

    private func add(_ item: Item) {
        var point = CanvasMetrics.slot(for: item.category)
        // Nudge it if that spot is taken.
        while placed.contains(where: { abs($0.x - point.x) < 0.05 && abs($0.y - point.y) < 0.05 }) {
            point.x = min(0.85, point.x + 0.07)
            point.y = min(0.85, point.y + 0.06)
        }
        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
            placed.append(Placed(itemID: item.uid, x: point.x, y: point.y))
        }
    }

    private func move(_ id: UUID, to location: CGPoint, in size: CGSize) {
        guard let i = placed.firstIndex(where: { $0.id == id }), size.width > 0, size.height > 0 else { return }
        var p = placed[i]
        p.x = min(0.95, max(0.05, location.x / size.width))
        p.y = min(0.95, max(0.05, location.y / size.height))
        // The piece being dragged sits on top.
        placed.remove(at: i)
        placed.append(p)
    }

    private func remove(_ id: UUID) {
        withAnimation { placed.removeAll { $0.id == id } }
    }

    private func shuffle() {
        withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
            for i in placed.indices {
                guard let current = itemsByID[placed[i].itemID] else { continue }
                let options = swapOptions(for: current).filter { $0.uid != current.uid }
                if let pick = options.randomElement() { placed[i].itemID = pick.uid }
            }
        }
    }

    /// Pieces it can be swapped with: the same category, or the same kind
    /// when that category has nothing else in it.
    private func swapOptions(for item: Item) -> [Item] {
        let same = items.filter { $0.categoryDisplay == item.categoryDisplay }
        return same.count > 1 ? same : items.filter { $0.category == item.category }
    }

    private func save() {
        let look = editingLook ?? Look()
        if editingLook == nil { context.insert(look) }
        for old in look.pieces ?? [] { context.delete(old) }
        look.pieces = placed.enumerated().map { index, p in
            LookPiece(itemID: p.itemID, x: p.x, y: p.y, order: index)
        }
        look.day = day?.startOfDay
        var replaced = false
        if let newDay = look.day {
            // One look per day: an earlier look on this day leaves the
            // calendar but stays in All my looks.
            for other in looks where other.uid != look.uid && other.day?.startOfDay == newDay {
                other.day = nil
                replaced = true
            }
        }
        look.lookbook = lookbookID.flatMap { id in lookbooks.first { $0.uid == id } }
        try? context.save()
        onClose(replaced ? "Look replaced" : (editingLook == nil ? "Look saved" : "Look updated"))
    }
}

/// View details from a long-press: the piece and what it is.
struct PieceDetailsSheet: View {
    let item: Item

    var body: some View {
        VStack(spacing: 14) {
            StoredImage(file: item.thumbFile).frame(height: 200).padding(.top, 24)
            if !item.brand.isEmpty { Caps(item.brand, size: 11, weight: .medium) }
            Caps(item.isWishlist ? "\(item.categoryDisplay) · Wishlist" : item.categoryDisplay, size: 9, color: Theme.muted)
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }
}
