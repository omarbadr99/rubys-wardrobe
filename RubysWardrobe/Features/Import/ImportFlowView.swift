import PhotosUI
import SwiftData
import SwiftUI

/// Photos in, pieces out: pick photos, lift each one, then sort into closet
/// or wishlist with the side basket, then save (and optionally add details).
struct ImportFlowView: View {
    /// Called when the flow ends, with a message for the toast (or nil if cancelled).
    var onFinish: (String?) -> Void

    @Environment(\.modelContext) private var context

    private enum Phase { case picking, lifting, sorting, details }

    @State private var phase: Phase = .picking
    @State private var picked: [PhotosPickerItem] = []
    @State private var pieces: [LiftedPiece] = []
    @State private var processed = 0
    @State private var saved: [Item] = []
    @State private var summary = ""

    var body: some View {
        Group {
            switch phase {
            case .picking:
                PhotoPickerScreen(onCancel: { onFinish(nil) }) { items in
                    picked = items
                    phase = .lifting
                    Task { await lift() }
                }
            case .lifting:
                LiftingView(total: picked.count, processed: processed, pieces: pieces) { onFinish(nil) }
            case .sorting:
                SideBasketView(pieces: pieces, onCancel: { onFinish(nil) }) { closet, wishlist, addDetails in
                    save(closet: closet, wishlist: wishlist, addDetails: addDetails)
                }
            case .details:
                EditItemsView(items: saved, mode: .newBatch, onClose: { onFinish(summary) })
            }
        }
        .background(Theme.bg)
    }

    private func lift() async {
        for item in picked {
            if let data = try? await item.loadTransferable(type: Data.self),
               let piece = await ImportPipeline.process(data) {
                withAnimation(.easeOut(duration: 0.25)) { pieces.append(piece) }
            }
            processed += 1
        }
        if pieces.isEmpty {
            onFinish("Those photos could not be read")
        } else {
            withAnimation(.easeInOut(duration: 0.25)) { phase = .sorting }
        }
    }

    private func save(closet: [LiftedPiece], wishlist: [LiftedPiece], addDetails: Bool) {
        let entries = closet.map { ($0, wishlist: false) } + wishlist.map { ($0, wishlist: true) }
        saved = ImportPipeline.save(entries, in: context)
        summary = Self.summary(closet: closet.count, wishlist: wishlist.count)
        if addDetails && !saved.isEmpty {
            withAnimation(.easeInOut(duration: 0.25)) { phase = .details }
        } else {
            onFinish(summary)
        }
    }

    static func summary(closet: Int, wishlist: Int) -> String {
        switch (closet, wishlist) {
        case (_, 0): return "\(closet) added to your closet"
        case (0, _): return "\(wishlist) added to your wishlist"
        default: return "\(closet) to closet · \(wishlist) to wishlist"
        }
    }
}

/// Shown while backgrounds are lifted: pieces appear as they are ready.
struct LiftingView: View {
    let total: Int
    let processed: Int
    let pieces: [LiftedPiece]
    var onCancel: () -> Void

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 3)

    var body: some View {
        VStack(spacing: 0) {
            TopBar {
                BarButton(title: "Cancel", action: onCancel)
            } center: {
                Caps("Lifting \(min(processed + 1, total)) / \(total)", size: 11, weight: .semibold)
            } trailing: {
                EmptyView()
            }
            ProgressView(value: Double(processed), total: Double(max(total, 1)))
                .tint(Theme.ink)
                .padding(.horizontal, Theme.gutter)
                .padding(.bottom, 14)
            ScrollView {
                LazyVGrid(columns: columns, spacing: 12) {
                    ForEach(pieces) { piece in
                        Image(uiImage: piece.thumb)
                            .resizable()
                            .scaledToFit()
                            .padding(6)
                            .aspectRatio(1, contentMode: .fit)
                            .transition(.scale(scale: 0.8).combined(with: .opacity))
                    }
                }
                .padding(.horizontal, Theme.gutter)
            }
        }
    }
}
