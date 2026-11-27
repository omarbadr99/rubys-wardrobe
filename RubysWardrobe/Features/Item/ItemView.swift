import SwiftData
import SwiftUI

/// One piece, in one screen: brand on top, the piece as large as it
/// can be, then worn details only once she has worn it.
struct ItemView: View {
    @Bindable var item: Item
    var onDelete: (Item) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(AppState.self) private var app
    @Query private var looks: [Look]
    @Query private var items: [Item]
    @State private var editing = false

    /// Worn counts come from the calendar: looks on days that have passed.
    private var stats: WearStats { WearStats.compute(for: item.uid, in: looks) }

    var body: some View {
        VStack(spacing: 0) {
            TopBar {
                Button { dismiss() } label: {
                    Image(systemName: "chevron.left").font(.system(size: 15, weight: .light))
                        .frame(width: 36, height: 36, alignment: .leading)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Back")
            } center: {
                if item.isWishlist {
                    Caps("Wishlist", size: 10, weight: .semibold, color: Theme.coral)
                }
            } trailing: {
                Button { editing = true } label: {
                    Image(systemName: "pencil").font(.system(size: 15, weight: .light))
                        .frame(width: 36, height: 36, alignment: .trailing)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Edit")
            }
            .foregroundStyle(Theme.ink)

            if !item.brand.isEmpty {
                VStack(spacing: 5) {
                    Caps(item.brand, size: 11, weight: .medium)
                }
                .multilineTextAlignment(.center)
                .padding(.horizontal, Theme.gutter)
                .padding(.top, 6)
            }

            StoredImage(file: item.imageFile)
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            let stats = self.stats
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
                        Caps("Worn with", size: 9, color: Theme.muted).padding(.horizontal, Theme.gutter)
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 10) {
                                ForEach(partners) { piece in
                                    StoredImage(file: piece.thumbFile).frame(width: 72, height: 72)
                                }
                            }
                            .padding(.horizontal, Theme.gutter)
                        }
                    }
                    .padding(.bottom, 12)
                }
            }

            StickyFooter { bottomButtons }
        }
        .background(Theme.bg)
        .toolbar(.hidden, for: .navigationBar)
        .overlay(alignment: .bottom) {
            if let toast = app.toast {
                ToastView(text: toast).padding(.bottom, 80)
            }
        }
        .fullScreenCover(isPresented: $editing) {
            EditItemsView(items: [item], mode: .edit, onDelete: { deleted in
                editing = false
                onDelete(deleted)
            }, onClose: { editing = false })
        }
    }

    @ViewBuilder
    private var bottomButtons: some View {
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
            Caps(label, size: 9, weight: .semibold)
            Text(value).font(.system(size: 12)).foregroundStyle(Theme.muted)
        }
    }
}
