import SwiftUI

struct SettingRow: View {
    let title: String
    let symbol: String
    var detail: String?
    let isOn: Bool
    let setOn: @MainActor (Bool) -> Void

    var body: some View {
        Toggle(isOn: Binding(get: { isOn }, set: { setOn($0) })) {
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                if let detail {
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(.glassSecondary)
                }
            }
        }
        .toggleStyle(CircleToggleStyle(symbol: symbol))
    }
}
