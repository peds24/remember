@preconcurrency import AVFoundation
import RememberKit
import Vision

/// Runs Vision on camera frames (or a still image) off the main thread and
/// hands back what it read. Frames that arrive while one is being read are
/// dropped, so the camera never queues up.
final class FrameReader: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    private let onReading: @Sendable (ScanReading) -> Void

    init(onReading: @escaping @Sendable (ScanReading) -> Void) {
        self.onReading = onReading
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer,
                       from connection: AVCaptureConnection) {
        guard let pixels = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        onReading(read(VNImageRequestHandler(cvPixelBuffer: pixels, orientation: .up)))
    }

    func read(_ image: CGImage) {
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
