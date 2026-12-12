// xcode: set sdk=iOS

import SwiftUI

struct RoomResponse: Codable{
    let code: String
}

struct Track: Codable {
    let uniqueId: String
    let source: String
    let sourceId: String
    let title: String
    let duration: Double
}

struct RoomState: Codable{
    let roomCode: String
    let queue: [Track]
    let anchorTime: TimeInterval
    let timeElapsed:TimeInterval
    let isPlaying: Bool
    let currentTrack: Track?
    let listenerCount: Int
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



struct ContentView: View {
    @State private var message = "No room yet"
    @State private var name = ""
    @State private var joinCode = ""
    @State private var room: RoomState?
    
    func connect(code: String) async throws {
        let url = URL(string: "ws://127.0.0.1:8000/ws/\(code)")!
        let socket = URLSession.shared.webSocketTask(with: url)
        socket.resume()
        
        while true {
            let message = try await socket.receive()
            
            switch message{
            case .string(let text):
                print("This is the text which is printing before")
                let data = Data(text.utf8)
                let decoder = JSONDecoder()
                decoder.keyDecodingStrategy = .convertFromSnakeCase
                if let reply = try? decoder.decode(RoomState.self, from: data){
                    room = reply
                }
            default:
                break
            }
        }
        
    }
    
    
    var body: some View {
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
                        message = "Room code: \(code)"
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
                        if let room = try await joinRoom(code: joinCode){
                            print("Room Exist")
                            print("RoomCode \(room.roomCode.uppercased())")
                            print(room.currentTrack?.title ?? "Nothign is playing" )
                            
                            try await connect(code: joinCode)
                        }else{
                            print("Your room does not exist")
                        }
                    } catch {
                        message = "Server Unreachable"
                        print(error)
                    }
                }
            }
            .buttonStyle(.bordered)
            
            if let room{
                Text(room.currentTrack?.title ?? "Nothing playing")
                Text("Queue: \(room.queue.count)")
                Text("\(room.listenerCount)")
            }
        }
        .padding()
    }
}

#Preview {
    ContentView()
}

