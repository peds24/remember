@preconcurrency import AVFoundation
import AppKit
import RememberKit

/// The scanner's camera: picks a camera, runs the capture session while the
/// sheet is open, and turns frames into a steady result.
@MainActor
@Observable
final class CameraScanner {
    enum Status: Equatable {
        case starting
        case running
        case denied
        case noCamera
        case done(ScanOutcome)
    }

    static let cameraKey = "scanCameraID"

    private(set) var status: Status = .starting
    private(set) var cameras: [AVCaptureDevice] = []
    /// "That's not a book or comic barcode", while the last steady barcode
    /// was neither.
    private(set) var hint: String?
    /// The camera in use. Only a pick from the menu is saved (`choose`), so
    /// the iPhone-first order still applies until I pick one myself.
    private(set) var selectedCameraID: String?

    @ObservationIgnored let session = AVCaptureSession()
    @ObservationIgnored private let sessionQueue = DispatchQueue(label: "Remember.scan.session")
    @ObservationIgnored private let frameQueue = DispatchQueue(label: "Remember.scan.frames")
    @ObservationIgnored private var steadiness = ScanSteadiness()
    @ObservationIgnored private lazy var reader = FrameReader(readsBarcodes: readsBarcodes) { [weak self] reading in
        Task { @MainActor in self?.receive(reading) }
    }
    @ObservationIgnored private var imageTask: Task<Void, Never>?
    /// Set by `stop()`. A camera start that arrives later (the permission
    /// prompt answered after the sheet closed, or a queued configure) checks
    /// it and does nothing, so the camera never runs without the sheet.
    @ObservationIgnored private let gate = StopGate()
    let imagePath: String?
    /// False for the cover photo: no barcode reading, just the latest frame.
    let readsBarcodes: Bool

    /// `imagePath` reads that image instead of a camera (UI tests).
    init(imagePath: String? = CameraScanner.launchImagePath, readsBarcodes: Bool = true) {
        self.imagePath = imagePath
        self.readsBarcodes = readsBarcodes
    }

    /// "Take photo": the middle of the latest frame, cropped to a book's
    /// shape (2:3), as JPEG. Not mirrored: the preview is, the photo isn't.
    func takePhoto() -> Data? {
        guard let frame = reader.latestFrame else { return nil }
        let extent = frame.extent
        var height = extent.height * 0.8
        var width = height * 2 / 3
        if width > extent.width * 0.9 {
            width = extent.width * 0.9
            height = width * 3 / 2
        }
        let crop = CGRect(x: extent.midX - width / 2, y: extent.midY - height / 2, width: width, height: height)
        let options = [kCGImageDestinationLossyCompressionQuality as CIImageRepresentationOption: 0.85]
        return CIContext().jpegRepresentation(of: frame.cropped(to: crop),
                                              colorSpace: CGColorSpace(name: CGColorSpace.sRGB)!,
                                              options: options)
    }

    /// `-uiScanImage <path>`, in Debug builds only.
    static var launchImagePath: String? {
        #if DEBUG
        let arguments = CommandLine.arguments
        if let index = arguments.firstIndex(of: "-uiScanImage"), arguments.indices.contains(index + 1) {
            return arguments[index + 1]
        }
        #endif
        return nil
    }

    // MARK: Starting and stopping

    func start() {
        gate.stopped = false
        steadiness.reset()
        hint = nil
        if let imagePath {
            startImage(imagePath)
            return
        }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            startCamera()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                Task { @MainActor in
                    if granted { self?.startCamera() } else { self?.status = .denied }
                }
            }
        default:
            status = .denied
        }
    }

    /// Stops the camera. Called whenever the sheet goes away.
    func stop() {
        gate.stopped = true
        imageTask?.cancel()
        imageTask = nil
        let session = session
        sessionQueue.async { session.stopRunning() }
    }

    /// "Scan again": back to looking, with a fresh count. The camera was
    /// stopped when the comic settled, so it starts again.
    func rescan() {
        gate.stopped = false
        steadiness.reset()
        hint = nil
        if let imagePath {
            startImage(imagePath)
        } else {
            status = .running
            configure()
        }
    }

    /// A pick from the camera menu: saved for next time, and used now.
    func choose(_ id: String?) {
        guard id != selectedCameraID else { return }
        selectedCameraID = id
        UserDefaults.standard.set(id, forKey: Self.cameraKey)
        if case .running = status { configure() }
    }

    private func startCamera() {
        guard !gate.stopped else { return }
        cameras = Self.findCameras()
        guard !cameras.isEmpty else {
            status = .noCamera
            return
        }
        let saved = UserDefaults.standard.string(forKey: Self.cameraKey)
        selectedCameraID = cameras.first { $0.uniqueID == saved }?.uniqueID ?? cameras[0].uniqueID
        status = .running
        configure()
    }

    /// An iPhone through Continuity Camera first, then the built-in camera,
    /// then anything else.
    private static func findCameras() -> [AVCaptureDevice] {
        let found = AVCaptureDevice.DiscoverySession(
            deviceTypes: [.continuityCamera, .builtInWideAngleCamera, .external],
            mediaType: .video, position: .unspecified).devices
        func rank(_ device: AVCaptureDevice) -> Int {
            switch device.deviceType {
            case .continuityCamera: 0
            case .builtInWideAngleCamera: 1
            default: 2
            }
        }
        return found.sorted { rank($0) < rank($1) }
    }

    private func configure() {
        guard !gate.stopped,
              let device = cameras.first(where: { $0.uniqueID == selectedCameraID }) ?? cameras.first else { return }
        let session = session
        let reader = reader
        let frameQueue = frameQueue
        let gate = gate
        sessionQueue.async {
            guard !gate.stopped else { return }
            // Stopping first means switching cameras starts the session
            // again, and the preview re-applies its mirroring on start.
            if session.isRunning { session.stopRunning() }
            session.beginConfiguration()
            session.inputs.forEach(session.removeInput)
            session.outputs.forEach(session.removeOutput)
            if let input = try? AVCaptureDeviceInput(device: device), session.canAddInput(input) {
                session.addInput(input)
            }
            let output = AVCaptureVideoDataOutput()
            output.alwaysDiscardsLateVideoFrames = true
            output.setSampleBufferDelegate(reader, queue: frameQueue)
            if session.canAddOutput(output) { session.addOutput(output) }
            session.commitConfiguration()
            session.startRunning()
        }
    }

    private func startImage(_ path: String) {
        status = .running
        guard let image = NSImage(contentsOfFile: path)?.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            status = .noCamera
            return
        }
        let reader = reader
        imageTask?.cancel()
        imageTask = Task.detached {
            // The same still, read as frames until it settles or the sheet closes.
            while !Task.isCancelled {
                reader.read(image)
                try? await Task.sleep(for: .milliseconds(100))
            }
        }
    }

    // MARK: Readings

    private func receive(_ reading: ScanReading) {
        guard case .running = status else { return }
        guard let outcome = steadiness.feed(reading, at: ProcessInfo.processInfo.systemUptime) else { return }
        switch outcome {
        case .other:
            hint = "That's not a book or comic barcode"
        case .isbn, .comic:
            hint = nil
            status = .done(outcome)
            stop()
        }
    }
}

/// A flag shared with the session queue.
private final class StopGate: @unchecked Sendable {
    private let lock = NSLock()
    private var value = false
    var stopped: Bool {
        get { lock.withLock { value } }
        set { lock.withLock { value = newValue } }
    }
}
