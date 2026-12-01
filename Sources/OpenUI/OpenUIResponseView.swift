import SwiftUI

/// Renders the built-in Swift OpenUI component library as a response streams.
public struct OpenUIResponseView<Fallback: View>: View {
    public enum Format: Sendable {
        /// Markdown and fenced OpenUI Lang blocks.
        case fenced
        /// A standalone OpenUI Lang program.
        case program
    }

    private let response: String
    private let format: Format
    private let isStreaming: Bool
    private let isTruncated: Bool
    private let allowsActions: Bool
    private let isDecorative: Bool
    private let onAction: (OpenUIAction) -> Void
    private let fallback: (String) -> Fallback

    public init(
        _ response: String,
        format: Format = .fenced,
        isStreaming: Bool = false,
        isTruncated: Bool = false,
        allowsActions: Bool = true,
        isDecorative: Bool = false,
        onAction: @escaping (OpenUIAction) -> Void,
        @ViewBuilder fallback: @escaping (String) -> Fallback
    ) {
        self.response = response
        self.format = format
        self.isStreaming = isStreaming
        self.isTruncated = isTruncated
        self.allowsActions = allowsActions
        self.isDecorative = isDecorative
        self.onAction = onAction
        self.fallback = fallback
    }

    public var body: some View {
        let sections = sections
        VStack(alignment: .leading, spacing: 12) {
            ForEach(sections.indices, id: \.self) { index in
                switch sections[index] {
                case .markdown(let text):
                    fallback(String(text))
                case .interface(let source, let program, let isPending):
                    if let root = program.root(), let component = OpenUIComponent(root) {
                        OpenUIComponentView(
                            component: component,
                            allowsActions: allowsActions && !isStreaming && !isPending,
                            isDecorative: isDecorative,
                            onAction: onAction
                        )
                    } else if isPending && isStreaming {
                        ProgressView()
                            .controlSize(.small)
                            .accessibilityLabel("Preparing interactive response")
                    } else {
                        fallback(String(source))
                    }
                }
            }
        }
        .allowsHitTesting(!isDecorative)
        .accessibilityHidden(isDecorative)
    }

    private var sections: [OpenUIResponse.Section] {
        let isPending = isStreaming || isTruncated
        switch format {
        case .fenced:
            return OpenUIResponse.sections(in: response, isStreaming: isPending)
        case .program:
            return [.interface(
                source: response[...],
                program: OpenUIProgram(response[...], streaming: isPending),
                isPending: isPending
            )]
        }
    }
}

public extension OpenUIResponseView where Fallback == Text {
    init(
        _ response: String,
        format: Format = .fenced,
        isStreaming: Bool = false,
        onAction: @escaping (OpenUIAction) -> Void
    ) {
        self.init(response, format: format, isStreaming: isStreaming, onAction: onAction) { text in
            Text((try? AttributedString(markdown: text)) ?? AttributedString(text))
        }
    }
}
