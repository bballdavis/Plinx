import SwiftUI
import PlinxUI

/// Logo or title over the bottom of the backdrop, with the facts and ratings under it.
struct DetailHeroTitle: View {
    @Environment(SettingsManager.self) private var settingsManager
    @Bindable var viewModel: MediaDetailViewModel
    var alignment: HorizontalAlignment = .center

    var body: some View {
        VStack(alignment: alignment, spacing: 10) {
            TitleLogoView(
                media: viewModel.media.mediaItem,
                title: logoTitle,
                logoPath: viewModel.media.mediaItem.preferredLogoPath ?? seriesLogoPath,
                maxSize: LayoutMetrics.heroLogoMaxSize,
                alignment: Alignment(horizontal: alignment, vertical: .bottom),
            )
            .frame(
                maxWidth: .infinity,
                minHeight: LayoutMetrics.heroLogoMaxSize.height / 2,
                alignment: Alignment(horizontal: alignment, vertical: .bottom),
            )

            if let subtitle {
                Text(subtitle)
                    .font(.rowTitle)
                    .foregroundStyle(.textPrimary)
                    .multilineTextAlignment(alignment == .center ? .center : .leading)
                    .lineLimit(2)
            }

            MediaFactsLine(facts: viewModel.titleFacts, badges: viewModel.titleBadges)

            OtherEditionsButton(viewModel: viewModel)

            if !viewModel.media.ratings.isEmpty {
                HStack(spacing: 12) {
                    ForEach(Array(viewModel.media.ratings.enumerated()), id: \.offset) { _, rating in
                        MediaRatingLabel(rating: rating, iconHeight: 16)
                            .font(.facts)
                    }
                }
                .foregroundStyle(.textSecondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: Alignment(horizontal: alignment, vertical: .center))
    }

    /// Episodes and seasons show their series' logo or name, with their own title under it.
    private var logoTitle: String {
        heading.title
    }

    private var subtitle: String? {
        heading.subtitle
    }

    private var heading: (title: String, subtitle: String?) {
        viewModel.titleHeading(spoilerProtection: settingsManager.interface.spoilerProtection)
    }

    private var seriesLogoPath: String? {
        viewModel.parentSeries?.mediaItem.logoPath
    }
}
