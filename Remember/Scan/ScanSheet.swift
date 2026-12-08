@preconcurrency import AVFoundation
import AppKit
import RememberKit
import SwiftUI

/// 📷: the live camera with a guide box. A book's ISBN goes straight to the
/// add screen. A comic shows the confirm card.
struct ScanSheet: View {
    @Environment(Navigator.self) private var navigator
    @State private var scanner = CameraScanner()

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            content
            HStack {
                Text(scanner.hint ?? "Hold the barcode inside the box")
                    .foregroundStyle(Color.rememberSecondaryText)
                Spacer()
                if scanner.cameras.count > 1 {
                    Picker("Camera", selection: $scanner.selectedCameraID) {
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
        .padding(16)
        .frame(width: 520)
        .task { scanner.start() }
        // Cancel, Esc, or the window closing: the camera always stops.
        .onDisappear { scanner.stop() }
        .onChange(of: scanner.status) { _, status in
            if case .done(.isbn(let code)) = status {
                navigator.closeScanner()
                navigator.select(.add(query: code))
            }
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
        case .done(.comic):
            message("Looking up…") { EmptyView() }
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
