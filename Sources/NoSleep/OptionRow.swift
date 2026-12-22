import SwiftUI

struct OptionRow: View {
    let title: String
    let detail: String
    let symbol: String
    let isOn: Bool
    let setOn: @MainActor (Bool) -> Void

    var body: some View {
        Toggle(isOn: Binding(get: { isOn }, set: { setOn($0) })) {
            HStack(spacing: 12) {
                Image(systemName: symbol)
                    .font(.system(size: 16))
                    .foregroundStyle(.glassSecondary)
                    .frame(width: 24)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(.glassSecondary)
                }
            }
        }
        .toggleStyle(LitSwitchStyle())
        .geometryGroup()
    }
}
