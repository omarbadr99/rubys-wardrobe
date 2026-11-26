import SwiftUI

/// Colours and type from the Figma kit: white ground, near-black ink, small
/// tracked capitals, a Didone for rare display moments. Buttons are sharp;
/// only the tab pill is rounded.
enum Theme {
    static let bg = Color.white
    static let ink = Color(red: 0.07, green: 0.07, blue: 0.07)
    static let muted = Color(red: 0.54, green: 0.53, blue: 0.52)
    static let line = Color(red: 0.89, green: 0.885, blue: 0.875)
    static let warm = Color(red: 0.957, green: 0.949, blue: 0.937)
    static let warmDeep = Color(red: 0.914, green: 0.898, blue: 0.875)
    static let coral = Color(red: 0.91, green: 0.42, blue: 0.35)
    static let dim = Color.black.opacity(0.22)

    static let gutter: CGFloat = 20

    /// Didot ships with iOS and is the closest system face to Bodoni.
    static func display(_ size: CGFloat) -> Font { .custom("Didot", size: size) }
}

/// Small uppercase label, the voice of the whole app.
struct Caps: View {
    let text: String
    var size: CGFloat = 10
    var weight: Font.Weight = .regular
    var color: Color = Theme.ink

    init(_ text: String, size: CGFloat = 10, weight: Font.Weight = .regular, color: Color = Theme.ink) {
        self.text = text
        self.size = size
        self.weight = weight
        self.color = color
    }

    var body: some View {
        Text(text.uppercased())
            .font(.system(size: size, weight: weight))
            .tracking(size * 0.1)
            .foregroundStyle(color)
    }
}

struct SharpButtonStyle: ButtonStyle {
    enum Kind { case primary, secondary, destructive }
    var kind: Kind = .primary
    var height: CGFloat = 48

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 11, weight: .semibold))
            .tracking(1.1)
            .textCase(.uppercase)
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .foregroundStyle(kind == .secondary ? Theme.ink : Color.white)
            .background(background)
            .overlay(Rectangle().stroke(kind == .secondary ? Theme.ink : Color.clear, lineWidth: 1))
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.75 : 1)
    }

    private var background: Color {
        switch kind {
        case .primary: return Theme.ink
        case .secondary: return Theme.bg
        case .destructive: return Theme.coral
        }
    }
}

/// Text-only top bar button (CANCEL, DONE, SELECT ALL).
struct BarButton: View {
    let title: String
    var color: Color = Theme.muted
    var weight: Font.Weight = .regular
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Caps(title, size: 10, weight: weight, color: color)
                .padding(.vertical, 10)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// A top bar with a left, centre and right slot, like the Figma screens.
struct TopBar<Leading: View, Center: View, Trailing: View>: View {
    @ViewBuilder var leading: Leading
    @ViewBuilder var center: Center
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(spacing: 0) {
            leading.frame(maxWidth: .infinity, alignment: .leading)
            center.frame(maxWidth: .infinity, alignment: .center)
            trailing.frame(maxWidth: .infinity, alignment: .trailing)
        }
        .frame(height: 44)
        .padding(.horizontal, Theme.gutter)
    }
}
