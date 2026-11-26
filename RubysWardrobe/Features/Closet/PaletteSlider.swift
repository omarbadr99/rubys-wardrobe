import SwiftUI

/// The colour slider: a strip of her own colours, full width inside a pill.
/// The knob is filled with the colour under it and updates while she drags.
struct PaletteSlider: View {
    let stops: [PaletteStop]
    @Binding var value: Double
    var onPick: (PaletteStop) -> Void
    var onClose: (() -> Void)? = nil

    private let knob: CGFloat = 24

    private var current: PaletteStop? { PaletteBuilder.stop(at: value, in: stops) }

    var body: some View {
        HStack(spacing: 14) {
            GeometryReader { geo in
                let track = max(1, geo.size.width - knob)
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(LinearGradient(colors: stops.map(\.color.color), startPoint: .leading, endPoint: .trailing))
                        .frame(height: 6)
                        .padding(.horizontal, knob / 2)
                    Circle()
                        .fill(current?.color.color ?? Theme.ink)
                        .frame(width: knob, height: knob)
                        .overlay(Circle().stroke(Color.white, lineWidth: 2))
                        .shadow(color: .black.opacity(0.18), radius: 4, y: 1)
                        .offset(x: value * track)
                }
                .frame(maxHeight: .infinity)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { drag in
                            let position = min(1, max(0, (drag.location.x - knob / 2) / track))
                            value = position
                            if let stop = PaletteBuilder.stop(at: position, in: stops) { onPick(stop) }
                        }
                )
            }
            .frame(height: 30)
            if let onClose {
                Button(action: onClose) {
                    Image(systemName: "xmark").font(.system(size: 12)).foregroundStyle(Theme.ink)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close colours")
            }
        }
        .padding(.horizontal, 20)
        .frame(height: 52)
        .background(
            Capsule()
                .fill(Theme.bg)
                .shadow(color: .black.opacity(0.10), radius: 18, y: 6)
        )
    }
}
