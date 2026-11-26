import PhotosUI
import SwiftData
import SwiftUI

struct RootView: View {
    @Environment(AppState.self) private var app
    @Environment(\.modelContext) private var context

    @State private var tab: AppTab = .closet
    @State private var path: [Item] = []
    @State private var showPlusMenu = false
    @State private var showPicker = false
    @State private var picked: [PhotosPickerItem] = []
    @State private var importBatch: ImportBatch?

    var body: some View {
        ZStack(alignment: .bottom) {
            NavigationStack(path: $path) {
                Group {
                    switch tab {
                    case .closet:
                        ClosetView(onAddPieces: { showPicker = true })
                    case .looks:
                        LooksPlaceholderView()
                    }
                }
                .navigationDestination(for: Item.self) { item in
                    ItemView(item: item, onDelete: delete)
                }
            }

            if showPlusMenu {
                Theme.dim
                    .ignoresSafeArea()
                    .onTapGesture { withAnimation(.easeOut(duration: 0.15)) { showPlusMenu = false } }
                    .transition(.opacity)
            }

            if path.isEmpty {
                VStack(spacing: 10) {
                    if let toast = app.toast {
                        ToastView(text: toast).transition(.move(edge: .bottom).combined(with: .opacity))
                    }
                    if showPlusMenu {
                        PlusMenu(
                            onAddPieces: {
                                showPlusMenu = false
                                showPicker = true
                            },
                            onNewLook: {
                                showPlusMenu = false
                                app.say("The canvas comes in the next build")
                            }
                        )
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                    }
                    TabPill(tab: $tab) {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.9)) { showPlusMenu.toggle() }
                    }
                }
                .padding(.bottom, 8)
            }
        }
        .photosPicker(
            isPresented: $showPicker,
            selection: $picked,
            maxSelectionCount: 40,
            selectionBehavior: .ordered,
            matching: .images
        )
        .onChange(of: picked) { _, newValue in
            guard !newValue.isEmpty else { return }
            importBatch = ImportBatch(items: newValue)
            picked = []
        }
        .fullScreenCover(item: $importBatch) { batch in
            ImportFlowView(batch: batch) { message in
                importBatch = nil
                if let message { app.say(message) }
            }
        }
    }

    /// Pops back to the closet first, then deletes, so no screen is left
    /// showing a piece that no longer exists.
    private func delete(_ item: Item) {
        path.removeAll()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
            ImportPipeline.delete(item, in: context)
            app.say("Piece deleted")
        }
    }
}

struct ImportBatch: Identifiable {
    let id = UUID()
    let items: [PhotosPickerItem]
}

/// The small sharp menu that opens above the + button.
struct PlusMenu: View {
    var onAddPieces: () -> Void
    var onNewLook: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            row(symbol: "hanger", title: "Add pieces", action: onAddPieces)
            Rectangle().fill(Theme.line).frame(height: 1)
            row(symbol: "sparkles", title: "New look", action: onNewLook)
        }
        .frame(width: 250)
        .background(Theme.bg)
        .shadow(color: .black.opacity(0.14), radius: 24, y: 8)
    }

    private func row(symbol: String, title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: symbol).font(.system(size: 15, weight: .light)).frame(width: 20)
                Caps(title, size: 11, weight: .medium)
                Spacer()
            }
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 16)
            .frame(height: 50)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
