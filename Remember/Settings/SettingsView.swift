import KeyboardShortcuts
import RememberKit
import ServiceManagement
import SwiftUI

struct SettingsView: View {
    var body: some View {
        TabView {
            Tab("General", systemImage: "gearshape") { GeneralSettingsView() }
            Tab("Accounts", systemImage: "person.crop.circle") { AccountsSettingsView() }
        }
        .frame(width: 460)
    }
}

private struct GeneralSettingsView: View {
    @AppStorage(ReadingPace.defaultsKey) private var minutesPerPage = ReadingPace.defaultMinutesPerPage
    @State private var loginStatus = SMAppService.mainApp.status
    @State private var loginError: String?

    var body: some View {
        Form {
            KeyboardShortcuts.Recorder("Command bar:", name: .toggleCommandBar)

            Stepper(value: $minutesPerPage, in: ReadingPace.range, step: ReadingPace.step) {
                Text("Reading pace: \(minutesPerPage, format: .number.precision(.fractionLength(1))) min per page")
            }

            Toggle("Open at login", isOn: Binding(get: { loginStatus == .enabled }, set: setOpenAtLogin))
            LabeledContent("Status", value: statusText)
            if loginStatus == .requiresApproval {
                Text("macOS needs you to approve this in System Settings.")
                    .foregroundStyle(.secondary)
                Button("Open Login Items") { SMAppService.openSystemSettingsLoginItems() }
            }
            if let loginError {
                Text(loginError).foregroundStyle(.red)
            }
        }
        .formStyle(.grouped)
        .onAppear { loginStatus = SMAppService.mainApp.status }
    }

    private var statusText: String {
        switch loginStatus {
        case .enabled: "Enabled"
        case .requiresApproval: "Needs approval"
        default: "Off"
        }
    }

    private func setOpenAtLogin(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            loginError = nil
        } catch {
            loginError = error.localizedDescription
        }
        loginStatus = SMAppService.mainApp.status
    }
}
