import SwiftUI

struct LobbyView: View {
    @Binding var name: String
    let message: String
    let create: () -> Void
    let join: (String) -> Void

    @State private var code = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Spacer()

            Text("Listen\ntogether")
                .font(.system(size: 44, weight: .bold, design: .rounded))
            Text("One room, one queue, everyone in sync.")
                .foregroundStyle(.secondary)

            TextField("Your name", text: $name)
                .padding()
                .background(Theme.card, in: Capsule())

            Button(action: create) {
                VStack(spacing: 12) {
                    Image(systemName: "hifispeaker.2.fill")
                        .font(.system(size: 60))
                    Text("Start a room")
                        .font(.title2.bold())
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 36)
                .background(Theme.accent, in: RoundedRectangle(cornerRadius: 32))
                .foregroundStyle(.black)
            }

            HStack {
                TextField("Room code", text: $code)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .padding()
                    .background(Theme.card, in: Capsule())
                Button("Join") { join(code) }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .foregroundStyle(code.count == 5 ? Color.black : Color.secondary)
                    .disabled(code.count != 5)
            }

            Text(message)
                .foregroundStyle(.secondary)

            Spacer()
        }
        .padding(24)
    }
}
