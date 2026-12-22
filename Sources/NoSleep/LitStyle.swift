import SwiftUI

/// Colors of a switched-on control: the inverse of the panel's own scheme.
struct LitStyle {
    let fill: Color
    let content: Color

    init(_ scheme: ColorScheme) {
        fill = scheme == .dark ? Color(white: 0.92) : Color(white: 0.16)
        content = scheme == .dark ? Color(white: 0.12) : .white
    }
}

struct GlassTileStyle: ButtonStyle {
    let isLit: Bool
    let cornerRadius: CGFloat
    @Environment(\.colorScheme) private var scheme

    func makeBody(configuration: Configuration) -> some View {
        let lit = LitStyle(scheme)
        configuration.label
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .foregroundStyle(isLit ? AnyShapeStyle(lit.content) : AnyShapeStyle(.primary))
            .contentShape(.rect(cornerRadius: cornerRadius))
            .background(isLit ? lit.fill : .clear, in: .rect(cornerRadius: cornerRadius))
            .glassEffect(
                isLit ? .identity : .regular.interactive(), in: .rect(cornerRadius: cornerRadius)
            )
            .pointerStyle(.link)
    }
}

struct LitSwitchStyle: ToggleStyle {
    @Environment(\.colorScheme) private var scheme

    func makeBody(configuration: Configuration) -> some View {
        let lit = LitStyle(scheme)
        Button {
            configuration.isOn.toggle()
        } label: {
            HStack {
                configuration.label
                    .transaction { $0.animation = nil }
                Spacer(minLength: 8)
                Capsule()
                    .fill(configuration.isOn ? AnyShapeStyle(lit.fill) : AnyShapeStyle(.tertiary))
                    .frame(width: 38, height: 22)
                    .overlay(alignment: configuration.isOn ? .trailing : .leading) {
                        Circle()
                            .fill(configuration.isOn ? lit.content : .white)
                            .padding(2)
                    }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .pointerStyle(.link)
        .animation(.snappy(duration: 0.18), value: configuration.isOn)
    }
}

extension ShapeStyle where Self == Color {
    /// Secondary text that keeps its contrast on glass.
    static var glassSecondary: Color { .primary.opacity(0.78) }
}
