import SwiftUI

enum Theme {
    static let background = Color(red: 0.06, green: 0.06, blue: 0.06)    // #0F0F0F
    static let card = Color(red: 0.14, green: 0.14, blue: 0.14)          // #232323
    static let accent = Color(red: 0.74, green: 0.84, blue: 0.52)        // #BCD784
}

#Preview{
    HStack{
        Theme.background
        Theme.card
        Theme.accent
    }
}
