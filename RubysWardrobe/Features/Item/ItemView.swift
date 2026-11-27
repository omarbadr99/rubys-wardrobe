import SwiftData
import SwiftUI

/// One piece, in one screen: its category (and brand) on top, the piece as
/// large as it can be, worn details once she has worn it, and a strip of her
/// other pieces at the bottom to move between them.
struct ItemView: View {
    var onDelete: (Item) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(AppState.self) private var app
    @Query private var looks: [Look]
    @Query(sort: \Item.createdAt, order: .reverse) private var items: [Item]
    @State private var current: Item
    @State private var editing = false

    init(item: Item, onDelete: @escaping (Item) -> Void) {
        self.onDelete = onDelete
        _current = State(initialValue: item)
    }

    var body: some View {
        let item = current
        let stats = WearStats.compute(for: item.uid, in: looks)
        VStack(spacing: 0) {
            TopBar {
                IconButton(systemName: "chevron.left", label: "Back") { dismiss() }
            } center: {
                if item.isWishlist {
                    Caps("Wishlist", size: 11, weight: .semibold, color: Theme.coral)
                }
            } trailing: {
                IconButton(systemName: "pencil", label: "Edit") { editing = true }
            }

            VStack(spacing: 6) {
                Caps(item.categoryDisplay, size: 12, weight: .semibold)
                if !item.brand.isEmpty { Caps(item.brand, size: 10, color: Theme.muted) }
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, Theme.gutter)
            .padding(.top, 4)

            StoredImage(file: item.imageFile)
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .id(item.uid)

            if stats.times > 0 {
                HStack(spacing: 28) {
                    detail("Worn", "\(stats.times) \(stats.times == 1 ? "time" : "times")")
                    if let last = stats.last {
                        detail("Last worn", last.formatted(.dateTime.day().month(.abbreviated)))
                    }
                }
                .padding(.bottom, 12)
                let byID = items.byID
                let partners = stats.wornWith.compactMap { byID[$0] }
                if !partners.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        Caps("Worn with", size: 10, color: Theme.muted).padding(.horizontal, Theme.gutter)
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 10) {
                                ForEach(partners) { piece in
                                    Button { select(piece) } label: {
                                        StoredImage(file: piece.thumbFile).frame(width: 64, height: 64)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.horizontal, Theme.gutter)
                        }
                    }
                    .padding(.bottom, 12)
                }
            }

            if items.count > 1 {
                Rectangle().fill(Theme.line).frame(height: 1)
                closetStrip(selected: item)
            }

            StickyFooter { bottomButtons(item) }
        }
        .background(Theme.bg)
        .toolbar(.hidden, for: .navigationBar)
        .overlay(alignment: .bottom) {
            if let toast = app.toast {
                ToastView(text: toast).padding(.bottom, 80)
            }
        }
        .fullScreenCover(isPresented: $editing) {
            EditItemsView(items: [current], mode: .edit, onDelete: { deleted in
                editing = false
                onDelete(deleted)
            }, onClose: { editing = false })
        }
    }

    /// Her other pieces, small, newest first. Tap one to view it.
    private func closetStrip(selected: Item) -> some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 4) {
                    ForEach(items) { piece in
                        let isCurrent = piece.uid == selected.uid
                        Button { select(piece) } label: {
                            StoredImage(file: piece.thumbFile)
                                .padding(4)
                                .frame(width: 52, height: 52)
                                .overlay(alignment: .bottom) {
                                    Rectangle().fill(isCurrent ? Theme.ink : Color.clear).frame(height: 1)
                                }
                                .opacity(isCurrent ? 1 : 0.5)
                        }
                        .buttonStyle(.plain)
                        .id(piece.uid)
                    }
                }
                .padding(.horizontal, Theme.gutter - 4)
                .padding(.vertical, 6)
            }
            .onAppear { proxy.scrollTo(selected.uid, anchor: .center) }
            .onChange(of: selected.uid) { _, id in
                withAnimation(.easeInOut(duration: 0.2)) { proxy.scrollTo(id, anchor: .center) }
            }
        }
    }

    private func select(_ piece: Item) {
        withAnimation(.easeInOut(duration: 0.18)) { current = piece }
    }

    @ViewBuilder
    private func bottomButtons(_ item: Item) -> some View {
        if item.isWishlist {
            Button {
                withAnimation { item.isWishlist = false }
                app.say("Moved into your closet")
            } label: {
                HStack(spacing: 8) { Image(systemName: "checkmark").font(.system(size: 11)); Text("I bought it") }
            }
            .buttonStyle(SharpButtonStyle(kind: .secondary))
            Button { app.canvasRequest = CanvasRequest(startItemID: item.uid) } label: {
                HStack(spacing: 8) { Image(systemName: "plus").font(.system(size: 11)); Text("Style it") }
            }
            .buttonStyle(SharpButtonStyle(kind: .primary))
        } else {
            Button { app.canvasRequest = CanvasRequest(startItemID: item.uid) } label: {
                HStack(spacing: 8) { Image(systemName: "plus").font(.system(size: 11)); Text("Start a new look") }
            }
            .buttonStyle(SharpButtonStyle(kind: .primary))
        }
    }

    private func detail(_ label: String, _ value: String) -> some View {
        HStack(spacing: 8) {
            Caps(label, size: 10, weight: .semibold)
            Text(value).font(.system(size: 13)).foregroundStyle(Theme.muted)
        }
    }
}
