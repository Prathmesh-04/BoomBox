import AVFoundation
import Observation

/// Makes this phone's audio follow the room state sent by the server.
@Observable
class RoomPlayer {
    private(set) var status = ""

    private var player: AVPlayer?
    private var trackId: String?
    private var state: RoomState?
    private var receivedAt = Date()
    private var loadTask: Task<Void, Never>?

    init() {
        // Play even when a real iPhone's silent switch is on.
        try? AVAudioSession.sharedInstance().setCategory(.playback)
    }

    /// Call this every time the room state changes.
    func update(_ newState: RoomState?) {
        state = newState
        receivedAt = Date()

        guard let newState, let track = newState.currentTrack else {
            stop()
            return
        }

        if track.uniqueId != trackId {
            stop()
            trackId = track.uniqueId
            loadTask = Task { await load(roomCode: newState.roomCode) }
        } else {
            sync()
        }
    }

    /// Where the song is now, in seconds.
    var position: TimeInterval {
        guard let state else { return 0 }
        return expectedPosition(state)
    }

    private func stop() {
        loadTask?.cancel()
        loadTask = nil
        player?.pause()
        player = nil
        trackId = nil
        status = ""
    }

    /// Loads the current song, trying a second URL if the first one fails,
    /// then keeps checking for drift until the song changes.
    private func load(roomCode: String) async {
        do {
            for attempt in 1...2 {
                status = attempt == 1 ? "Loading audio..." : "Retrying..."

                if let newPlayer = try await makePlayer(roomCode: roomCode) {
                    player = newPlayer
                    status = ""
                    while true {
                        sync()
                        try await Task.sleep(for: .seconds(2))
                    }
                }
            }
            status = "Could not load the audio"
        } catch {
            // Cancelled means another song has taken over, so say nothing.
            if !Task.isCancelled {
                status = "Could not load the audio"
                print(error)
            }
        }
    }

    /// Returns a player that is ready to play, or nil if this attempt failed.
    private func makePlayer(roomCode: String) async throws -> AVPlayer? {
        guard let address = try await fetchAudioURL(code: roomCode),
              let url = URL(string: address) else { return nil }

        let item = AVPlayerItem(url: url)
        let newPlayer = AVPlayer(playerItem: item)

        // Wait up to 10 seconds for the item to become ready or fail.
        for _ in 0..<50 where item.status == .unknown {
            try await Task.sleep(for: .milliseconds(200))
        }
        try Task.checkCancellation()

        if item.status == .readyToPlay { return newPlayer }
        print("Audio failed:", String(describing: item.error))
        return nil
    }

    /// Where the song should be right now, according to the server.
    private func expectedPosition(_ state: RoomState) -> TimeInterval {
        guard state.isPlaying else { return state.timeElapsed }
        // Both server times come from the same clock, and the rest is measured
        // on this phone, so the two clocks never need to agree.
        return state.timeElapsed
            + (state.serverTime - state.anchorTime)
            + Date().timeIntervalSince(receivedAt)
    }

    private func sync() {
        guard let player, let state else { return }

        // Don't seek while the player is still buffering.
        if player.timeControlStatus != .waitingToPlayAtSpecifiedRate {
            let position = expectedPosition(state)
            if abs(player.currentTime().seconds - position) > 1 {
                player.seek(to: CMTime(seconds: position, preferredTimescale: 600))
            }
        }

        if state.isPlaying {
            player.play()
        } else {
            player.pause()
        }
    }
}
