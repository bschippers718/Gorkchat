import SwiftUI

struct SidebarView: View {
    @EnvironmentObject var store: ConversationStore
    @EnvironmentObject var skinStore: SkinStore
    @Environment(\.appTheme) var theme
    @State private var hoveredID: UUID?
    @State private var searchText = ""
    @State private var appeared = false

    private var sidebarBg: Color {
        if skinStore.activeSkin.hasBackground { return Color.black.opacity(0.15) }
        return theme.sidebarBackground ?? Color(nsColor: .windowBackgroundColor)
    }

    var filtered: [Conversation] {
        guard !searchText.isEmpty else { return store.conversations }
        return store.conversations.filter {
            $0.title.localizedCaseInsensitiveContains(searchText) ||
            $0.messages.contains { $0.content.localizedCaseInsensitiveContains(searchText) }
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack(spacing: 8) {
                ZStack {
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(Color.accentColor.opacity(0.15))
                        .frame(width: 28, height: 28)
                    Image(systemName: "sparkles")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Color.accentColor)
                }
                Text("GrokChat")
                    .font(.system(size: 15, weight: .semibold))
                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .opacity(appeared ? 1 : 0)
            .offset(y: appeared ? 0 : -6)

            Divider()

            // Search
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                    .font(.system(size: 13))
                TextField("Search conversations...", text: $searchText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13))
                if !searchText.isEmpty {
                    Button {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) { searchText = "" }
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .transition(.scale.combined(with: .opacity))
                }
            }
            .padding(8)
            .background(.fill.tertiary, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .opacity(appeared ? 1 : 0)
            .offset(y: appeared ? 0 : -4)

            // Conversation list
            if filtered.isEmpty {
                Spacer()
                Text(searchText.isEmpty ? "No conversations" : "No results")
                    .foregroundStyle(.secondary)
                    .font(.system(size: 13))
                    .transition(.opacity)
                Spacer()
            } else {
                ScrollView {
                    LazyVStack(spacing: 2) {
                        ForEach(Array(filtered.enumerated()), id: \.element.id) { index, conv in
                            ConversationRow(
                                conversation: conv,
                                isActive: conv.id == store.activeConversationID,
                                isHovered: hoveredID == conv.id
                            ) {
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                    store.selectConversation(conv.id)
                                }
                            } onDelete: {
                                withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                                    store.deleteConversation(conv.id)
                                }
                            }
                            .onHover { hovered in
                                withAnimation(.easeInOut(duration: 0.12)) {
                                    hoveredID = hovered ? conv.id : nil
                                }
                            }
                            .transition(.asymmetric(
                                insertion: .move(edge: .top).combined(with: .opacity),
                                removal: .move(edge: .leading).combined(with: .opacity)
                            ))
                            .opacity(appeared ? 1 : 0)
                            .offset(y: appeared ? 0 : 10)
                            .animation(
                                .spring(response: 0.4, dampingFraction: 0.8)
                                .delay(Double(min(index, 6)) * 0.04),
                                value: appeared
                            )
                        }
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .animation(.spring(response: 0.35, dampingFraction: 0.8), value: filtered.map(\.id))
                }
            }
        }
        .background(sidebarBg)
        .onAppear {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.8).delay(0.05)) {
                appeared = true
            }
        }
    }
}

struct ConversationRow: View {
    let conversation: Conversation
    let isActive: Bool
    let isHovered: Bool
    let onSelect: () -> Void
    let onDelete: () -> Void
    @State private var deleteHovered = false

    var body: some View {
        Button(action: onSelect) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(conversation.title)
                        .font(.system(size: 13, weight: .medium))
                        .lineLimit(1)
                        .foregroundStyle(.primary)

                    Text(conversation.preview)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer()

                if isHovered || isActive {
                    Button {
                        onDelete()
                    } label: {
                        Image(systemName: "trash")
                            .font(.system(size: 11))
                            .foregroundStyle(deleteHovered ? .red : .secondary)
                            .frame(width: 20, height: 20)
                    }
                    .buttonStyle(.plain)
                    .opacity(isHovered ? 1 : 0)
                    .scaleEffect(deleteHovered ? 1.1 : 1)
                    .animation(.spring(response: 0.2, dampingFraction: 0.7), value: deleteHovered)
                    .onHover { deleteHovered = $0 }
                    .transition(.scale(scale: 0.7).combined(with: .opacity))
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(isActive
                          ? Color.accentColor.opacity(0.14)
                          : (isHovered ? Color.primary.opacity(0.05) : .clear)
                    )
                    .animation(.easeInOut(duration: 0.12), value: isHovered)
                    .animation(.spring(response: 0.3, dampingFraction: 0.8), value: isActive)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(
                        isActive ? Color.accentColor.opacity(0.25) : .clear,
                        lineWidth: 1
                    )
                    .animation(.spring(response: 0.3, dampingFraction: 0.8), value: isActive)
            )
        }
        .buttonStyle(.plain)
        .scaleEffect(isHovered ? 1.005 : 1)
        .animation(.spring(response: 0.2, dampingFraction: 0.75), value: isHovered)
    }
}
