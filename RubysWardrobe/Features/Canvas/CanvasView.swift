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
        /// Size relative to the standard piece (corner handles or pinch).
        var scale: Double = 1
    }

    static let minScale = 0.4
    static let maxScale = 2.6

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
    /// The piece showing handles and the Replace / Delete bar.
    @State private var selectedID: UUID?
    /// Scale when a resize began.
    @State private var resizeStart: Double?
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
                // Tapping empty canvas clears the selection.
                Color.white.opacity(0.001)
                    .contentShape(Rectangle())
                    .onTapGesture { selectedID = nil }
                if placed.isEmpty {
                    OutfitSilhouette(opacity: 0.07)
                        .allowsHitTesting(false)
                    Caps("Tap + to add a piece", size: 10, color: Theme.muted)
                        .position(x: size.width / 2, y: size.height * 0.97)
                }
                ForEach(placed) { p in
                    if let item = itemsByID[p.itemID] {
                        StoredImage(file: item.thumbFile)
                            .frame(width: side * p.scale, height: side * p.scale)
                            .contentShape(Rectangle())
                            .onTapGesture { select(p.id) }
                            .gesture(
                                DragGesture(minimumDistance: 4, coordinateSpace: .named("canvas"))
                                    .onChanged { value in
                                        if selectedID != p.id { selectedID = p.id }
                                        move(p.id, to: value.location, in: size)
                                    }
                            )
                            .simultaneousGesture(
                                MagnifyGesture()
                                    .onChanged { value in
                                        if resizeStart == nil { resizeStart = p.scale; selectedID = p.id }
                                        setScale(p.id, (resizeStart ?? 1) * value.magnification)
                                    }
                                    .onEnded { _ in resizeStart = nil }
                            )
                            .position(x: p.x * size.width, y: p.y * size.height)
                    }
                }
                if let p = placed.first(where: { $0.id == selectedID }) {
                    selection(p, side: side * p.scale, size: size)
                }
            }
            .frame(width: size.width, height: size.height)
            .coordinateSpace(name: "canvas")
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }

    /// A hairline frame with four corner handles to resize, and a small bar
    /// with Replace and Delete above the piece (below it near the top).
    private func selection(_ p: Placed, side: CGFloat, size: CGSize) -> some View {
        let center = CGPoint(x: p.x * size.width, y: p.y * size.height)
        let corners = [CGPoint(x: -1, y: -1), CGPoint(x: 1, y: -1), CGPoint(x: -1, y: 1), CGPoint(x: 1, y: 1)]
        let barAbove = center.y - side / 2 - 34 > 20
        let barY = barAbove ? center.y - side / 2 - 30 : center.y + side / 2 + 30
        let barX = min(max(center.x, 100), size.width - 100)
        return ZStack {
            Rectangle()
                .stroke(Theme.ink.opacity(0.35), lineWidth: 1)
                .frame(width: side, height: side)
                .position(center)
                .allowsHitTesting(false)
            ForEach(corners.indices, id: \.self) { i in
                let c = corners[i]
                Rectangle()
                    .fill(Color.white)
                    .overlay(Rectangle().stroke(Theme.ink, lineWidth: 1))
                    .frame(width: 11, height: 11)
                    .frame(width: 40, height: 40)
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 0, coordinateSpace: .named("canvas"))
                            .onChanged { value in
                                if resizeStart == nil { resizeStart = p.scale }
                                let d0 = hypot(value.startLocation.x - center.x, value.startLocation.y - center.y)
                                let d1 = hypot(value.location.x - center.x, value.location.y - center.y)
                                guard d0 > 4 else { return }
                                setScale(p.id, (resizeStart ?? p.scale) * Double(d1 / d0))
                            }
                            .onEnded { _ in resizeStart = nil }
                    )
                    .position(x: center.x + c.x * side / 2, y: center.y + c.y * side / 2)
            }
            HStack(spacing: 0) {
                Button { swapTarget = SwapTarget(id: p.id) } label: {
                    Caps("Replace", size: 10, weight: .semibold, color: .white)
                        .padding(.horizontal, 16)
                        .frame(height: 36)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                Rectangle().fill(Color.white.opacity(0.25)).frame(width: 1, height: 18)
                Button { remove(p.id) } label: {
                    Caps("Delete", size: 10, weight: .semibold, color: Theme.coral)
                        .padding(.horizontal, 16)
                        .frame(height: 36)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .background(Theme.ink)
            .shadow(color: .black.opacity(0.15), radius: 10, y: 4)
            .fixedSize()
            .position(x: barX, y: barY)
        }
    }

    private func select(_ id: UUID) {
        selectedID = selectedID == id ? nil : id
    }

    private func setScale(_ id: UUID, _ value: Double) {
        guard let i = placed.firstIndex(where: { $0.id == id }) else { return }
        placed[i].scale = min(Self.maxScale, max(Self.minScale, value))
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
            placed = look.orderedPieces.map { Placed(itemID: $0.itemID, x: $0.x, y: $0.y, scale: $0.scale) }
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
        if selectedID == id { selectedID = nil }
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
            LookPiece(itemID: p.itemID, x: p.x, y: p.y, order: index, scale: p.scale)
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
