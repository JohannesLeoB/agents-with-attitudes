@preconcurrency import AVFoundation
import AppKit
import Chrome
import Design
import Shell
import Stash
import SwiftData
import SwiftUI

@MainActor
@Observable
final class ScanModel {
    enum Phase { case checking, running, denied, unavailable }

    var phase: Phase = .checking
    var code: ScannedCode?
    let camera = CameraController()

    func begin() async {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            run()
        case .notDetermined:
            let granted = await AVCaptureDevice.requestAccess(for: .video)
            if granted { run() } else { phase = .denied }
        default:
            phase = .denied
        }
    }

    private func run() {
        camera.onCode = { [weak self] code in
            Task { @MainActor in self?.code = code }
        }
        do {
            try camera.start()
            phase = .running
        } catch {
            phase = .unavailable
        }
    }

    func again() {
        code = nil
        camera.resume()
    }

    func end() {
        camera.onCode = nil
        camera.stop()
    }
}
