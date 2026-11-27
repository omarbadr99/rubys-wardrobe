import PhotosUI
import SwiftUI

/// Photos, inside our own screen: the system photo grid in the middle, our
/// top bar, and the main action as a big sticky button below.
struct PhotoPickerScreen: View {
    var onCancel: () -> Void
    var onAdd: ([PhotosPickerItem]) -> Void

    @State private var selection: [PhotosPickerItem] = []

    var body: some View {
        VStack(spacing: 0) {
            TopBar {
                BarButton(title: "Cancel", action: onCancel)
            } center: {
                Caps("Photos", size: 11, weight: .semibold)
            } trailing: {
                EmptyView()
            }

            PhotosPicker(
                selection: $selection,
                maxSelectionCount: 40,
                selectionBehavior: .continuousAndOrdered,
                matching: .images,
                preferredItemEncoding: .automatic
            ) {
                EmptyView()
            }
            .photosPickerStyle(.inline)
            .photosPickerDisabledCapabilities(.selectionActions)
            .photosPickerAccessoryVisibility(.hidden, edges: .all)

            StickyFooter {
                Button(addTitle) { onAdd(selection) }
                    .buttonStyle(SharpButtonStyle(kind: .primary))
                    .disabled(selection.isEmpty)
                    .opacity(selection.isEmpty ? 0.35 : 1)
            }
        }
        .background(Theme.bg)
    }

    private var addTitle: String {
        switch selection.count {
        case 0: return "Select pieces"
        case 1: return "Add 1 piece"
        default: return "Add \(selection.count) pieces"
        }
    }
}
