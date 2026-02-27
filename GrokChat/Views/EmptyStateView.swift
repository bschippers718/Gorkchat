import SwiftUI

struct EmptyStateView: View {
    @EnvironmentObject var store: ConversationStore
    @Environment(\.appTheme) var theme

    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "bubble.left.and.bubble.right")
                .font(.system(size: 48))
                .foregroundStyle(theme.accentColor.opacity(0.5))

            Text("No Conversation Selected")
                .font(.system(size: 18, weight: .semibold))

            Text("Select a conversation from the sidebar\nor start a new one.")
                .font(.system(size: 14))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            Button("New Conversation") {
                store.newConversation()
            }
            .buttonStyle(.borderedProminent)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            if let chatBg = theme.chatBackground {
                chatBg.ignoresSafeArea()
            }
        }
    }
}
