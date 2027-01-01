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
    @State private var message = "No room yet"
    @State private var name = ""
    @State private var joinCode = ""
    @State private var connection = RoomConnection()
    @State private var link = ""
    @State private var player = RoomPlayer()

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                Text(message)
                    .font(.title)
                TextField("Your Name", text:$name)
                    .textFieldStyle(.roundedBorder)
                TextField("Enter Room Code ", text:$joinCode)
                    .textFieldStyle(.roundedBorder)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.characters)
            
                Button("Create Room") {
                    message = "Generating Room"
                    Task {
                        do {
                            let code = try await createRoom()
                            joinCode = code
                            message = "Room code: \(code)"
                            try await connection.connect(code: code)
                        } catch {
                            message = "Could not reach the server"
                            print(error)
                        }
                    }
                }
                .buttonStyle(.borderedProminent)
            
                Button("Join Room"){
                    Task {
                        do {
                            if try await joinRoom(code: joinCode) != nil {
                                message = "Joined \(joinCode.uppercased())"
                                try await connection.connect(code: joinCode)
                            } else {
                                message = "Room not found"
                            }
                        } catch {
                            message = "Server Unreachable"
                            print(error)
                        }
                    }
                }
                .buttonStyle(.bordered)
            
                if let room = connection.room {
                    Text(room.currentTrack?.title ?? "Nothing playing")
                    Text("Queue: \(room.queue.count)")
                    Text("\(room.listenerCount)")
                
                    if let errorMessage = connection.errorMessage {
                        Text(errorMessage)
                            .foregroundStyle(.red)
                    }

                    if !player.status.isEmpty {
                        Text(player.status)
                    }

                    HStack(spacing: 30) {
                        Button(room.isPlaying ? "Pause" : "Play") {
                            send(room.isPlaying ? .pause : .play)
                        }
                        Button("Skip") {
                            send(.skip)
                        }
                    }

                    TextField("Paste the video link here", text: $link)
                        .textFieldStyle(.roundedBorder)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                    Button("Add") {
                        send(.add(url: link))
                        link = ""
                    }

                    ForEach(room.queue) { track in
                        HStack {
                            Text(track.title)
                            Spacer()
                            Button("Remove") {
                                send(.remove(trackId: track.uniqueId))
                            }
                        }
                    }
                }
            }
            .padding()
        }
        .onChange(of: connection.room) { _, newRoom in
            player.update(newRoom)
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

