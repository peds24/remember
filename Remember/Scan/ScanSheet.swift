import RememberKit
import SwiftUI

/// 📷: the live camera with a guide box. A book's ISBN goes straight to the
/// add screen. A comic shows the confirm card.
struct ScanSheet: View {
    @Environment(Navigator.self) private var navigator
    @Environment(\.services) private var services
    @State private var scanner = CameraScanner()
    @State private var confirm: ComicConfirmModel?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let confirm {
                ComicConfirmCard(model: confirm, add: { issue in
                    navigator.closeScanner()
                    navigator.add(issue: issue, query: confirm.query)
                }, scanAgain: {
                    self.confirm = nil
                    scanner.rescan()
                }, cancel: { navigator.closeScanner() })
            } else {
                content
                bottomRow
            }
        }
        .padding(16)
        .frame(width: 520)
        .task { scanner.start() }
        // Cancel, Esc, or the window closing: the camera always stops.
        .onDisappear { scanner.stop() }
        .onChange(of: scanner.status) { _, status in
            switch status {
            case .done(.isbn(let code)):
                navigator.closeScanner()
                navigator.addScanned(code)
            case .done(.comic(let upc, let addOn)):
                if let services {
                    let model = ComicConfirmModel(upc: upc, addOn: addOn, lookup: services.lookup)
                    confirm = model
                    // Not the card's view task: SwiftUI cancels that when the
                    // card redraws, and the lookup would be lost.
                    Task { await model.lookUp() }
                }
            default:
                break
            }
        }
    }

    private var bottomRow: some View {
        HStack {
            Text(scanner.hint ?? "Hold the barcode inside the box")
                .foregroundStyle(Color.rememberSecondaryText)
            Spacer()
            if scanner.cameras.count > 1 {
                Picker("Camera", selection: Binding(get: { scanner.selectedCameraID }, set: { scanner.choose($0) })) {
                    ForEach(scanner.cameras, id: \.uniqueID) { camera in
                        Text(camera.localizedName).tag(Optional(camera.uniqueID))
                    }
                }
                .labelsHidden()
                .fixedSize()
            }
            Button("Cancel", role: .cancel) { navigator.closeScanner() }
                .keyboardShortcut(.cancelAction)
        }
    }

    private var content: some View {
        CameraView(scanner: scanner, guide: CGSize(width: 260, height: 100))
    }
}
