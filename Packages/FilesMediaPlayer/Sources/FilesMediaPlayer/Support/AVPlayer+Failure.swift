import AVFoundation
import Combine

extension AVPlayer {
    var playbackFailures: AnyPublisher<Void, Never> {
        let brokenOff = NotificationCenter.default.publisher(for: .AVPlayerItemFailedToPlayToEndTime)
            .filter { [weak self] in ($0.object as? AVPlayerItem).map { $0 === self?.currentItem } ?? false }
            .map { _ in }
        let unloadable = publisher(for: \.currentItem?.status).filter { $0 == .failed }.map { _ in }
        return publisher(for: \.status).filter { $0 == .failed }.map { _ in }
            .merge(with: unloadable, brokenOff)
            .eraseToAnyPublisher()
    }
}
