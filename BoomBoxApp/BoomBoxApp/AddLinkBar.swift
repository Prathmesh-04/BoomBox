import SwiftUI

struct AddLinkBar: View {
    let errorMessage: String?
    let send: (RoomAction) -> Void

    @State private var link = ""
    @FocusState private var isTyping: Bool

    var body: some View {
        VStack(spacing: 8) {
            if let errorMessage {
                Text(errorMessage).foregroundStyle(.red)
            }

            HStack {
                TextField("Paste a YouTube link", text: $link)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .focused($isTyping)
                    .padding(.leading, 12)

                CircleButton(icon: "plus", filled: true) {
                    send(.add(url: link))
                    link = ""
                    isTyping = false    // hide the keyboard
                }
                .disabled(link.isEmpty)
            }
            .padding(6)
            .background(Theme.card, in: Capsule())
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 8)
    }
}
