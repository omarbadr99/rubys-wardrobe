import SwiftData
import SwiftUI

/// Edit one piece (from the pencil) or add details to a batch of new pieces,
/// swiping between them. Changes are kept as drafts until DONE.
struct EditItemsView: View {
    enum Mode { case edit, newBatch }

    let items: [Item]
    let mode: Mode
    var onDelete: ((Item) -> Void)?
    var onClose: () -> Void

    @Environment(\.modelContext) private var context
    @State private var index = 0
    @State private var drafts: [UUID: Draft]
    @State private var confirmDelete = false

    struct Draft {
        var category: Category = .top
        var brand: String = ""
        var name: String = ""
        var isWishlist: Bool = false
    }

    init(items: [Item], mode: Mode, onDelete: ((Item) -> Void)? = nil, onClose: @escaping () -> Void) {
        self.items = items
        self.mode = mode
        self.onDelete = onDelete
        self.onClose = onClose
        var initial: [UUID: Draft] = [:]
        for item in items {
            initial[item.uid] = Draft(category: item.category, brand: item.brand, name: item.name, isWishlist: item.isWishlist)
        }
        _drafts = State(initialValue: initial)
    }

    var body: some View {
        VStack(spacing: 0) {
            TopBar {
                EmptyView()
            } center: {
                Caps(items.count > 1 ? "\(index + 1) / \(items.count)" : (mode == .edit ? "Edit" : "Details"), size: 10, weight: .semibold)
            } trailing: {
                EmptyView()
            }

            TabView(selection: $index) {
                ForEach(Array(items.enumerated()), id: \.element.uid) { i, item in
                    page(for: item).tag(i)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))

            if items.count > 1 {
                PageDots(count: items.count, current: index).padding(.bottom, 14)
            }

            StickyFooter {
                Button(mode == .edit ? "Cancel" : "Skip") { onClose() }
                    .buttonStyle(SharpButtonStyle(kind: .secondary))
                Button("Done") {
                    apply()
                    onClose()
                }
                .buttonStyle(SharpButtonStyle(kind: .primary))
            }
        }
        .background(Theme.bg)
        .sheet(isPresented: $confirmDelete) {
            DeleteConfirmSheet {
                confirmDelete = false
                if items.indices.contains(index) { onDelete?(items[index]) }
            } onCancel: {
                confirmDelete = false
            }
            .presentationDetents([.height(250)])
            .presentationCornerRadius(16)
        }
    }

    private func draft(_ id: UUID) -> Binding<Draft> {
        Binding(
            get: { drafts[id] ?? Draft() },
            set: { drafts[id] = $0 }
        )
    }

    private func page(for item: Item) -> some View {
        let binding = draft(item.uid)
        return ScrollView {
            VStack(spacing: 22) {
                StoredImage(file: item.thumbFile)
                    .frame(height: 300)
                    .frame(maxWidth: .infinity)
                VStack(alignment: .leading, spacing: 8) {
                    Caps("Category", size: 9, color: Theme.muted)
                    CategoryPicker(selection: binding.category)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                UnderlineField(label: "Brand", text: binding.brand, placeholder: "Zara")
                UnderlineField(label: "Name", text: binding.name, placeholder: "Wide-leg jeans")
                HStack(spacing: 12) {
                    Caps("Wishlist", size: 10, weight: .medium)
                    Toggle("Wishlist", isOn: binding.isWishlist)
                        .labelsHidden()
                        .tint(Theme.ink)
                }
                .frame(maxWidth: .infinity)
                if mode == .edit && onDelete != nil {
                    Button { confirmDelete = true } label: {
                        HStack(spacing: 8) { Image(systemName: "trash").font(.system(size: 11)); Text("Delete piece") }
                    }
                    .buttonStyle(SharpButtonStyle(kind: .secondary))
                    .padding(.top, 6)
                }
            }
            .padding(.horizontal, Theme.gutter)
            .padding(.vertical, 10)
        }
        .scrollDismissesKeyboard(.immediately)
    }

    private func apply() {
        for item in items {
            guard let d = drafts[item.uid] else { continue }
            item.category = d.category
            item.brand = d.brand.trimmingCharacters(in: .whitespaces)
            item.name = d.name.trimmingCharacters(in: .whitespaces)
            item.isWishlist = d.isWishlist
        }
        try? context.save()
    }
}

/// Category as a row of small text tabs; the chosen one is underlined.
struct CategoryPicker: View {
    @Binding var selection: Category

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 18) {
                ForEach(Category.allCases) { c in
                    Button { selection = c } label: {
                        VStack(spacing: 5) {
                            Caps(c.short, size: 10, weight: selection == c ? .semibold : .regular,
                                 color: selection == c ? Theme.ink : Theme.muted)
                            Rectangle().fill(selection == c ? Theme.ink : Color.clear).frame(height: 1)
                        }
                        .fixedSize()
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, 4)
        }
    }
}

struct DeleteConfirmSheet: View {
    var onDelete: () -> Void
    var onCancel: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            Caps("Delete this piece?", size: 12, weight: .semibold)
                .padding(.top, 28)
            Text("It will be removed from your closet. This can't be undone.")
                .font(.system(size: 13))
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
            Spacer(minLength: 8)
            Button("Delete", action: onDelete).buttonStyle(SharpButtonStyle(kind: .destructive))
            Button("Cancel", action: onCancel).buttonStyle(SharpButtonStyle(kind: .secondary))
        }
        .padding(.horizontal, Theme.gutter)
        .padding(.bottom, 16)
    }
}
