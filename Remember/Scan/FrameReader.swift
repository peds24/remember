@preconcurrency import AVFoundation
import CoreImage
import RememberKit
import Vision

/// Runs Vision on camera frames (or a still image) off the main thread and
/// hands back what it read. Frames that arrive while one is being read are
/// dropped, so the camera never queues up.
///
/// For a cover photo (`readsBarcodes` false) it skips Vision and just keeps
/// the latest frame.
final class FrameReader: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    private let readsBarcodes: Bool
    private let onReading: @Sendable (ScanReading) -> Void
    private let lock = NSLock()
    private var latest: CIImage?

    init(readsBarcodes: Bool, onReading: @escaping @Sendable (ScanReading) -> Void) {
        self.readsBarcodes = readsBarcodes
        self.onReading = onReading
    }

    /// The last frame, for "Take photo".
    var latestFrame: CIImage? { lock.withLock { latest } }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer,
                       from connection: AVCaptureConnection) {
        guard let pixels = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        guard readsBarcodes else {
            let frame = CIImage(cvPixelBuffer: pixels)
            lock.withLock { latest = frame }
            return
        }
        onReading(read(VNImageRequestHandler(cvPixelBuffer: pixels, orientation: .up)))
    }

    func read(_ image: CGImage) {
        guard readsBarcodes else {
            lock.withLock { latest = CIImage(cgImage: image) }
            return
        }
        onReading(read(VNImageRequestHandler(cgImage: image)))
    }

    private func read(_ handler: VNImageRequestHandler) -> ScanReading {
        let barcodes = VNDetectBarcodesRequest()
        barcodes.symbologies = [.ean13]
        try? handler.perform([barcodes])
        let found = (barcodes.results ?? []).compactMap { observation -> ScanFrame.Barcode? in
            observation.payloadStringValue.map { ScanFrame.Barcode(payload: $0, box: observation.boundingBox) }
        }
        // Text is only needed for a comic's add-on, and it's the slow part.
        var texts: [ScanFrame.Text] = []
        if let first = found.first, first.payload.hasPrefix("0") {
            let text = VNRecognizeTextRequest()
            text.recognitionLevel = .accurate
            text.usesLanguageCorrection = false
            try? handler.perform([text])
            texts = (text.results ?? []).compactMap { observation in
                observation.topCandidates(1).first.map { ScanFrame.Text(string: $0.string, box: observation.boundingBox) }
            }
        }
        return ScanReading.read(ScanFrame(barcodes: found, texts: texts))
    }
}
