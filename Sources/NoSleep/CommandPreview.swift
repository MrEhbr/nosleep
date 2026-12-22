import NoSleepCore
import SwiftUI

/// Terminal commands equivalent to the selected options, dimmed while off.
struct CommandPreview: View {
    let controller: SleepController
    let duration: AwakeDuration

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(caffeinate)
            if controller.staysAwakeWithLidClosed {
                Text("sudo pmset -a disablesleep 1")
            }
        }
        .font(.system(size: 12, design: .monospaced))
        .foregroundStyle(controller.session == nil ? Color.glassSecondary : .primary)
        .textSelection(.enabled)
        .frame(maxWidth: .infinity, minHeight: 36, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.quaternary.opacity(0.5), in: .rect(cornerRadius: 10))
    }

    private var caffeinate: String {
        let flags = controller.keepsScreenOn ? "-di" : "-i"
        return "caffeinate \(flags)" + (duration.seconds.map { " -t \($0)" } ?? "")
    }
}
