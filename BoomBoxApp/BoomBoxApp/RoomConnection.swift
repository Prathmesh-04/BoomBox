import Foundation
import Observation

enum RoomAction{
    case add( url: String)
    case remove(trackId: String)
    case skip
    case pause
    case play
    var message: ActionMessage {
        switch self {
        case .add(let url):
            return ActionMessage(action: "add", url: url)
        case .remove(let trackId):
            return ActionMessage(action: "remove", trackId: trackId)
        case .skip:
            return ActionMessage(action: "skip")
        case .pause:
            return ActionMessage(action: "pause")
        case .play:
            return ActionMessage(action: "play")
        }
    }
}

struct ActionMessage: Encodable {
    let action: String
    var url: String? = nil
    var trackId: String? = nil
}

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

    func send(_ action: RoomAction) async throws {
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        let data = try encoder.encode(action.message)
        let text = String(decoding: data, as: UTF8.self)
        try await socket?.send(.string(text))
    }
    
    func disconnect() {
        socket?.cancel(with: .goingAway, reason: nil)
        socket = nil
        room = nil
    }
}
