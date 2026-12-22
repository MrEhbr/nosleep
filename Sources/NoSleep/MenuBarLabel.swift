import NoSleepCore
import SwiftUI

struct MenuBarLabel: View {
    let controller: SleepController

    var body: some View {
        Image(systemName: controller.session == nil ? "moon.zzz" : "sun.max.fill")
            .accessibilityLabel(controller.session == nil ? "NoSleep, off" : "NoSleep, awake")
        if let remaining = controller.session?.remainingLabel(at: controller.lastUpdate) {
            Text(remaining)
        }
    }
}
