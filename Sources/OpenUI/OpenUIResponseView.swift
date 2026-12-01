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
    private let tools: OpenUITools
    private let onAction: (OpenUIAction) -> Void
    private let fallback: (String) -> Fallback

    public init(
        _ response: String,
        format: Format = .fenced,
        isStreaming: Bool = false,
        isTruncated: Bool = false,
        allowsActions: Bool = true,
        isDecorative: Bool = false,
        tools: OpenUITools = .init(),
        onAction: @escaping (OpenUIAction) -> Void,
        @ViewBuilder fallback: @escaping (String) -> Fallback
    ) {
        self.response = response
        self.format = format
        self.isStreaming = isStreaming
        self.isTruncated = isTruncated
        self.allowsActions = allowsActions
        self.isDecorative = isDecorative
        self.tools = tools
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
                    OpenUIResponseProgram(
                        input: .init(source: String(source), program: program,
                                     isStreaming: isStreaming || isTruncated || isPending),
                        tools: tools,
                        showsProgress: isStreaming,
                        allowsActions: allowsActions,
                        isDecorative: isDecorative,
                        onAction: onAction,
                        fallback: fallback
                    )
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

private struct OpenUIResponseProgram<Fallback: View>: View {
    struct Input: Equatable {
        let source: String
        let program: OpenUIProgram
        let isStreaming: Bool
    }

    let input: Input
    let showsProgress: Bool
    let allowsActions: Bool
    let isDecorative: Bool
    let onAction: (OpenUIAction) -> Void
    let fallback: (String) -> Fallback

    @State private var session: OpenUISession?
    @State private var displayedInput: Input?

    init(
        input: Input,
        tools: OpenUITools,
        showsProgress: Bool,
        allowsActions: Bool,
        isDecorative: Bool,
        onAction: @escaping (OpenUIAction) -> Void,
        fallback: @escaping (String) -> Fallback
    ) {
        self.input = input
        self.tools = tools
        self.showsProgress = showsProgress
        self.allowsActions = allowsActions
        self.isDecorative = isDecorative
        self.onAction = onAction
        self.fallback = fallback
    }

    private let tools: OpenUITools

    var body: some View {
        Group {
            if let session, let component = session.root.flatMap(OpenUIComponent.init) {
                OpenUIComponentView(component: component, allowsActions: allowsActions && displayedInput == input && !input.isStreaming,
                                    isDecorative: isDecorative, session: session, onAction: onAction)
            } else if showsProgress {
                OpenUIProgressView()
            } else {
                fallback(input.source)
            }
        }
        .onAppear {
            synchronize()
            session?.setActive(!isDecorative)
        }
        .onChange(of: input) { synchronize() }
        .onChange(of: isDecorative) { session?.setActive(!isDecorative) }
        .onDisappear { session?.setActive(false) }
    }

    private func synchronize() {
        if let session {
            if let previous = displayedInput, previous.source != input.source,
               !(previous.isStreaming && input.source.hasPrefix(previous.source)) {
                session.replace(input.program, isStreaming: input.isStreaming)
            } else {
                session.update(input.program, isStreaming: input.isStreaming)
            }
        } else {
            session = OpenUISession(input.program, isStreaming: input.isStreaming, tools: tools, isActive: false)
        }
        displayedInput = input
    }
}

/// Renders a host-owned session for a standalone program that may receive incremental edits.
public struct OpenUIProgramView: View {
    private let session: OpenUISession
    private let allowsActions: Bool
    private let onAction: (OpenUIAction) -> Void

    public init(
        _ session: OpenUISession,
        allowsActions: Bool = true,
        onAction: @escaping (OpenUIAction) -> Void = { _ in }
    ) {
        self.session = session
        self.allowsActions = allowsActions
        self.onAction = onAction
    }

    public var body: some View {
        if let component = session.root.flatMap(OpenUIComponent.init) {
            OpenUIComponentView(component: component, allowsActions: allowsActions && !session.isStreaming,
                                isDecorative: false, session: session, onAction: onAction)
        } else if session.isStreaming {
            OpenUIProgressView()
        }
    }
}

private struct OpenUIProgressView: View {
    var body: some View {
        ProgressView()
            .controlSize(.small)
            .accessibilityLabel("Preparing interactive response")
    }
}

public extension OpenUIResponseView where Fallback == Text {
    init(
        _ response: String,
        format: Format = .fenced,
        isStreaming: Bool = false,
        tools: OpenUITools = .init(),
        onAction: @escaping (OpenUIAction) -> Void
    ) {
        self.init(response, format: format, isStreaming: isStreaming, tools: tools, onAction: onAction) { text in
            Text((try? AttributedString(markdown: text)) ?? AttributedString(text))
        }
    }
}
