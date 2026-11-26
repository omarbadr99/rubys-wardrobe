import SwiftUI

/// Placeholder for the Looks tab until phase 3 (calendar and lookbooks).
struct LooksPlaceholderView: View {
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "calendar")
                .font(.system(size: 34, weight: .ultraLight))
                .foregroundStyle(Theme.line)
                .padding(.bottom, 8)
            Text("Looks").font(Theme.display(34)).foregroundStyle(Theme.ink)
            Text("The calendar and lookbooks come in a later build.")
                .font(.system(size: 13))
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.horizontal, Theme.gutter)
        .padding(.bottom, 80)
        .background(Theme.bg)
        .toolbar(.hidden, for: .navigationBar)
    }
}
