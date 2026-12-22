import NoSleepCore
import SwiftUI

struct NoticeBanner: View {
    let notice: Notice
    let dismiss: () -> Void
    let restoreSleep: () -> Void
    let grantPermission: () -> Void

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: notice.isError ? "exclamationmark.triangle.fill" : "info.circle.fill")
                .foregroundStyle(notice.isError ? .red : .orange)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 6) {
                Text(notice.message)
                    .fixedSize(horizontal: false, vertical: true)
                if notice == .sleepDisabledOutside {
                    Button("Restore normal sleep", systemImage: "moon.zzz", action: restoreSleep)
                        .controlSize(.small)
                        .pointerStyle(.link)
                }
                if notice.isPermissionProblem {
                    Button("Allow…", systemImage: "lock.open", action: grantPermission)
                        .controlSize(.small)
                        .pointerStyle(.link)
                        .help("Asks for an administrator password once")
                }
            }
            .font(.subheadline)
            Spacer(minLength: 0)

            Button("Dismiss", systemImage: "xmark", action: dismiss)
                .labelStyle(.iconOnly)
                .buttonStyle(.plain)
                .pointerStyle(.link)
                .foregroundStyle(.glassSecondary)
        }
        .padding(10)
        .background(.quaternary.opacity(0.6), in: .rect(cornerRadius: 8))
    }
}
