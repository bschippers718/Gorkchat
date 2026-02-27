import SwiftUI
import AppKit

// MARK: - MarkdownView (renders markdown as native NSTextView for proper text selection)

struct MarkdownView: View {
    let text: String
    @Environment(\.appTheme) var theme

    var body: some View {
        let groups = buildContentGroups()
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(groups.enumerated()), id: \.offset) { index, group in
                switch group {
                case .text(let attrString):
                    SelectableText(attributedString: attrString)
                        .padding(.top, index > 0 ? 14 : 0)
                case .code(let language, let code):
                    CodeBlockView(code: code, language: language)
                        .padding(.top, index > 0 ? 14 : 0)
                }
            }
        }
    }

    // MARK: - Content grouping

    private enum ContentGroup {
        case text(NSAttributedString)
        case code(language: String, code: String)
    }

    /// Groups consecutive non-code blocks into single attributed strings
    /// so text selection works across paragraphs, headers, and list items.
    private func buildContentGroups() -> [ContentGroup] {
        let blocks = parseBlocks(text)
        var groups: [ContentGroup] = []
        var textRun: [MarkdownBlock] = []

        func flush() {
            guard !textRun.isEmpty else { return }
            groups.append(.text(combinedAttributedString(for: textRun)))
            textRun = []
        }

        for block in blocks {
            if case .codeBlock(let lang, let code) = block {
                flush()
                groups.append(.code(language: lang, code: code))
            } else {
                textRun.append(block)
            }
        }
        flush()
        return groups
    }

    /// Builds one NSAttributedString from a run of text blocks,
    /// using paragraph spacing to separate them.
    private func combinedAttributedString(for blocks: [MarkdownBlock]) -> NSAttributedString {
        let result = NSMutableAttributedString()
        for (i, block) in blocks.enumerated() {
            if i > 0 {
                result.append(NSAttributedString(string: "\n"))
            }
            let prev: MarkdownBlock? = i > 0 ? blocks[i - 1] : nil
            result.append(attributedString(for: block, spacingBefore: blockSpacing(for: block, after: prev)))
        }
        return result
    }

    // MARK: - Attributed string rendering per block

    private func attributedString(for block: MarkdownBlock, spacingBefore: CGFloat = 0) -> NSAttributedString {
        let baseFont = NSFont.systemFont(ofSize: 14.5)
        let monoFont = NSFont.monospacedSystemFont(ofSize: 14.5, weight: .regular)
        let bodyFont = theme.usesMonospacedBody ? monoFont : baseFont

        let paragraphStyle = NSMutableParagraphStyle()
        paragraphStyle.lineSpacing = 5
        paragraphStyle.paragraphSpacingBefore = spacingBefore

        let baseAttrs: [NSAttributedString.Key: Any] = [
            .font: bodyFont,
            .foregroundColor: NSColor.labelColor,
            .paragraphStyle: paragraphStyle
        ]

        switch block {
        case .paragraph(let content):
            return renderInline(content, baseAttrs: baseAttrs)

        case .header(let level, let content):
            let size: CGFloat = level == 1 ? 19 : level == 2 ? 16 : 14.5
            let weight: NSFont.Weight = level <= 2 ? .bold : .semibold
            let font = theme.usesMonospacedBody
                ? NSFont.monospacedSystemFont(ofSize: size, weight: weight)
                : NSFont.systemFont(ofSize: size, weight: weight)
            var attrs = baseAttrs
            attrs[.font] = font
            return renderInline(content, baseAttrs: attrs)

        case .bulletItem(let content):
            let bullet = NSMutableAttributedString(
                string: "•  ",
                attributes: [
                    .font: NSFont.systemFont(ofSize: 15),
                    .foregroundColor: NSColor(Color.accentColor).withAlphaComponent(0.7),
                    .paragraphStyle: paragraphStyle
                ]
            )
            bullet.append(renderInline(content, baseAttrs: baseAttrs))
            return bullet

        case .numberedItem(let number, let content):
            let num = NSMutableAttributedString(
                string: "\(number).  ",
                attributes: [
                    .font: NSFont.systemFont(ofSize: 14, weight: .semibold),
                    .foregroundColor: NSColor(Color.accentColor).withAlphaComponent(0.7),
                    .paragraphStyle: paragraphStyle
                ]
            )
            num.append(renderInline(content, baseAttrs: baseAttrs))
            return num

        case .codeBlock:
            return NSAttributedString()
        }
    }

    private func renderInline(_ raw: String, baseAttrs: [NSAttributedString.Key: Any]) -> NSAttributedString {
        let result = NSMutableAttributedString()
        var remaining = raw

        let patterns: [(NSRegularExpression, ([NSAttributedString.Key: Any]) -> [NSAttributedString.Key: Any])] = [
            (try! NSRegularExpression(pattern: "`([^`]+)`"), { attrs in
                var a = attrs
                a[.font] = NSFont.monospacedSystemFont(ofSize: 13, weight: .regular)
                a[.foregroundColor] = NSColor(Color.accentColor)
                return a
            }),
            (try! NSRegularExpression(pattern: "\\*\\*(.+?)\\*\\*"), { attrs in
                var a = attrs
                if let font = attrs[.font] as? NSFont {
                    a[.font] = NSFontManager.shared.convert(font, toHaveTrait: .boldFontMask)
                }
                return a
            }),
            (try! NSRegularExpression(pattern: "__(.+?)__"), { attrs in
                var a = attrs
                if let font = attrs[.font] as? NSFont {
                    a[.font] = NSFontManager.shared.convert(font, toHaveTrait: .boldFontMask)
                }
                return a
            }),
            (try! NSRegularExpression(pattern: "\\*(.+?)\\*"), { attrs in
                var a = attrs
                if let font = attrs[.font] as? NSFont {
                    a[.font] = NSFontManager.shared.convert(font, toHaveTrait: .italicFontMask)
                }
                return a
            }),
            (try! NSRegularExpression(pattern: "_(.+?)_"), { attrs in
                var a = attrs
                if let font = attrs[.font] as? NSFont {
                    a[.font] = NSFontManager.shared.convert(font, toHaveTrait: .italicFontMask)
                }
                return a
            }),
        ]

        while !remaining.isEmpty {
            var earliest: (range: Range<String.Index>, inner: String,
                           transform: ([NSAttributedString.Key: Any]) -> [NSAttributedString.Key: Any])?

            for (regex, transform) in patterns {
                let nsRange = NSRange(remaining.startIndex..., in: remaining)
                if let match = regex.firstMatch(in: remaining, range: nsRange),
                   let range = Range(match.range, in: remaining),
                   let innerRange = Range(match.range(at: 1), in: remaining) {
                    let inner = String(remaining[innerRange])
                    if earliest == nil || range.lowerBound < earliest!.range.lowerBound {
                        earliest = (range, inner, transform)
                    }
                }
            }

            if let match = earliest {
                let before = String(remaining[remaining.startIndex..<match.range.lowerBound])
                if !before.isEmpty {
                    result.append(NSAttributedString(string: before, attributes: baseAttrs))
                }
                result.append(NSAttributedString(string: match.inner, attributes: match.transform(baseAttrs)))
                remaining = String(remaining[match.range.upperBound...])
            } else {
                result.append(NSAttributedString(string: remaining, attributes: baseAttrs))
                break
            }
        }
        return result
    }

    // MARK: - Spacing

    private func blockSpacing(for block: MarkdownBlock, after prev: MarkdownBlock?) -> CGFloat {
        guard let prev else { return 0 }
        if block.isListItem {
            return prev.isListItem ? 5 : 12
        }
        switch (prev, block) {
        case (.header, _): return 6
        case (_, .header): return 16
        default: return 10
        }
    }

    // MARK: - Block parser

    func parseBlocks(_ text: String) -> [MarkdownBlock] {
        let lines = text.components(separatedBy: "\n")
        var blocks: [MarkdownBlock] = []
        var i = 0
        var pendingParagraph: [String] = []

        func flushParagraph() {
            let joined = pendingParagraph.joined(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines)
            if !joined.isEmpty { blocks.append(.paragraph(joined)) }
            pendingParagraph = []
        }

        while i < lines.count {
            let line = lines[i]
            let trimmed = line.trimmingCharacters(in: .whitespaces)

            if line.hasPrefix("```") {
                flushParagraph()
                let lang = String(line.dropFirst(3)).trimmingCharacters(in: .whitespaces)
                var codeLines: [String] = []
                i += 1
                while i < lines.count && !lines[i].hasPrefix("```") {
                    codeLines.append(lines[i])
                    i += 1
                }
                blocks.append(.codeBlock(lang, codeLines.joined(separator: "\n")))
                i += 1
                continue
            }

            if line.hasPrefix("### ") {
                flushParagraph()
                blocks.append(.header(3, String(line.dropFirst(4))))
            } else if line.hasPrefix("## ") {
                flushParagraph()
                blocks.append(.header(2, String(line.dropFirst(3))))
            } else if line.hasPrefix("# ") {
                flushParagraph()
                blocks.append(.header(1, String(line.dropFirst(2))))
            } else if trimmed.hasPrefix("- ") || trimmed.hasPrefix("* ") || trimmed.hasPrefix("• ") {
                flushParagraph()
                let content = String(trimmed.dropFirst(2))
                blocks.append(.bulletItem(content))
            } else if let match = trimmed.range(of: #"^(\d+)\.\s"#, options: .regularExpression) {
                flushParagraph()
                let numStr = String(trimmed[match].dropLast(2))
                let num = Int(numStr) ?? 1
                let content = String(trimmed[match.upperBound...])
                blocks.append(.numberedItem(num, content))
            } else if trimmed.isEmpty {
                flushParagraph()
            } else {
                pendingParagraph.append(line)
            }

            i += 1
        }
        flushParagraph()
        return blocks
    }
}

// MARK: - Block type

enum MarkdownBlock {
    case paragraph(String)
    case header(Int, String)
    case codeBlock(String, String)
    case bulletItem(String)
    case numberedItem(Int, String)

    var isListItem: Bool {
        switch self {
        case .bulletItem, .numberedItem: return true
        default: return false
        }
    }
}

// MARK: - SelectableText (NSTextView wrapper — native macOS text selection)

struct SelectableText: NSViewRepresentable {
    let attributedString: NSAttributedString

    func makeNSView(context: Context) -> NSTextView {
        let textView = NSTextView()
        textView.isEditable = false
        textView.isSelectable = true
        textView.drawsBackground = false
        textView.backgroundColor = .clear
        textView.isRichText = true
        textView.textContainerInset = .zero
        textView.textContainer?.lineFragmentPadding = 0
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.autoresizingMask = [.width]
        textView.textContainer?.widthTracksTextView = true
        textView.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        textView.setContentHuggingPriority(.defaultHigh, for: .vertical)
        return textView
    }

    func updateNSView(_ textView: NSTextView, context: Context) {
        guard textView.attributedString() != attributedString else {
            return
        }

        // Preserve active text selection during streaming updates
        let selectedRange = textView.selectedRange()
        textView.textStorage?.setAttributedString(attributedString)

        let newLength = (textView.string as NSString).length
        if selectedRange.length > 0 {
            let clampedStart = min(selectedRange.location, newLength)
            let clampedEnd = min(selectedRange.location + selectedRange.length, newLength)
            if clampedStart < clampedEnd {
                textView.setSelectedRange(NSRange(location: clampedStart, length: clampedEnd - clampedStart))
            }
        }

        textView.invalidateIntrinsicContentSize()
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView textView: NSTextView, context: Context) -> CGSize? {
        let width = proposal.width ?? textView.bounds.width
        guard width > 0 else { return nil }
        textView.textContainer?.containerSize = NSSize(width: width, height: .greatestFiniteMagnitude)
        textView.layoutManager?.ensureLayout(for: textView.textContainer!)
        let usedRect = textView.layoutManager?.usedRect(for: textView.textContainer!) ?? .zero
        return CGSize(width: width, height: ceil(usedRect.height + 2))
    }
}

// MARK: - Code block

struct CodeBlockView: View {
    let code: String
    let language: String
    @State private var copied = false
    @State private var copyHovered = false
    @State private var isPressed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(language.isEmpty ? "code" : language)
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(.secondary)
                Spacer()
                Button {
                    withAnimation(.spring(response: 0.2, dampingFraction: 0.6)) { isPressed = true }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                        withAnimation(.spring(response: 0.2, dampingFraction: 0.6)) { isPressed = false }
                    }
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(code, forType: .string)
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) { copied = true }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                        withAnimation { copied = false }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: copied ? "checkmark" : "doc.on.doc")
                            .font(.system(size: 11))
                            .contentTransition(.symbolEffect(.replace.downUp.byLayer))
                        Text(copied ? "Copied!" : "Copy").font(.system(size: 11))
                    }
                    .foregroundStyle(copied ? Color.green : (copyHovered ? Color.primary : Color.secondary))
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .background(copyHovered ? Color.primary.opacity(0.07) : .clear,
                                in: RoundedRectangle(cornerRadius: 5))
                }
                .buttonStyle(.plain)
                .scaleEffect(isPressed ? 0.9 : 1)
                .animation(.spring(response: 0.2, dampingFraction: 0.65), value: copyHovered)
                .animation(.spring(response: 0.3, dampingFraction: 0.7), value: copied)
                .onHover { copyHovered = $0 }
            }
            .padding(.horizontal, 14).padding(.vertical, 9)
            .background(Color(nsColor: .separatorColor).opacity(0.4))

            ScrollView(.horizontal, showsIndicators: false) {
                Text(code)
                    .font(.system(size: 13, design: .monospaced))
                    .lineSpacing(4)
                    .foregroundStyle(.primary)
                    .textSelection(.enabled)
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .background(Color(nsColor: .textBackgroundColor),
                    in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Color(nsColor: .separatorColor), lineWidth: 0.5)
        )
    }
}
