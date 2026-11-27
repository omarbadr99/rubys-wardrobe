import SwiftData
import SwiftUI

/// One piece, in one screen: its category in the bar, the piece as large as
/// it can be, worn details once she has worn it, and an endless strip of
/// all her pieces. Swiping the big image or the strip moves between pieces;
/// the piece in the centre of the strip is always the one shown.
struct ItemView: View {
    var onDelete: (Item) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(AppState.self) private var app
    @Query private var looks: [Look]
    @Query(sort: \Item.createdAt, order: .reverse) private var items: [Item]

    /// Both scrollers index a long virtual list (the pieces repeated), so
    /// they never run out. The piece is `items[index % items.count]`.
    @State private var pagePosition: Int?
    @State private var stripPosition: Int?
    @State private var ready = false
    @State private var stripReady = false
    @State private var editing = false
    private let opened: Item
    private let copies = 200
    private let thumb: CGFloat = 52

    init(item: Item, onDelete: @escaping (Item) -> Void) {
        self.onDelete = onDelete
        self.opened = item
    }

    private var total: Int { items.count * copies }

    private func piece(at index: Int) -> Item { items[index % items.count] }

    /// The piece on screen.
    private var current: Item {
        guard !items.isEmpty, let p = pagePosition ?? stripPosition else { return opened }
        return piece(at: p)
    }

    var body: some View {
        let item = current
        let stats = WearStats.compute(for: item.uid, in: looks)
        VStack(spacing: 0) {
            TopBar {
                IconButton(systemName: "chevron.left", label: "Back") { dismiss() }
            } center: {
                VStack(spacing: 4) {
                    Caps(item.categoryDisplay, size: 11, weight: .semibold)
                    if item.isWishlist {
                        Caps("Wishlist", size: 9, weight: .medium, color: Theme.coral)
                    } else if !item.brand.isEmpty {
                        Caps(item.brand, size: 9, color: Theme.muted)
                    }
                }
                .padding(.horizontal, 52)
            } trailing: {
                IconButton(systemName: "pencil", label: "Edit") { editing = true }
            }

            if items.isEmpty {
                StoredImage(file: opened.imageFile)
                    .padding(16)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                pager.opacity(ready ? 1 : 0)
            }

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
                                ForEach(partners) { partner in
                                    Button { jump(to: partner) } label: {
                                        StoredImage(file: partner.thumbFile).frame(width: 64, height: 64)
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
                strip.opacity(stripReady ? 1 : 0)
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
        .sensoryFeedback(.selection, trigger: item.uid)
        .onAppear(perform: start)
        .onChange(of: pagePosition) { _, p in
            guard let p, p != stripPosition else { return }
            withAnimation(.easeOut(duration: 0.25)) { stripPosition = p }
        }
        .onChange(of: stripPosition) { _, p in
            guard let p, p != pagePosition else { return }
            pagePosition = p
        }
        .onChange(of: items.count) { _, _ in recentre(on: item) }
        .fullScreenCover(isPresented: $editing) {
            EditItemsView(items: [item], mode: .edit, onDelete: { deleted in
                editing = false
                onDelete(deleted)
            }, onClose: { editing = false })
        }
    }

    // MARK: - Scrollers

    /// The big image: one piece per page, swipe for the next or previous.
    private var pager: some View {
        ScrollView(.horizontal) {
            LazyHStack(spacing: 0) {
                ForEach(0..<total, id: \.self) { i in
                    StoredImage(file: piece(at: i).imageFile)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                        .containerRelativeFrame([.horizontal, .vertical])
                }
            }
            .scrollTargetLayout()
        }
        .scrollIndicators(.hidden)
        .scrollTargetBehavior(.paging)
        .scrollPosition(id: $pagePosition)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// Every piece, small, endlessly. The one in the centre is selected.
    private var strip: some View {
        GeometryReader { geo in
            ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                LazyHStack(spacing: 6) {
                    ForEach(0..<total, id: \.self) { i in
                        Button {
                            withAnimation(.easeOut(duration: 0.25)) { stripPosition = i }
                        } label: {
                            StoredImage(file: piece(at: i).thumbFile)
                                .padding(4)
                                .frame(width: thumb, height: thumb)
                                .opacity(i == stripPosition ? 1 : 0.4)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollIndicators(.hidden)
            .contentMargins(.horizontal, max(0, (geo.size.width - thumb) / 2), for: .scrollContent)
            .scrollTargetBehavior(.viewAligned)
            .scrollPosition(id: $stripPosition, anchor: .center)
            .onAppear {
                // Centre the opened piece before showing the strip.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                    if let p = stripPosition { proxy.scrollTo(p, anchor: .center) }
                    DispatchQueue.main.async { stripReady = true }
                }
            }
            }
        }
        .frame(height: thumb + 14)
    }

    // MARK: - Moving between pieces

    /// Opens on the tapped piece, in the middle of the endless list.
    private func start() {
        guard !ready else { return }
        recentre(on: opened)
        DispatchQueue.main.async { ready = true }
    }

    private func recentre(on item: Item) {
        guard !items.isEmpty else { return }
        let index = items.firstIndex { $0.uid == item.uid } ?? 0
        let middle = (copies / 2) * items.count + index
        pagePosition = middle
        stripPosition = middle
    }

    /// From Worn with: the nearest copy of that piece.
    private func jump(to target: Item) {
        guard let index = items.firstIndex(where: { $0.uid == target.uid }) else { return }
        let base = ((pagePosition ?? 0) / items.count) * items.count
        withAnimation(.easeOut(duration: 0.25)) { stripPosition = base + index }
    }

    // MARK: - Pieces of the screen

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
