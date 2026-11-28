import SwiftUI
import AVFoundation

/// A process-local opening presentation. The app owns whether it has finished.
struct OpeningAnimation: UIViewRepresentable {
    let completion: () -> Void

    func makeUIView(context: Context) -> OpeningVideoView {
        OpeningVideoView(completion: completion)
    }

    func updateUIView(_ uiView: OpeningVideoView, context: Context) {}

    static func dismantleUIView(_ uiView: OpeningVideoView, coordinator: ()) {
        uiView.stop()
    }
}

final class OpeningVideoView: UIView {
    private let backdrop = UIImageView(image: UIImage(named: "OpeningFrame"))
    private let poster = UIImageView(image: UIImage(named: "OpeningFrame"))
    private let videoLayer = AVPlayerLayer()
    private var player: AVPlayer?
    private var itemObservation: NSKeyValueObservation?
    private var displayObservation: NSKeyValueObservation?
    private var notifications: [NSObjectProtocol] = []
    private var deadline: DispatchWorkItem?
    private var finished = false
    private let completion: () -> Void

    init(completion: @escaping () -> Void) {
        self.completion = completion
        super.init(frame: .zero)
        backgroundColor = UIColor(red: 0.12, green: 0.35, blue: 0.64, alpha: 1)
        backdrop.contentMode = .scaleAspectFill
        backdrop.clipsToBounds = true
        poster.contentMode = .scaleAspectFit
        addSubview(backdrop)
        addSubview(poster)
        videoLayer.videoGravity = .resizeAspect
        videoLayer.opacity = 0
        layer.addSublayer(videoLayer)
        isAccessibilityElement = true
        accessibilityLabel = "Daily Briefing opening animation"

        guard let url = Bundle.main.url(forResource: "Opening", withExtension: "mp4") else {
            DispatchQueue.main.async { [weak self] in self?.finish() }
            return
        }
        let item = AVPlayerItem(url: url)
        let player = AVPlayer(playerItem: item)
        self.player = player
        player.isMuted = true
        player.actionAtItemEnd = .pause
        videoLayer.player = player
        displayObservation = videoLayer.observe(\.isReadyForDisplay, options: [.new]) { [weak self] layer, _ in
            guard layer.isReadyForDisplay else { return }
            DispatchQueue.main.async {
                self?.videoLayer.opacity = 1
            }
        }
        itemObservation = item.observe(\.status, options: [.new]) { [weak self] item, _ in
            if item.status == .failed {
                DispatchQueue.main.async { self?.finish() }
            }
        }
        for name in [AVPlayerItem.didPlayToEndTimeNotification, AVPlayerItem.failedToPlayToEndTimeNotification] {
            notifications.append(NotificationCenter.default.addObserver(
                forName: name, object: item, queue: .main
            ) { [weak self] _ in self?.finish() })
        }
        // A missing decoder or stalled player must never block the main app.
        let deadline = DispatchWorkItem { [weak self] in self?.finish() }
        self.deadline = deadline
        DispatchQueue.main.asyncAfter(deadline: .now() + 6, execute: deadline)
        player.play()
    }

    required init?(coder: NSCoder) { fatalError("Use init(completion:)") }

    override func layoutSubviews() {
        super.layoutSubviews()
        backdrop.frame = bounds
        poster.frame = bounds
        // Fit the complete video, filling the surrounding area with its poster.
        let ratio: CGFloat = 720.0 / 1264.0
        let width = min(bounds.width, bounds.height * ratio)
        let height = width / ratio
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        videoLayer.frame = CGRect(x: (bounds.width - width) / 2,
                                  y: (bounds.height - height) / 2,
                                  width: width, height: height)
        CATransaction.commit()
    }

    func stop() {
        player?.pause()
        videoLayer.player = nil
        displayObservation = nil
        itemObservation = nil
        deadline?.cancel()
        notifications.forEach(NotificationCenter.default.removeObserver)
        notifications.removeAll()
    }

    private func finish() {
        guard !finished else { return }
        finished = true
        // Keep the final decoded frame attached through the opacity transition.
        // SwiftUI dismantles the view and releases playback after the fade.
        player?.pause()
        deadline?.cancel()
        completion()
    }

    deinit {
        deadline?.cancel()
        notifications.forEach(NotificationCenter.default.removeObserver)
    }
}
