import Foundation
import Observation

@Observable
class RoomConnection {
    private(set) var room: RoomState?
    private var socket: URLSessionWebSocketTask?

    func connect(code: String) async throws {
        disconnect()

        let url = URL(string: "ws://127.0.0.1:8000/ws/\(code)")!
        let newSocket = URLSession.shared.webSocketTask(with: url)
        socket = newSocket
        newSocket.resume()

        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase

        do {
            while true {
                let message = try await newSocket.receive()

                // A newer connection (or disconnect) has replaced this one.
                guard socket === newSocket else { return }

                if case .string(let text) = message,
                   let state = try? decoder.decode(RoomState.self, from: Data(text.utf8)) {
                    room = state
                }
            }
        } catch {
            // If we closed it ourselves, the error is expected.
            guard socket === newSocket else { return }
            disconnect()
            throw error
        }
    }

    func disconnect() {
        socket?.cancel(with: .goingAway, reason: nil)
        socket = nil
        room = nil
    }
}
