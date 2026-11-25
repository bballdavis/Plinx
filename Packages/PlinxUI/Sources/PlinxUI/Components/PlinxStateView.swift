import SwiftUI

// ─────────────────────────────────────────────────────────────────────────────
// PlinxStateView — the one empty, error, offline and unavailable state of
// Plinx (docs/product/design-system-consolidation.md, step 7).
//
//   .empty        sparkles.tv           "Nothing here yet"
//   .error        wifi.exclamationmark  "We couldn't reach your videos"   Try again
//   .offline      wifi.slash            "You're offline"                  Go to Downloads
//   .unavailable  eye.slash             "This isn't available"
//
// One static glyph in the accent on a `surfaceSubtle` circle, a `sectionTitle`
// and a `bodyText` message in `textSecondary`. Nothing animates, so Reduce
// Motion has nothing to remove. A retry action draws only on `.error`, and the
// Downloads action only on `.offline` (callers offer it only where Downloads
// exists). `.unavailable` always uses its fixed copy, so it can never name a
// title the safety boundary refused. Loading is not a state here: use
// `PlinxLoadingStateView`.
// ─────────────────────────────────────────────────────────────────────────────

public struct PlinxStateView: View {
    public enum Kind: String, Hashable, Sendable, CaseIterable {
        case empty
        case error
        case offline
        case unavailable

        public var systemImage: String {
            switch self {
            case .empty: "sparkles.tv"
            case .error: "wifi.exclamationmark"
            case .offline: "wifi.slash"
            case .unavailable: "eye.slash"
            }
        }

        var defaultTitle: LocalizedStringResource {
            switch self {
            case .empty: LocalizedStringResource("plinx.state.empty.title", bundle: .atURL(Bundle.module.bundleURL))
            case .error: LocalizedStringResource("plinx.state.error.title", bundle: .atURL(Bundle.module.bundleURL))
            case .offline: LocalizedStringResource("plinx.state.offline.title", bundle: .atURL(Bundle.module.bundleURL))
            case .unavailable:
                LocalizedStringResource("plinx.state.unavailable.title", bundle: .atURL(Bundle.module.bundleURL))
            }
        }

        var defaultMessage: LocalizedStringResource? {
            switch self {
            case .empty: LocalizedStringResource("plinx.state.empty.message", bundle: .atURL(Bundle.module.bundleURL))
            case .error: LocalizedStringResource("plinx.state.error.message", bundle: .atURL(Bundle.module.bundleURL))
            case .offline: LocalizedStringResource("plinx.state.offline.message", bundle: .atURL(Bundle.module.bundleURL))
            case .unavailable: nil
            }
        }

        public var accessibilityIdentifier: String {
            "state.\(rawValue)"
        }
    }

    public let kind: Kind
    private let title: LocalizedStringResource?
    private let message: LocalizedStringResource?
    private let verbatimMessage: String?
    /// Whether a missing message falls back to the kind's default message.
    private let usesDefaultMessage: Bool
    private let titleIdentifier: String?
    private let actionIdentifier: String?
    private let onRetry: (() -> Void)?
    private let onGoToDownloads: (() -> Void)?

    /// - Parameters:
    ///   - title: Replaces the kind's default title. Ignored for `.unavailable`.
    ///   - message: Replaces the kind's default message. Ignored for `.unavailable`.
    ///   - titleIdentifier: An accessibility identifier for the title, for screens whose UI tests find a state by it.
    ///   - actionIdentifier: Replaces the action's identifier (`state.action.retry` or `state.action.downloads`).
    ///   - onRetry: Draws Try again. Only `.error` shows it.
    ///   - onGoToDownloads: Draws Go to Downloads. Only `.offline` shows it.
    public init(
        _ kind: Kind,
        title: LocalizedStringResource? = nil,
        message: LocalizedStringResource? = nil,
        titleIdentifier: String? = nil,
        actionIdentifier: String? = nil,
        onRetry: (() -> Void)? = nil,
        onGoToDownloads: (() -> Void)? = nil
    ) {
        self.kind = kind
        self.title = title
        self.message = message
        verbatimMessage = nil
        usesDefaultMessage = true
        self.titleIdentifier = titleIdentifier
        self.actionIdentifier = actionIdentifier
        self.onRetry = onRetry
        self.onGoToDownloads = onGoToDownloads
    }

    /// A state whose message is already localized text, such as an error a server or service described. A `nil`
    /// message shows none, without the kind's default.
    public init(
        _ kind: Kind,
        title: LocalizedStringResource? = nil,
        verbatimMessage: String?,
        titleIdentifier: String? = nil,
        actionIdentifier: String? = nil,
        onRetry: (() -> Void)? = nil,
        onGoToDownloads: (() -> Void)? = nil
    ) {
        self.kind = kind
        self.title = title
        message = nil
        self.verbatimMessage = verbatimMessage
        usesDefaultMessage = false
        self.titleIdentifier = titleIdentifier
        self.actionIdentifier = actionIdentifier
        self.onRetry = onRetry
        self.onGoToDownloads = onGoToDownloads
    }

    /// Whether the retry action draws: only errors offer it.
    public var showsRetry: Bool {
        kind == .error && onRetry != nil
    }

    /// Whether the Downloads action draws: only the offline state offers it.
    public var showsDownloads: Bool {
        kind == .offline && onGoToDownloads != nil
    }

    var resolvedTitle: LocalizedStringResource {
        kind == .unavailable ? kind.defaultTitle : (title ?? kind.defaultTitle)
    }

    /// The message drawn, or `nil` for none.
    var resolvedMessage: Text? {
        guard kind != .unavailable else { return nil }
        if let verbatimMessage {
            return Text(verbatim: verbatimMessage)
        }
        if let message {
            return Text(message)
        }
        return usesDefaultMessage ? kind.defaultMessage.map { Text($0) } : nil
    }

    public var body: some View {
        VStack(spacing: Metrics.spacing) {
            Image(systemName: kind.systemImage)
                .font(.system(size: Metrics.glyphSize, weight: .semibold))
                .foregroundStyle(Color.accentColor)
                .frame(width: Metrics.circleSize, height: Metrics.circleSize)
                .background(.surfaceSubtle, in: Circle())
                .accessibilityHidden(true)

            VStack(spacing: 8) {
                Text(resolvedTitle)
                    .font(.sectionTitle)
                    .foregroundStyle(.textPrimary)
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                    .modifier(PlinxOptionalAccessibilityIdentifier(identifier: titleIdentifier))

                if let resolvedMessage {
                    resolvedMessage
                        .font(.bodyText)
                        .foregroundStyle(.textSecondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: Metrics.textWidth)

            if showsRetry, let onRetry {
                Button(action: onRetry) {
                    Label {
                        Text("plinx.state.action.retry", bundle: .module)
                    } icon: {
                        Image(systemName: "arrow.clockwise")
                    }
                }
                .buttonStyle(.plinx(.secondary, width: .fit))
                .accessibilityIdentifier(actionIdentifier ?? "state.action.retry")
            }

            if showsDownloads, let onGoToDownloads {
                Button(action: onGoToDownloads) {
                    Label {
                        Text("plinx.state.action.downloads", bundle: .module)
                    } icon: {
                        Image(systemName: "arrow.down.circle")
                    }
                }
                .buttonStyle(.plinx(.secondary, width: .fit))
                .accessibilityIdentifier(actionIdentifier ?? "state.action.downloads")
            }
        }
        .padding(Metrics.padding)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(kind.accessibilityIdentifier)
    }

    enum Metrics {
        static var glyphSize: CGFloat {
            #if os(tvOS)
                88
            #else
                64
            #endif
        }

        static var circleSize: CGFloat {
            #if os(tvOS)
                168
            #else
                120
            #endif
        }

        static var spacing: CGFloat {
            #if os(tvOS)
                28
            #else
                20
            #endif
        }

        static var textWidth: CGFloat {
            #if os(tvOS)
                640
            #else
                320
            #endif
        }

        static var padding: CGFloat {
            #if os(tvOS)
                40
            #else
                24
            #endif
        }
    }
}
