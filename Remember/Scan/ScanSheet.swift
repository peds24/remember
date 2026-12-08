@preconcurrency import AVFoundation
import AppKit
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
                navigator.select(.add(query: code))
            case .done(.comic(let upc, let addOn)):
                if let services { confirm = ComicConfirmModel(upc: upc, addOn: addOn, lookup: services.lookup) }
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

    @ViewBuilder private var content: some View {
        switch scanner.status {
        case .denied:
            message("Remember can't use the camera. You can allow it in Privacy & Security.") {
                Button("Open Privacy & Security") {
                    if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Camera") {
                        NSWorkspace.shared.open(url)
                    }
                }
            }
        case .noCamera:
            message("No camera found") { EmptyView() }
        default:
            ZStack {
                if let path = scanner.imagePath, let image = NSImage(contentsOfFile: path) {
                    Image(nsImage: image).resizable().scaledToFit()
                } else {
                    CameraPreview(session: scanner.session)
                }
                RoundedRectangle(cornerRadius: 8)
                    .stroke(.white, lineWidth: 2)
                    .frame(width: 260, height: 100)
            }
            .frame(height: 300)
            .background(Color.black)
            .clipShape(RoundedRectangle(cornerRadius: 8))
        }
    }

    private func message(_ text: String, @ViewBuilder action: () -> some View) -> some View {
        VStack(spacing: 12) {
            Text(text).multilineTextAlignment(.center)
            action()
        }
        .frame(maxWidth: .infinity, minHeight: 300)
    }
}

/// The capture session's preview layer.
private struct CameraPreview: NSViewRepresentable {
    let session: AVCaptureSession

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        let layer = AVCaptureVideoPreviewLayer(session: session)
        layer.videoGravity = .resizeAspectFill
        view.layer = layer
        view.wantsLayer = true
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {}
}
