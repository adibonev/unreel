import SwiftUI

// A round keypad key with a subtle fill that lights up while pressed, like the iPhone passcode keys.
struct PINKeyButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(Color.primary.opacity(configuration.isPressed ? 0.28 : 0.1), in: Circle())
            .contentShape(Circle())
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}
