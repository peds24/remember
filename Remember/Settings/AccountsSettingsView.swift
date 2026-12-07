import AppKit
import RememberKit
import SwiftUI

/// My Google Books key and Metron login, saved in the Keychain.
struct AccountsSettingsView: View {
    @Environment(\.services) private var services

    var body: some View {
        if let services {
            AccountsForm(credentials: services.credentials, http: services.http)
        }
    }
}

private struct AccountsForm: View {
    let credentials: any CredentialStore
    let http: any HTTPClient

    @State private var googleKey = ""
    @State private var metronUser = ""
    @State private var metronPass = ""
    @State private var saveError: CredentialKey?
    @State private var googleResult: String?
    @State private var metronResult: String?
    @State private var checking: Set<String> = []
    @FocusState private var focus: CredentialKey?

    var body: some View {
        Form {
            Section("Google Books") {
                field(.googleBooksKey, SecureField("API key", text: $googleKey))
                checkRow("google", result: googleResult, action: checkGoogle)
            }
            Section("Metron") {
                field(.metronUsername, TextField("Username", text: $metronUser))
                field(.metronPassword, SecureField("Password", text: $metronPass))
                checkRow("metron", result: metronResult, action: checkMetron)
            }
            Text("Saved in your Mac's keychain. After an update, macOS may ask to let Remember use it again.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .formStyle(.grouped)
        .onAppear {
            googleKey = credentials.get(.googleBooksKey) ?? ""
            metronUser = credentials.get(.metronUsername) ?? ""
            metronPass = credentials.get(.metronPassword) ?? ""
        }
        .onChange(of: focus) { old, _ in
            if let old { save(old) }
        }
        // Quitting or closing the window doesn't move focus, so a value
        // still in its field is saved here too.
        .onDisappear(perform: saveAll)
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)) { _ in
            saveAll()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.willCloseNotification)) { _ in
            saveAll()
        }
    }

    // MARK: Rows

    private func field(_ key: CredentialKey, _ control: some View) -> some View {
        VStack(alignment: .leading) {
            control.focused($focus, equals: key).onSubmit { save(key) }
            if saveError == key {
                Text("Couldn't save to the keychain").font(.footnote).foregroundStyle(.red)
            }
        }
    }

    private func checkRow(_ id: String, result: String?, action: @escaping () async -> Void) -> some View {
        HStack {
            Button("Check") {
                Task {
                    checking.insert(id)
                    await action()
                    checking.remove(id)
                }
            }
            .disabled(checking.contains(id))
            if checking.contains(id) {
                ProgressView().controlSize(.small)
            } else if let result {
                Text(result).foregroundStyle(result == "Works" ? Color.secondary : Color.red)
            }
        }
    }

    // MARK: Saving

    private func value(_ key: CredentialKey) -> String {
        switch key {
        case .googleBooksKey: googleKey
        case .metronUsername: metronUser
        case .metronPassword: metronPass
        }
    }

    private func saveAll() {
        for key in CredentialKey.allCases { save(key) }
    }

    private func save(_ key: CredentialKey) {
        let trimmed = value(key).trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed != (credentials.get(key) ?? "") else { return }
        do {
            try credentials.set(trimmed, for: key)
            if saveError == key { saveError = nil }
        } catch {
            saveError = key
        }
    }

    // MARK: Checks

    private func checkGoogle() async {
        save(.googleBooksKey)
        guard credentials.get(.googleBooksKey) != nil else {
            googleResult = "No key set"
            return
        }
        let client = GoogleBooksClient(http: http, credentials: credentials)
        do {
            _ = try await client.lookup(isbn13: "9780593135204")
            googleResult = "Works"
        } catch {
            googleResult = Self.message(error, google: true)
        }
    }

    private func checkMetron() async {
        save(.metronUsername)
        save(.metronPassword)
        let client = MetronClient(http: http, credentials: credentials)
        do {
            _ = try await client.series(name: "batman")
            metronResult = "Works"
        } catch {
            metronResult = Self.message(error, google: false)
        }
    }

    /// Shorter than the add screen's messages, on purpose.
    private static func message(_ error: any Error, google: Bool) -> String {
        switch error as? LookupError {
        case .badStatus(400)? where google, .badStatus(403)? where google: "Google didn't accept the key"
        case .badStatus(429)? where google: "Google is busy, try again later"
        case .unauthorized?: "Metron didn't accept your login"
        case .busy?: "Metron is busy, try again in a minute"
        case .missingLogin?: "Fill in both fields"
        default: "Couldn't reach it"
        }
    }
}
