import PlinxUI
import SwiftUI

/// Connection recovery shown only when the family's media truly cannot be
/// reached:
///
/// - `.sessionUpdate`: the saved session could not be restored
///   (`SessionManager.Status.migrationFailed`: the one-time update to accounts
///   and profiles needs the Keychain and plex.tv). The previous session is
///   kept; retrying hydrates again, and the app also retries when the network
///   returns or the device unlocks. On iPhone and iPad, offline Downloads may
///   be shown with it.
/// - `.serversUnreachable`: a ready session whose servers cannot be reached:
///   on Apple TV (no downloads) when every server is unreachable, and on
///   iPhone and iPad above the offline Downloads root. Retrying reconnects
///   the servers.
///
/// Two styles: a centered `.card` (every Apple TV use, and the update failure
/// with nothing to show) and, on iPhone and iPad, a compact `.banner` that the
/// Downloads screen places above its title row, so it never covers the
/// downloads it tells the family they can still watch.
///
/// Never shown while the session is still connecting.
struct PlinxConnectionRecoveryView: View {
    enum Context {
        case sessionUpdate
        case serversUnreachable
    }

    enum Style {
        case card
        case banner
    }

    @Environment(SessionManager.self) private var sessionManager
    @Environment(ServerRegistry.self) private var registry
    @State private var isRetrying = false

    var context: Context = .sessionUpdate
    /// True when offline Downloads are shown with the notice.
    var downloadsAvailable = false
    /// Apple TV always uses the card.
    var style: Style = .card

    private var isOffline: Bool {
        !registry.availability.hasNetworkPath
    }

    var body: some View {
        #if os(tvOS)
        card
        #else
        switch style {
        case .card:
            card
        case .banner:
            banner
        }
        #endif
    }

    private var card: some View {
        VStack(spacing: 12) {
            icon
                .font(.title2)
            // System text styles: no type role has their Apple TV size (38 and 29 points).
            Text("offline.recovery.title", tableName: "Plinx")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            message
                .font(.subheadline)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            retryButton
        }
        .foregroundStyle(.textPrimary)
        .padding(24)
        .frame(maxWidth: 420)
        .plinxGlass(.panel, in: RoundedRectangle(cornerRadius: Radius.overlay, style: .continuous))
        .padding()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("connectionRecovery")
    }

    #if !os(tvOS)
    private var banner: some View {
        HStack(spacing: 12) {
            icon
                .font(.title3)
                .foregroundStyle(.textSecondary)

            VStack(alignment: .leading, spacing: 2) {
                Text("offline.recovery.title", tableName: "Plinx")
                    .font(.subheadline.weight(.semibold))
                message
                    .font(.footnote)
                    .foregroundStyle(.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)

            retryButton
        }
        .foregroundStyle(.textPrimary)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .plinxGlass(.panel, in: RoundedRectangle(cornerRadius: Radius.control, style: .continuous))
        .padding(.horizontal, LayoutMetrics.pageMargin)
        .padding(.top, 4)
        .padding(.bottom, 2)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("connectionRecovery.banner")
    }
    #endif

    private var icon: some View {
        Image(systemName: isOffline ? "wifi.exclamationmark" : "arrow.triangle.2.circlepath")
            .accessibilityHidden(true)
    }

    private var retryButton: some View {
        Button {
            retry()
        } label: {
            if isRetrying {
                ProgressView()
                    .accessibilityLabel(Text("offline.recovery.reconnecting", tableName: "Plinx"))
            } else {
                Text("offline.recovery.retry", tableName: "Plinx")
            }
        }
        .buttonStyle(.plinx(.primary, width: .fit))
        #if os(tvOS)
        // Not disabled while retrying: a disabled button gives up focus on
        // Apple TV, and the card has nothing else to focus, so focus would
        // jump to the header. `retry()` ignores presses while one runs.
        .focusEffectDisabled()
        #else
        // The banner sits above the Downloads title, so its button is compact.
        .controlSize(style == .banner ? .small : .regular)
        .disabled(isRetrying)
        #endif
        .accessibilityIdentifier("connectionRecovery.retry")
    }

    @ViewBuilder
    private var message: some View {
        if isOffline {
            if downloadsAvailable {
                Text("offline.recovery.message", tableName: "Plinx")
            } else {
                Text("offline.recovery.tvMessage", tableName: "Plinx")
            }
        } else {
            switch context {
            case .sessionUpdate:
                Text(Self.updateMessage)
            case .serversUnreachable:
                Text(Self.serversUnreachableMessage)
            }
        }
    }

    private func retry() {
        guard !isRetrying else { return }
        isRetrying = true
        Task {
            switch context {
            case .sessionUpdate:
                await sessionManager.hydrate()
            case .serversUnreachable:
                registry.retryUnavailable()
                await registry.waitForFirstReady(timeout: .seconds(5))
            }
            isRetrying = false
        }
    }

    static var updateMessage: String {
        String(
            localized: "offline.recovery.plinx.updateMessage",
            defaultValue: "Plinx couldn’t finish updating your sign-in. Your account is kept. Try again in a moment.",
            table: "Plinx"
        )
    }

    static var serversUnreachableMessage: String {
        String(
            localized: "offline.recovery.plinx.serversUnreachable",
            defaultValue: "Plinx can’t reach your media server. Make sure it’s turned on, then try again.",
            table: "Plinx"
        )
    }
}
