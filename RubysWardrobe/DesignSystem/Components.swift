import SwiftUI

/// A stored cutout, read from disk (and cached).
struct StoredImage: View {
    let file: String

    var body: some View {
        if let ui = ImageStore.image(file) {
            Image(uiImage: ui)
                .resizable()
                .scaledToFit()
        } else {
            Rectangle().fill(Theme.warm)
        }
    }
}

/// The floating tab pill: closet, add, looks. The only rounded control.
struct TabPill: View {
    @Binding var tab: AppTab
    var onPlus: () -> Void

    var body: some View {
        HStack(spacing: 30) {
            tabButton(.closet, symbol: "hanger")
            Button(action: onPlus) {
                Image(systemName: "plus")
                    .font(.system(size: 18, weight: .regular))
                    .foregroundStyle(Color.white)
                    .frame(width: 46, height: 46)
                    .background(Circle().fill(Theme.ink))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Add")
            tabButton(.looks, symbol: "calendar")
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 7)
        .background(
            Capsule()
                .fill(Theme.bg)
                .shadow(color: .black.opacity(0.10), radius: 18, y: 6)
        )
    }

    private func tabButton(_ value: AppTab, symbol: String) -> some View {
        Button { tab = value } label: {
            Image(systemName: symbol)
                .font(.system(size: 17, weight: .light))
                .foregroundStyle(tab == value ? Theme.ink : Theme.muted)
                .frame(width: 36, height: 36)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(value == .closet ? "Closet" : "Looks")
    }
}

enum AppTab { case closet, looks }

/// The caption under a grid tile: "Wishlist" in coral, or an empty line
/// so every tile keeps the same height.
struct WishlistCaption: View {
    let isWishlist: Bool

    var body: some View {
        Caps(isWishlist ? "Wishlist" : " ", size: 9, weight: .medium, color: Theme.coral)
    }
}

/// The selected colour, shown as a sharp chip with ×. Tapping it clears the colour.
struct ColourTag: View {
    let color: RGB
    var onClear: () -> Void

    var body: some View {
        Button(action: onClear) {
            HStack(spacing: 8) {
                Circle().fill(color.color).frame(width: 16, height: 16)
                    .overlay(Circle().stroke(Theme.line, lineWidth: 0.5))
                Image(systemName: "xmark").font(.system(size: 10, weight: .semibold))
            }
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 10)
            .frame(height: 32)
            .overlay(Rectangle().stroke(Theme.ink, lineWidth: 1))
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Clear colour")
    }
}

/// A label above a borderless field with a hairline under it.
struct UnderlineField: View {
    let label: String
    @Binding var text: String
    var placeholder: String = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Caps(label, size: 10, color: Theme.muted)
            TextField(placeholder, text: $text)
                .font(.system(size: 17))
                .foregroundStyle(Theme.ink)
                .textInputAutocapitalization(.words)
                .autocorrectionDisabled()
            Rectangle().fill(Theme.ink).frame(height: 1)
        }
    }
}

/// Short message that appears above the tab pill and fades out.
struct ToastView: View {
    let text: String

    var body: some View {
        Caps(text, size: 10, weight: .medium, color: .white)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity)
            .background(Theme.ink)
            .padding(.horizontal, Theme.gutter)
    }
}

/// Page dots for swipeable pages.
struct PageDots: View {
    let count: Int
    let current: Int

    var body: some View {
        HStack(spacing: 7) {
            ForEach(0..<count, id: \.self) { i in
                Circle()
                    .fill(i == current ? Theme.ink : Theme.line)
                    .frame(width: 5, height: 5)
            }
        }
    }
}

/// App-wide state shared by the screens: the toast.
@Observable
final class AppState {
    var toast: String?
    /// Set to open the look canvas from anywhere (+ menu, item, wishlist, calendar).
    var canvasRequest: CanvasRequest?
    private var toastToken = 0

    func say(_ text: String) {
        toastToken += 1
        let token = toastToken
        withAnimation(.easeOut(duration: 0.2)) { toast = text }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) { [weak self] in
            guard let self, self.toastToken == token else { return }
            withAnimation(.easeIn(duration: 0.2)) { self.toast = nil }
        }
    }
}
