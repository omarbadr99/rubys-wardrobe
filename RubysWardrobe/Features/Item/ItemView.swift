import SwiftData
import SwiftUI

/// One piece, in one screen: brand and name on top, the piece as large as it
/// can be, then worn details only once she has worn it.
struct ItemView: View {
    @Bindable var item: Item
    var onDelete: (Item) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(AppState.self) private var app
    @State private var editing = false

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

            if !item.brand.isEmpty || !item.name.isEmpty {
                VStack(spacing: 5) {
                    if !item.brand.isEmpty { Caps(item.brand, size: 9, color: Theme.muted) }
                    if !item.name.isEmpty { Caps(item.name, size: 11, weight: .medium) }
                }
                .multilineTextAlignment(.center)
                .padding(.horizontal, Theme.gutter)
                .padding(.top, 6)
            }

            StoredImage(file: item.imageFile)
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            if item.timesWorn > 0 {
                HStack(spacing: 28) {
                    detail("Worn", "\(item.timesWorn) \(item.timesWorn == 1 ? "time" : "times")")
                    if let last = item.lastWorn {
                        detail("Last worn", last.formatted(.dateTime.day().month(.abbreviated)))
                    }
                }
                .padding(.bottom, 14)
            }

            bottomButtons
                .padding(.horizontal, Theme.gutter)
                .padding(.bottom, 12)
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
            HStack(spacing: 10) {
                Button {
                    withAnimation { item.isWishlist = false }
                    app.say("Moved into your closet")
                } label: {
                    HStack(spacing: 8) { Image(systemName: "checkmark").font(.system(size: 11)); Text("I bought it") }
                }
                .buttonStyle(SharpButtonStyle(kind: .secondary))
                Button { app.say("Styling comes with the canvas, next build") } label: {
                    HStack(spacing: 8) { Image(systemName: "plus").font(.system(size: 11)); Text("Style it") }
                }
                .buttonStyle(SharpButtonStyle(kind: .primary))
            }
        } else {
            Button { app.say("The canvas comes in the next build") } label: {
                HStack(spacing: 8) { Image(systemName: "plus").font(.system(size: 11)); Text("Start a new look") }
            }
            .buttonStyle(SharpButtonStyle(kind: .primary))
            .frame(width: 230)
        }
    }

    private func detail(_ label: String, _ value: String) -> some View {
        HStack(spacing: 8) {
            Caps(label, size: 9, weight: .semibold)
            Text(value).font(.system(size: 12)).foregroundStyle(Theme.muted)
        }
    }
}
