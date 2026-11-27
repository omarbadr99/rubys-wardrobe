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
        var category: CategoryDef = Categories.builtIn[2]
        var brand: String = ""
        var isWishlist: Bool = false
    }

    init(items: [Item], mode: Mode, onDelete: ((Item) -> Void)? = nil, onClose: @escaping () -> Void) {
        self.items = items
        self.mode = mode
        self.onDelete = onDelete
        self.onClose = onClose
        var initial: [UUID: Draft] = [:]
        for item in items {
            initial[item.uid] = Draft(category: item.categoryDef, brand: item.brand, isWishlist: item.isWishlist)
        }
        _drafts = State(initialValue: initial)
    }

    var body: some View {
        VStack(spacing: 0) {
            TopBar {
                BarButton(title: mode == .edit ? "Cancel" : "Skip") { onClose() }
            } center: {
                Caps(items.count > 1 ? "\(index + 1) / \(items.count)" : (mode == .edit ? "Edit" : "Details"), size: 10, weight: .semibold)
            } trailing: {
                if mode == .edit && onDelete != nil {
                    BarButton(title: "Delete", color: Theme.coral) { confirmDelete = true }
                }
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
                HStack(spacing: 12) {
                    Caps("Wishlist", size: 10, weight: .medium)
                    Toggle("Wishlist", isOn: binding.isWishlist)
                        .labelsHidden()
                        .tint(Theme.ink)
                }
                .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, Theme.gutter)
            .padding(.vertical, 10)
        }
        .scrollDismissesKeyboard(.immediately)
    }

    private func apply() {
        for item in items {
            guard let d = drafts[item.uid] else { continue }
            item.setCategory(d.category)
            item.brand = d.brand.trimmingCharacters(in: .whitespaces)
            item.isWishlist = d.isWishlist
        }
        try? context.save()
    }
}

/// Every category as a row of small text tabs (the chosen one underlined),
/// ending with "+ New" to make her own.
struct CategoryPicker: View {
    @Binding var selection: CategoryDef

    @Query(sort: \CustomCategory.createdAt) private var custom: [CustomCategory]
    @State private var creating = false

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 18) {
                    ForEach(Categories.all(custom: custom)) { c in
                        Button { selection = c } label: {
                            VStack(spacing: 5) {
                                Caps(c.name, size: 10, weight: selection.name == c.name ? .semibold : .regular,
                                     color: selection.name == c.name ? Theme.ink : Theme.muted)
                                Rectangle().fill(selection.name == c.name ? Theme.ink : Color.clear).frame(height: 1)
                            }
                            .fixedSize()
                        }
                        .buttonStyle(.plain)
                        .id(c.name)
                    }
                    Button { creating = true } label: {
                        Caps("+ New", size: 10, weight: .semibold)
                            .padding(.horizontal, 10)
                            .frame(height: 26)
                            .overlay(Rectangle().stroke(Theme.ink, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.vertical, 4)
            }
            .onAppear { proxy.scrollTo(selection.name, anchor: .center) }
        }
        .sheet(isPresented: $creating) {
            NewCategorySheet { def in
                selection = def
                creating = false
            }
            .presentationDetents([.height(360)])
            .presentationCornerRadius(16)
        }
    }
}

/// Make a new category: a name, and where its pieces go on the canvas.
struct NewCategorySheet: View {
    var onCreate: (CategoryDef) -> Void

    @Environment(\.modelContext) private var context
    @Query private var custom: [CustomCategory]
    @State private var name = ""
    @State private var kind: Category = .top

    private var trimmed: String { name.trimmingCharacters(in: .whitespaces) }

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            Caps("New category", size: 10, weight: .semibold)
                .frame(maxWidth: .infinity)
                .padding(.top, 24)
            UnderlineField(label: "Name", text: $name, placeholder: "Knit vests")
            VStack(alignment: .leading, spacing: 10) {
                Caps("Where it goes on the canvas", size: 9, color: Theme.muted)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(Category.allCases) { k in
                            Button { kind = k } label: {
                                Caps(k.short, size: 10, weight: .medium, color: kind == k ? .white : Theme.ink)
                                    .padding(.horizontal, 12)
                                    .frame(height: 32)
                                    .background(kind == k ? Theme.ink : Theme.bg)
                                    .overlay(Rectangle().stroke(Theme.ink, lineWidth: 1))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(1)
                }
            }
            Spacer(minLength: 0)
            Button("Create") { create() }
                .buttonStyle(SharpButtonStyle(kind: .primary))
                .disabled(trimmed.isEmpty)
                .opacity(trimmed.isEmpty ? 0.35 : 1)
        }
        .padding(.horizontal, Theme.gutter)
        .padding(.bottom, 16)
    }

    private func create() {
        guard !trimmed.isEmpty else { return }
        if let existing = Categories.all(custom: custom).first(where: { $0.name.lowercased() == trimmed.lowercased() }) {
            onCreate(existing)
            return
        }
        let category = CustomCategory(name: trimmed, kind: kind)
        context.insert(category)
        try? context.save()
        onCreate(category.def)
    }
}

struct DeleteConfirmSheet: View {
    var title: String = "Delete this piece?"
    var message: String = "It will be removed from your closet and from any looks it is in."
    var confirm: String = "Delete"
    var onDelete: () -> Void
    var onCancel: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            Caps(title, size: 12, weight: .semibold)
                .padding(.top, 28)
            Text(message)
                .font(.system(size: 13))
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
            Spacer(minLength: 8)
            Button(confirm, action: onDelete).buttonStyle(SharpButtonStyle(kind: .destructive))
            Button("Cancel", action: onCancel).buttonStyle(SharpButtonStyle(kind: .secondary))
        }
        .padding(.horizontal, Theme.gutter)
        .padding(.bottom, 16)
    }
}
