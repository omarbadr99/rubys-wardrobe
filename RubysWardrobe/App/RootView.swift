import PhotosUI
import SwiftData
import SwiftUI

struct RootView: View {
    @Environment(AppState.self) private var app
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase

    @State private var tab: AppTab = .closet
    @State private var path: [Route] = []
    @State private var showPlusMenu = false
    @State private var importBatch: ImportBatch?

    var body: some View {
        ZStack(alignment: .bottom) {
            NavigationStack(path: $path) {
                Group {
                    switch tab {
                    case .closet:
                        ClosetView(onAddPieces: startImport)
                    case .looks:
                        LooksView()
                    }
                }
                .navigationDestination(for: Route.self) { route in
                    Group {
                        switch route {
                        case .item(let item):
                            ItemView(item: item, onDelete: delete)
                        case .settings:
                            SettingsView { if !path.isEmpty { path.removeLast() } }
                        case .lookbook(let book):
                            LookbookPage(book: book) { if !path.isEmpty { path.removeLast() } }
                        }
                    }
                    .toolbar(.hidden, for: .navigationBar)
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
                                startImport()
                            },
                            onNewLook: {
                                showPlusMenu = false
                                app.canvasRequest = CanvasRequest()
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
        .fullScreenCover(item: Binding(get: { app.canvasRequest }, set: { app.canvasRequest = $0 })) { request in
            CanvasView(request: request) { message in
                app.canvasRequest = nil
                if let message { app.say(message) }
            }
        }
        .onAppear { Joined.update(context) }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                Joined.update(context)
                BackupService.autoBackupIfDue(context)
            }
        }
        .fullScreenCover(item: $importBatch) { _ in
            ImportFlowView { message in
                importBatch = nil
                if let message { app.say(message) }
            }
        }
    }

    private func startImport() {
        importBatch = ImportBatch()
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

/// Pages that slide in from the right (and swipe back from the left edge).
enum Route: Hashable {
    case item(Item)
    case settings
    /// nil is All my looks.
    case lookbook(Lookbook?)
}

/// One run of the add-pieces flow.
struct ImportBatch: Identifiable {
    let id = UUID()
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
