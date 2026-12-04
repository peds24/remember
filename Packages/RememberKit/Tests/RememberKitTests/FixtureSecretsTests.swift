import Foundation
import Testing

/// The repo is public. No recorded response may carry my Metron login or my
/// Google key.
@Suite struct FixtureSecretsTests {
    @Test func noFixtureHoldsALoginOrKey() throws {
        let folder = try #require(Bundle.module.url(forResource: "Fixtures", withExtension: nil))
        let files = try FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
        let env = ProcessInfo.processInfo.environment
        var needles = ["Authorization:", "key="]
        for name in ["METRON_USER", "METRON_PASS"] {
            if let value = env[name], !value.isEmpty { needles.append(value) }
        }
        for file in files {
            let text = try String(contentsOf: file, encoding: .utf8)
            for needle in needles {
                #expect(!text.contains(needle), "\(file.lastPathComponent) contains a secret")
            }
        }
    }
}
