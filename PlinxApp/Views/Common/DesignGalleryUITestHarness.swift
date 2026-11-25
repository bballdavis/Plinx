#if DEBUG
import PlinxUI
import SwiftUI

/// The `designGallery` UI-test route: every `PlinxButtonStyle` role and the shared media card, drawn on the shell
/// with fixed fixture values so `BrandingUITests` can check their geometry and Debug design semantics.
///
/// The cards take their badge and progress from `MediaItemCardModel`, the rules every app card uses, so the
/// standard card shows the watched badge with progress and the Continue Watching card shows progress alone.
struct DesignGalleryUITestHarness: View {
    static let cardTitle = "Moonbound"
    static let cardProgressPercentage = 40.0

    private struct ButtonRow: Identifiable {
        let id: String
        let role: PlinxButtonStyle.Role
        var width: PlinxButtonStyle.Width = .fill
    }

    private let buttons: [ButtonRow] = {
        var rows = [
            ButtonRow(id: "primary", role: .primary),
            ButtonRow(id: "secondary", role: .secondary),
            ButtonRow(id: "destructive", role: .destructive),
            ButtonRow(id: "brand", role: .brand, width: .fit),
            ButtonRow(id: "chip", role: .chip(isSelected: false)),
            ButtonRow(id: "chipSelected", role: .chip(isSelected: true)),
        ]
        #if !os(tvOS)
            rows.append(ButtonRow(id: "tile", role: .tile(isProminent: false)))
        #endif
        return rows
    }()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(buttons) { row in
                    Button {} label: {
                        Text(verbatim: row.id)
                    }
                    .buttonStyle(.plinx(row.role, width: row.width))
                    .accessibilityIdentifier("gallery.button.\(row.id)")
                }

                HStack(alignment: .top, spacing: 24) {
                    card(context: .standard, identifier: "gallery.card.standard")
                    card(context: .continueWatching, identifier: "gallery.card.continueWatching")
                }
                .padding(.top, 12)
            }
            .padding(24)
        }
        .background(Color.appBackground.ignoresSafeArea())
    }

    private func card(context: MediaItemCardModel.Context, identifier: String) -> some View {
        PlinxMediaCard(
            shape: context == .continueWatching ? .landscape : .poster,
            width: context == .continueWatching ? 240 : 140,
            title: Self.cardTitle,
            metadata: ["2024"],
            badge: MediaItemCardModel.badge(
                context: context,
                isWatched: true,
                remainingUnwatched: nil,
                download: nil
            ),
            progress: MediaItemCardModel.progress(percentage: Self.cardProgressPercentage)
        ) {
            PlinxCardArtworkPlaceholder()
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(identifier)
    }
}
#endif
