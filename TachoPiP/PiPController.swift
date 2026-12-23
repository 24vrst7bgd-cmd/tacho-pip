import AVFoundation
import AVKit
import Combine
import UIKit

/// Haelt das Bild-in-Bild-Fenster und schickt ihm neue Tempobilder.
final class PiPController: NSObject, ObservableObject {
    let layer = AVSampleBufferDisplayLayer()
    var onStop: (() -> Void)?

    @Published private(set) var isActive = false
    @Published private(set) var isPossible = false
    @Published var message: String?

    private var controller: AVPictureInPictureController?
    private var observation: NSKeyValueObservation?
    private var openMapsAfterStart = false

    override init() {
        super.init()
        layer.videoGravity = .resizeAspect
    }

    /// Erst aufrufen, wenn die Ebene auf dem Bildschirm liegt.
    func prepare() {
        guard controller == nil else { return }
        guard AVPictureInPictureController.isPictureInPictureSupported() else {
            message = "Dieses Gerät unterstützt kein Bild-in-Bild."
            return
        }
        do {
            // Mischt sich mit Musik und den Ansagen von Apple Karten
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)
        } catch {
            message = "Bild-in-Bild ließ sich nicht vorbereiten: \(error.localizedDescription)"
        }

        let source = AVPictureInPictureController.ContentSource(sampleBufferDisplayLayer: layer,
                                                                playbackDelegate: self)
        let pip = AVPictureInPictureController(contentSource: source)
        pip.delegate = self
        pip.requiresLinearPlayback = true
        // Beim Wechsel in eine andere App startet das Fenster von selbst
        pip.canStartPictureInPictureAutomaticallyFromInline = true
        observation = pip.observe(\.isPictureInPicturePossible, options: [.initial, .new]) { [weak self] pip, _ in
            let possible = pip.isPictureInPicturePossible
            DispatchQueue.main.async { self?.isPossible = possible }
        }
        controller = pip
    }

    func show(_ frame: SpeedFrame) {
        if layer.status == .failed { layer.flush() }
        guard let sample = frame.sampleBuffer() else { return }
        layer.enqueue(sample)
    }

    func start(openMaps: Bool) {
        guard let controller = controller, controller.isPictureInPicturePossible else {
            message = "Das kleine Fenster ist noch nicht bereit. Bitte gleich noch einmal tippen."
            return
        }
        openMapsAfterStart = openMaps
        if controller.isPictureInPictureActive {
            openMapsIfNeeded()
        } else {
            controller.startPictureInPicture()
        }
    }

    func stop() {
        guard let controller = controller, controller.isPictureInPictureActive else { return }
        controller.stopPictureInPicture()
    }

    private func openMapsIfNeeded() {
        guard openMapsAfterStart else { return }
        openMapsAfterStart = false
        DispatchQueue.main.async { [weak self] in
            guard let url = URL(string: "maps://") else { return }
            UIApplication.shared.open(url, options: [:]) { opened in
                if !opened { self?.message = "Apple Karten ließ sich nicht öffnen. Ist die App installiert?" }
            }
        }
    }
}

extension PiPController: AVPictureInPictureControllerDelegate {
    func pictureInPictureControllerDidStartPictureInPicture(_ controller: AVPictureInPictureController) {
        isActive = true
        openMapsIfNeeded()
    }

    func pictureInPictureControllerDidStopPictureInPicture(_ controller: AVPictureInPictureController) {
        isActive = false
        onStop?()
    }

    func pictureInPictureController(_ controller: AVPictureInPictureController,
                                    failedToStartPictureInPictureWithError error: Error) {
        isActive = false
        openMapsAfterStart = false
        message = "Bild-in-Bild ließ sich nicht starten: \(error.localizedDescription)"
    }

    func pictureInPictureController(
        _ controller: AVPictureInPictureController,
        restoreUserInterfaceForPictureInPictureStopWithCompletionHandler completionHandler: @escaping (Bool) -> Void
    ) {
        completionHandler(true)
    }
}

/// Die Anzeige verhaelt sich wie ein Livestream, der immer laeuft.
extension PiPController: AVPictureInPictureSampleBufferPlaybackDelegate {
    func pictureInPictureController(_ controller: AVPictureInPictureController, setPlaying playing: Bool) {}

    func pictureInPictureControllerTimeRangeForPlayback(_ controller: AVPictureInPictureController) -> CMTimeRange {
        CMTimeRange(start: .negativeInfinity, duration: .positiveInfinity)
    }

    func pictureInPictureControllerIsPlaybackPaused(_ controller: AVPictureInPictureController) -> Bool {
        false
    }

    func pictureInPictureController(_ controller: AVPictureInPictureController,
                                    didTransitionToRenderSize newRenderSize: CMVideoDimensions) {}

    func pictureInPictureController(_ controller: AVPictureInPictureController, skipByInterval skipInterval: CMTime,
                                    completion completionHandler: @escaping () -> Void) {
        completionHandler()
    }
}
