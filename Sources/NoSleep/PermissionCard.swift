import SwiftUI

struct PermissionCard: View {
    let title: String
    let decline: () -> Void
    let grant: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Image(systemName: "lock.fill")
                    .foregroundStyle(.orange)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .fontWeight(.semibold)
                    Text("macOS asks for your password once")
                        .font(.caption)
                        .foregroundStyle(.glassSecondary)
                }
            }
            HStack(spacing: 6) {
                Button("Not now", action: decline)
                    .buttonStyle(GlassTileStyle(isLit: false, cornerRadius: 8))
                    .help("Turns off “Stay awake with lid closed”")
                Button("Allow…", action: grant)
                    .buttonStyle(GlassTileStyle(isLit: true, cornerRadius: 8))
            }
            .font(.system(size: 12, weight: .semibold))
            .frame(height: 28)
        }
        .padding(12)
        .background(.quaternary.opacity(0.6), in: .rect(cornerRadius: 12))
    }
}
