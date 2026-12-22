import AppKit
import NoSleepCore
import SwiftUI

struct AboutView: View {
    static let windowID = "about"

    let updates: UpdateChecker
    let releases: GitHubReleases

    var body: some View {
        VStack(spacing: 18) {
            VStack(spacing: 8) {
                Image(nsImage: NSApplication.shared.applicationIconImage)
                    .resizable()
                    .frame(width: 96, height: 96)
                    .accessibilityHidden(true)
                Text("nosleep")
                    .font(.system(size: 18, weight: .semibold, design: .monospaced))
                Text("Version \(updates.currentVersion)")
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
            }

            VStack(spacing: 8) {
                updateButton
                    .font(.system(size: 13, weight: .semibold))
                    .frame(height: 34)
                Text(statusMessage)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Toggle(
                "Check automatically",
                isOn: Binding(
                    get: { updates.checksAutomatically },
                    set: { updates.setChecksAutomatically($0) })
            )
            .toggleStyle(LitSwitchStyle())

            HStack(spacing: 6) {
                Link("GitHub", destination: releases.projectPage)
                    .pointerStyle(.link)
                Text("·").accessibilityHidden(true)
                Text("MIT License")
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .padding(24)
        .frame(width: 280)
    }

    @ViewBuilder private var updateButton: some View {
        if let version = updates.newVersion {
            Link("Download \(version)", destination: releases.latestPage)
                .buttonStyle(GlassTileStyle(isLit: true, cornerRadius: 10))
        } else {
            Button("Check for Updates") {
                Task { await updates.check() }
            }
            .buttonStyle(GlassTileStyle(isLit: false, cornerRadius: 10))
            .disabled(updates.status == .checking)
        }
    }

    private var statusMessage: String {
        switch updates.status {
        case .unknown: "Asks GitHub for the latest version"
        case .checking: "Checking…"
        case .upToDate: "You have the latest version"
        case .available: "A new version is available"
        case .failed: "Couldn't reach GitHub. Try again later"
        }
    }
}
