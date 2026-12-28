import SwiftUI

enum AppStyle {
    static let lime = Color(red: 0.78, green: 0.95, blue: 0.38)
    static let background = Color(red: 0.045, green: 0.055, blue: 0.07)
    static let card = Color(red: 0.10, green: 0.12, blue: 0.14)
}

struct SessionButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.headline).foregroundStyle(.black).frame(maxWidth: .infinity).padding(16).frame(minHeight: 44).background(AppStyle.lime.opacity(configuration.isPressed ? 0.7 : 1), in: RoundedRectangle(cornerRadius: 16))
    }
}

                                

/// Visible back action for pushed screens; dismiss pops exactly one destination.
struct RepVoiceBackButton: View {
    let action: () -> Void
    var body: some View {
        Button(action: action) { Label("Back", systemImage: "chevron.left").font(.body.weight(.medium)) }
            .frame(minHeight: 44).tint(AppStyle.lime).accessibilityLabel("Back").accessibilityIdentifier("repVoiceBack")
    }
}
private struct RepVoiceBackModifier: ViewModifier {
    @Environment(\.dismiss) private var dismiss
    func body(content: Content) -> some View {
        content.navigationBarBackButtonHidden(true)
            .toolbar(.visible, for: .navigationBar)
            .toolbar { ToolbarItem(placement: .topBarLeading) { RepVoiceBackButton { dismiss() } } }
    }
}
extension View {
    func repVoiceBack() -> some View { modifier(RepVoiceBackModifier()) }
}
