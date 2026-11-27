import SwiftData
import SwiftUI

@main
struct RubysWardrobeApp: App {
    @State private var appState = AppState()
    private let container = ModelContainerFactory.make()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(appState)
                .preferredColorScheme(.light)
                .tint(Theme.ink)
        }
        .modelContainer(container)
    }
}

/// All storage setup lives here, so turning on iCloud later is a change in
/// one place.
enum ModelContainerFactory {
    static func make() -> ModelContainer {
        let schema = Schema([Item.self, Look.self, LookPiece.self, Lookbook.self, CustomCategory.self])
        let config = ModelConfiguration(schema: schema, cloudKitDatabase: .none)
        do {
            return try ModelContainer(for: schema, configurations: [config])
        } catch {
            fatalError("Could not open the wardrobe database: \(error)")
        }
    }
}
