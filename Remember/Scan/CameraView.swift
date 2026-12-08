@preconcurrency import AVFoundation
import AppKit
import SwiftUI

/// The camera area shared by the scanner and the cover photo: the live
/// preview with a guide box, or why there's no camera.
struct CameraView: View {
    let scanner: CameraScanner
    /// The guide box, in points.
    let guide: CGSize
    var height: CGFloat = 300

    var body: some View {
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
                // Mirrored, like a mirror: moving the book left moves it left
                // on screen. Only the preview; frames and photos aren't.
                if let path = scanner.imagePath, let image = NSImage(contentsOfFile: path) {
                    Image(nsImage: image).resizable().scaledToFit().scaleEffect(x: -1, y: 1)
                } else {
                    CameraPreview(session: scanner.session)
                }
                RoundedRectangle(cornerRadius: 8)
                    .stroke(.white, lineWidth: 2)
                    .frame(width: guide.width, height: guide.height)
            }
            .frame(height: height)
            .background(Color.black)
            .clipShape(RoundedRectangle(cornerRadius: 8))
        }
    }

    private func message(_ text: String, @ViewBuilder action: () -> some View) -> some View {
        VStack(spacing: 12) {
            Text(text).multilineTextAlignment(.center)
            action()
        }
        .frame(maxWidth: .infinity, minHeight: height)
    }
}

/// The capture session's preview layer, always mirrored.
private struct CameraPreview: NSViewRepresentable {
    let session: AVCaptureSession

    func makeNSView(context: Context) -> PreviewView {
        PreviewView(session: session)
    }

    func updateNSView(_ nsView: PreviewView, context: Context) {
        nsView.mirror()
    }
}

/// Mirroring can only be set once the session has a connection, so it's set
/// again each time the session starts (switching cameras restarts it).
final class PreviewView: NSView {
    private let previewLayer: AVCaptureVideoPreviewLayer
    private var observer: NSObjectProtocol?

    init(session: AVCaptureSession) {
        previewLayer = AVCaptureVideoPreviewLayer(session: session)
        previewLayer.videoGravity = .resizeAspectFill
        super.init(frame: .zero)
        layer = previewLayer
        wantsLayer = true
        observer = NotificationCenter.default.addObserver(
            forName: AVCaptureSession.didStartRunningNotification, object: session, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.mirror() }
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("not used") }

    deinit {
        if let observer { NotificationCenter.default.removeObserver(observer) }
    }

    func mirror() {
        guard let connection = previewLayer.connection, connection.isVideoMirroringSupported else { return }
        connection.automaticallyAdjustsVideoMirroring = false
        connection.isVideoMirrored = true
    }
}
