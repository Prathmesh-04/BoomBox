// xcode: set sdk=iOS

import SwiftUI

struct RoomResponse: Codable{
    let code: String
}

func createRoom() async throws -> String {
    let url = URL(string: "http://127.0.0.1:8000/rooms")!
    
    var request = URLRequest(url:url)
    request.httpMethod = "POST"
    
    let (data, _) = try await URLSession.shared.data(for: request)
    let reply = try JSONDecoder().decode(RoomResponse.self , from:data)
    return reply.code
}

func joinRoom(code: String) async throws -> Bool {
    let url = URL(string: "http://127.0.0.1:8000/rooms/\(code)")!
    var request = URLRequest(url: url)
    request.httpMethod = "GET"
    let (_ , response) = try await URLSession.shared.data(for: request)
    let http = response as? HTTPURLResponse
    if http?.statusCode == 200 {
        return true
    }else {
        return false
    }
}

struct ContentView: View {
    @State private var message = "No room yet"
    @State private var name = ""
    @State private var joinCode = ""

    var body: some View {
        VStack(spacing: 20) {
            Text(message)
                .font(.title)
            TextField("Your Name", text:$name)
                .textFieldStyle(.roundedBorder)
            TextField("Enter Room Code ", text:$joinCode)
                .textFieldStyle(.roundedBorder)
            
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
                        let check = try await joinRoom(code: joinCode)
                        if( check ){
                            message = "Joined Room \(joinCode.uppercased())"
                        }else{
                            message = "Room does not exist"
                        }
                    } catch {
                        message = "Server Unreachable"
                        print(error)
                    }
                }
            }
            .buttonStyle(.bordered)
        }
        .padding()
    }
}

#Preview {
    ContentView()
}

