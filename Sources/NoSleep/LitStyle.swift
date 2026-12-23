import SwiftUI

extension ShapeStyle where Self == Color {
    /// Fill of a switched-on control.
    static var lit: Color { Color(nsColor: .controlAccentColor) }
    /// Text and symbols on `lit`.
    static var onLit: Color { Color(nsColor: .onAccent) }
    /// Secondary text that keeps its contrast on glass.
    static var glassSecondary: Color { .primary.opacity(0.78) }
}

extension NSColor {
    /// Black on light accent colors, white on the others.
    fileprivate static let onAccent = NSColor(name: nil) { _ in
        guard let accent = NSColor.controlAccentColor.usingColorSpace(.sRGB) else { return .white }
        let brightness =
            0.299 * accent.redComponent + 0.587 * accent.greenComponent
            + 0.114 * accent.blueComponent
        return brightness > 0.56 ? .black : .white
    }
}

struct GlassTileStyle: ButtonStyle {
    let isLit: Bool
    let cornerRadius: CGFloat

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .foregroundStyle(isLit ? Color.onLit : .primary)
            .contentShape(.rect(cornerRadius: cornerRadius))
            .background(isLit ? Color.lit : .clear, in: .rect(cornerRadius: cornerRadius))
            .glassEffect(
                isLit ? .identity : .regular.interactive(), in: .rect(cornerRadius: cornerRadius)
            )
            .pointerStyle(.link)
    }
}

struct CircleButtonStyle: ButtonStyle {
    let isLit: Bool
    let diameter: CGFloat
    @Environment(\.accessibilityDifferentiateWithoutColor) private var needsShapeCue

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(isLit ? Color.onLit : .primary)
            .frame(width: diameter, height: diameter)
            .background(isLit ? Color.lit : .primary.opacity(0.1), in: .circle)
            .overlay {
                if isLit, needsShapeCue {
                    Circle().strokeBorder(.primary, lineWidth: 2)
                }
            }
            .opacity(configuration.isPressed ? 0.7 : 1)
            .contentShape(.circle)
            .pointerStyle(.link)
    }
}

/// A full-width row that reacts to clicks anywhere.
struct RowButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .frame(maxWidth: .infinity, alignment: .leading)
            .opacity(configuration.isPressed ? 0.6 : 1)
            .contentShape(.rect)
            .pointerStyle(.link)
    }
}

struct LitSwitchStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button {
            configuration.isOn.toggle()
        } label: {
            HStack {
                configuration.label
                    .transaction { $0.animation = nil }
                Spacer(minLength: 8)
                Capsule()
                    .fill(configuration.isOn ? Color.lit : .primary.opacity(0.2))
                    .frame(width: 46, height: 24)
                    .overlay(alignment: configuration.isOn ? .trailing : .leading) {
                        Capsule()
                            .fill(.white)
                            .frame(width: 27, height: 20)
                            .padding(2)
                    }
            }
        }
        .buttonStyle(RowButtonStyle())
        .animation(.snappy(duration: 0.18), value: configuration.isOn)
    }
}

/// A row whose round symbol lights up when on.
struct CircleToggleStyle: ToggleStyle {
    let symbol: String
    @Environment(\.accessibilityDifferentiateWithoutColor) private var needsShapeCue

    func makeBody(configuration: Configuration) -> some View {
        Button {
            configuration.isOn.toggle()
        } label: {
            HStack(spacing: 10) {
                Image(systemName: symbol)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(configuration.isOn ? Color.onLit : .primary)
                    .frame(width: 28, height: 28)
                    .background(
                        configuration.isOn ? Color.lit : .primary.opacity(0.1), in: .circle
                    )
                    .accessibilityHidden(true)
                configuration.label
                if configuration.isOn, needsShapeCue {
                    Spacer(minLength: 0)
                    Image(systemName: "checkmark")
                        .font(.system(size: 12, weight: .semibold))
                        .accessibilityHidden(true)
                }
            }
        }
        .buttonStyle(RowButtonStyle())
    }
}
