import SwiftUI

/// Wishlist option 3, as tested in the prototype: lifted pieces on the left,
/// a wishlist basket on the right edge. Hold a piece and drag it into the
/// basket; drag (or tap) it back out. "+ All" sends everything.
struct SideBasketView: View {
    let pieces: [LiftedPiece]
    var onCancel: () -> Void
    /// closet pieces, wishlist pieces, and whether she tapped Add details.
    var onSave: ([LiftedPiece], [LiftedPiece], Bool) -> Void

    @State private var closet: [LiftedPiece]
    @State private var wishlist: [LiftedPiece] = []
    @State private var basketTargeted = false
    @State private var closetTargeted = false
    @State private var showHint = true

    init(pieces: [LiftedPiece], onCancel: @escaping () -> Void, onSave: @escaping ([LiftedPiece], [LiftedPiece], Bool) -> Void) {
        self.pieces = pieces
        self.onCancel = onCancel
        self.onSave = onSave
        _closet = State(initialValue: pieces)
    }

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 3)

    var body: some View {
        VStack(spacing: 0) {
            TopBar {
                BarButton(title: "Cancel", action: onCancel)
            } center: {
                Caps("\(pieces.count) \(pieces.count == 1 ? "piece" : "pieces")", size: 10, weight: .semibold)
            } trailing: {
                EmptyView()
            }

            HStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 0) {
                    VStack(alignment: .leading, spacing: 6) {
                        Caps("My closet  \(closet.count)", size: 10, weight: .semibold)
                        if showHint {
                            Caps("Hold a piece and drag it to your wishlist", size: 8, color: Theme.muted)
                                .transition(.opacity)
                        }
                    }
                    .padding(.leading, 16)
                    .padding(.top, 14)
                    .padding(.bottom, 12)
                    ScrollView {
                        LazyVGrid(columns: columns, spacing: 10) {
                            ForEach(closet) { piece in
                                Image(uiImage: piece.thumb)
                                    .resizable()
                                    .scaledToFit()
                                    .padding(4)
                                    .aspectRatio(1, contentMode: .fit)
                                    .contentShape(Rectangle())
                                    .draggable(piece.id.uuidString) { dragPreview(piece) }
                            }
                        }
                        .padding(.leading, 16)
                        .padding(.trailing, 10)
                        .padding(.bottom, 20)
                    }
                }
                .overlay {
                    if closetTargeted {
                        Rectangle().stroke(Theme.line, lineWidth: 1).allowsHitTesting(false)
                    }
                }
                .dropDestination(for: String.self) { ids, _ in
                    move(ids, toWishlist: false)
                } isTargeted: { closetTargeted = $0 }
                basket
            }

            StickyFooter {
                Button("Add details") { onSave(closet, wishlist, true) }
                    .buttonStyle(SharpButtonStyle(kind: .secondary))
                Button("Save \(pieces.count) \(pieces.count == 1 ? "piece" : "pieces")") { onSave(closet, wishlist, false) }
                    .buttonStyle(SharpButtonStyle(kind: .primary))
            }
        }
        .sensoryFeedback(.impact(weight: .light), trigger: wishlist.count)
    }

    // MARK: - Basket

    private var basket: some View {
        VStack(spacing: 12) {
            Button {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                    wishlist.append(contentsOf: closet)
                    closet.removeAll()
                    showHint = false
                }
            } label: {
                Caps("+ All", size: 9, weight: .semibold, color: closet.isEmpty ? Theme.muted : Theme.ink)
                    .frame(width: 48, height: 28)
                    .overlay(Rectangle().stroke(closet.isEmpty ? Theme.line : Theme.ink, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .disabled(closet.isEmpty)
            .accessibilityLabel("Add all to wishlist")

            Caps("My wishlist  \(wishlist.count)", size: 9, weight: .semibold)
                .fixedSize()
                .rotationEffect(.degrees(-90))
                .frame(width: 20, height: 130)

            ScrollView(showsIndicators: false) {
                VStack(spacing: 6) {
                    ForEach(wishlist) { piece in
                        Image(uiImage: piece.thumb)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 48, height: 48)
                            .contentShape(Rectangle())
                            .onTapGesture { move([piece.id.uuidString], toWishlist: false) }
                            .draggable(piece.id.uuidString) { dragPreview(piece) }
                            .transition(.scale(scale: 0.4).combined(with: .opacity))
                    }
                }
                .padding(.bottom, 12)
            }
        }
        .padding(.top, 14)
        .frame(width: basketTargeted ? 96 : 64)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(basketTargeted ? Theme.warmDeep : Theme.warm)
        .overlay(Rectangle().stroke(Theme.ink, lineWidth: basketTargeted ? 1 : 0))
        .contentShape(Rectangle())
        .dropDestination(for: String.self) { ids, _ in
            move(ids, toWishlist: true)
        } isTargeted: { targeted in
            withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) { basketTargeted = targeted }
        }
    }

    // MARK: - Drag and drop (the system's own lift, so it works inside scrolling grids)

    private func dragPreview(_ piece: LiftedPiece) -> some View {
        Image(uiImage: piece.thumb)
            .resizable()
            .scaledToFit()
            .frame(width: 110, height: 110)
    }

    /// Moves the pieces with these ids to the wishlist (or back to the closet).
    @discardableResult
    private func move(_ ids: [String], toWishlist: Bool) -> Bool {
        var moved = false
        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
            for id in ids {
                if toWishlist, let i = closet.firstIndex(where: { $0.id.uuidString == id }) {
                    wishlist.append(closet.remove(at: i))
                    moved = true
                } else if !toWishlist, let i = wishlist.firstIndex(where: { $0.id.uuidString == id }) {
                    closet.append(wishlist.remove(at: i))
                    moved = true
                }
            }
            if moved && toWishlist { showHint = false }
        }
        return moved
    }
}
