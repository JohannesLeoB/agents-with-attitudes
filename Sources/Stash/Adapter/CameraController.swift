@preconcurrency import AVFoundation
import Foundation

public final class CameraController: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    public let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "stash.scan.camera")
    private var lastRun = Date.distantPast
    private var paused = false
    private var configured = false
    public var onCode: (@Sendable (ScannedCode) -> Void)?

    public static let privacySettings = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Camera")

    public static var access: CameraAccess {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: .granted
        case .notDetermined: .undecided
        case .restricted: .restricted
        default: .denied
        }
    }

    public static func requestAccess() async -> CameraAccess {
        _ = await AVCaptureDevice.requestAccess(for: .video)
        return access
    }

    public enum Failure: Error {
        case noCamera
        case cannotConfigure
    }

    public func start() throws {
        if !configured {
            guard let device = AVCaptureDevice.default(for: .video) else { throw Failure.noCamera }
            let input = try AVCaptureDeviceInput(device: device)
            let output = AVCaptureVideoDataOutput()
            output.alwaysDiscardsLateVideoFrames = true
            output.setSampleBufferDelegate(self, queue: queue)
            session.beginConfiguration()
            if session.canSetSessionPreset(.hd1280x720) { session.sessionPreset = .hd1280x720 }
            guard session.canAddInput(input), session.canAddOutput(output) else {
                session.commitConfiguration()
                throw Failure.cannotConfigure
            }
            session.addInput(input)
            session.addOutput(output)
            session.commitConfiguration()
            configured = true
        }
        queue.async { [session] in
            if !session.isRunning { session.startRunning() }
        }
    }

    deinit {
        if session.isRunning { session.stopRunning() }
    }

    public func stop() {
        queue.async { [session] in
            if session.isRunning { session.stopRunning() }
        }
    }

    public func resume() {
        queue.async { [self] in paused = false }
    }

    public func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard !paused else { return }
        let now = Date()
        guard now.timeIntervalSince(lastRun) >= 0.25 else { return }
        lastRun = now
        guard let buffer = CMSampleBufferGetImageBuffer(sampleBuffer),
              let code = (try? BarcodeScan.decode(buffer))?.first else { return }
        paused = true
        onCode?(code)
    }
}
