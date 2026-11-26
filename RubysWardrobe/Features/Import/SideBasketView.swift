import SwiftUI

/// Wishlist option 3, as tested in the prototype: lifted pieces on the left,
/// a wishlist basket on the right edge. Hold a piece and drag it into the
/// basket; drag (or tap) it back out. "+ All" sends everything.
struct SideBasketView: View {
    let pieces: [LiftedPiece]
    var onCancel: () -> Void
    /// closet pieces, wishlist pieces, and whether she tapped Add details.
    var onSave: ([LiftedPiece], [LiftedPiece], Bool) -> Void

    private enum Side { case closet, wishlist }

    private struct DragState {
        let piece: LiftedPiece
        let from: Side
        var location: CGPoint
    }

    private static let space = "basket-space"

    @State private var closet: [LiftedPiece]
    @State private var wishlist: [LiftedPiece] = []
    @State private var drag: DragState?
    @State private var basketFrame: CGRect = .zero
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
                                    .opacity(drag?.piece.id == piece.id ? 0.18 : 1)
                                    .contentShape(Rectangle())
                                    .gesture(liftGesture(for: piece, from: .closet))
                            }
                        }
                        .padding(.leading, 16)
                        .padding(.trailing, 10)
                        .padding(.bottom, 20)
                    }
                }
                .overlay {
                    if drag?.from == .wishlist && !isOverBasket {
                        Rectangle().stroke(Theme.line, lineWidth: 1).allowsHitTesting(false)
                    }
                }
                basket
            }

            HStack(spacing: 10) {
                Button("Add details") { onSave(closet, wishlist, true) }
                    .buttonStyle(SharpButtonStyle(kind: .secondary))
                Button("Save \(pieces.count) \(pieces.count == 1 ? "piece" : "pieces")") { onSave(closet, wishlist, false) }
                    .buttonStyle(SharpButtonStyle(kind: .primary))
            }
            .padding(.horizontal, Theme.gutter)
            .padding(.top, 14)
            .padding(.bottom, 10)
            .overlay(alignment: .top) { Rectangle().fill(Theme.line).frame(height: 1) }
        }
        .coordinateSpace(name: Self.space)
        .overlay {
            if let drag {
                Image(uiImage: drag.piece.thumb)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 112, height: 112)
                    .rotationEffect(.degrees(-6))
                    .shadow(color: .black.opacity(0.18), radius: 14, y: 10)
                    .position(drag.location)
                    .allowsHitTesting(false)
            }
        }
        .onPreferenceChange(BasketFrameKey.self) { basketFrame = $0 }
        .sensoryFeedback(.impact(weight: .light), trigger: drag?.piece.id)
    }

    // MARK: - Basket

    private var isOverBasket: Bool {
        guard let drag else { return false }
        return basketFrame.insetBy(dx: -12, dy: 0).contains(drag.location)
    }

    private var basket: some View {
        let dragging = drag?.from == .closet
        return VStack(spacing: 12) {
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
                            .opacity(drag?.piece.id == piece.id ? 0.18 : 1)
                            .contentShape(Rectangle())
                            .onTapGesture { moveToCloset(piece) }
                            .gesture(liftGesture(for: piece, from: .wishlist))
                            .transition(.scale(scale: 0.4).combined(with: .opacity))
                    }
                }
                .padding(.bottom, 12)
            }
        }
        .padding(.top, 14)
        .frame(width: dragging ? 96 : 64)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(dragging ? Theme.warmDeep : Theme.warm)
        .overlay(Rectangle().stroke(Theme.ink, lineWidth: dragging && isOverBasket ? 1 : 0))
        .background(
            GeometryReader { geo in
                Color.clear.preference(key: BasketFrameKey.self, value: geo.frame(in: .named(Self.space)))
            }
        )
        .animation(.spring(response: 0.25, dampingFraction: 0.85), value: dragging)
    }

    // MARK: - Drag

    private func liftGesture(for piece: LiftedPiece, from side: Side) -> some Gesture {
        LongPressGesture(minimumDuration: 0.15)
            .sequenced(before: DragGesture(minimumDistance: 0, coordinateSpace: .named(Self.space)))
            .onChanged { value in
                guard case .second(true, let dragValue) = value, let dragValue else { return }
                if drag == nil {
                    drag = DragState(piece: piece, from: side, location: dragValue.location)
                } else {
                    drag?.location = dragValue.location
                }
            }
            .onEnded { value in
                guard case .second(true, let dragValue) = value, let dragValue else {
                    drag = nil
                    return
                }
                drop(piece, from: side, at: dragValue.location)
            }
    }

    private func drop(_ piece: LiftedPiece, from side: Side, at location: CGPoint) {
        let inBasket = basketFrame.insetBy(dx: -12, dy: 0).contains(location)
        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
            switch (side, inBasket) {
            case (.closet, true):
                closet.removeAll { $0.id == piece.id }
                wishlist.append(piece)
                showHint = false
            case (.wishlist, false):
                moveToClosetNow(piece)
            default:
                break
            }
            drag = nil
        }
    }

    private func moveToCloset(_ piece: LiftedPiece) {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) { moveToClosetNow(piece) }
    }

    private func moveToClosetNow(_ piece: LiftedPiece) {
        wishlist.removeAll { $0.id == piece.id }
        closet.append(piece)
    }
}

private struct BasketFrameKey: PreferenceKey {
    static var defaultValue: CGRect = .zero
    static func reduce(value: inout CGRect, nextValue: () -> CGRect) { value = nextValue() }
}
