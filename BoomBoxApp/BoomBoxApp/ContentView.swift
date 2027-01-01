// xcode: set sdk=iOS

import SwiftUI

struct RoomResponse: Codable{
    let code: String
}

struct Track: Codable, Equatable, Identifiable {
    var id: String { uniqueId }
    let uniqueId: String
    let source: String
    let sourceId: String
    let title: String
    let duration: Double
}

struct RoomState: Codable, Equatable {
    let roomCode: String
    let queue: [Track]
    let serverTime: TimeInterval
    let anchorTime: TimeInterval
    let timeElapsed:TimeInterval
    let isPlaying: Bool
    let currentTrack: Track?
    let listenerCount: Int
}

struct AudioResponse: Codable{
    let url: String
}

func createRoom() async throws -> String {
    let url = URL(string: "http://127.0.0.1:8000/rooms")!
    
    var request = URLRequest(url:url)
    request.httpMethod = "POST"
    
    let (data, _) = try await URLSession.shared.data(for: request)
    let reply = try JSONDecoder().decode(RoomResponse.self , from:data)
    return reply.code
}

func joinRoom(code: String) async throws -> RoomState? {
    let url = URL(string: "http://127.0.0.1:8000/rooms/\(code)")!
    var request = URLRequest(url: url)
    request.httpMethod = "GET"
    let (data , response) = try await URLSession.shared.data(for: request)
    let http = response as? HTTPURLResponse
    if http?.statusCode != 200 {
        return nil
    }
    
    let decoder = JSONDecoder()
    decoder.keyDecodingStrategy = .convertFromSnakeCase
    let reply = try decoder.decode(RoomState.self, from: data)
    return reply
}

func fetchAudioURL(code: String) async throws -> String? {
    let url = URL(string: "http://127.0.0.1:8000/rooms/\(code)/audio")!
    var request = URLRequest(url: url)
    request.httpMethod = "GET"
    let (data , response) = try await URLSession.shared.data(for: request)
    let http = response as? HTTPURLResponse
    if http?.statusCode != 200 {
        return nil
    }
    
    let decoder = JSONDecoder()
    let reply = try decoder.decode(AudioResponse.self, from: data)
    return reply.url
}


struct ContentView: View {
    @AppStorage("name") private var name = ""
    @State private var message = ""
    @State private var connection = RoomConnection()
    @State private var player = RoomPlayer()

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()

            if let room = connection.room {
                RoomView(name: name, room: room, player: player,
                         errorMessage: connection.errorMessage,
                         send: send, leave: connection.disconnect)
            } else {
                LobbyView(name: $name, message: message,
                          create: create, join: join)
            }
        }
        .tint(Theme.accent)
        .preferredColorScheme(.dark)
        .onChange(of: connection.room) { _, newRoom in
            player.update(newRoom)
        }
    }

    private func create() {
        message = "Creating a room..."
        Task {
            do {
                let code = try await createRoom()
                message = ""
                try await connection.connect(code: code)
            } catch {
                message = "Could not reach the server"
                print(error)
            }
        }
    }

    private func join(_ code: String) {
        message = "Joining..."
        Task {
            do {
                if try await joinRoom(code: code) != nil {
                    message = ""
                    try await connection.connect(code: code)
                } else {
                    message = "Room not found"
                }
            } catch {
                message = "Could not reach the server"
                print(error)
            }
        }
    }

    private func send(_ action: RoomAction) {
        Task {
            do {
                try await connection.send(action)
            } catch {
                print(error)
            }
        }
    }
}

#Preview {
    ContentView()
}
