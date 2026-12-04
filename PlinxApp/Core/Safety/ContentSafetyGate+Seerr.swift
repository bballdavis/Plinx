import Foundation
import PlinxCore

// ─────────────────────────────────────────────────────────────────────────────
// ContentSafetyGate + Seerr — judging titles that are not in the library
// ─────────────────────────────────────────────────────────────────────────────
//
// Seerr titles are not in the family's library and no parent curated them, so
// the rule is stricter than for library items. A title is shown only when:
//
//   1. it is a movie or a show (`SeerrTitleRef` has no other case);
//   2. its TMDB adult flag is not set;
//   3. it has a US certification: for a movie, every non-empty certification
//      of its US releases, across all release types; for a show, its US
//      content rating. Only US systems are read, because the ceilings are US
//      ratings and `ContentRatingNormalizer` maps no other system;
//   4. none of them is adult-only (NC-17, X, any 18+ certificate);
//   5. at least one is a rating `ContentRatingNormalizer` recognizes. Values it
//      can't read (NR, blank, another system) don't count, and a title with
//      none is hidden even when the parent allows unrated content:
//      `allowUnrated` does not apply to Seerr;
//   6. every recognized one is within the ceiling of its own scale (TV ratings
//      against the TV ceiling, movie ratings against the movie ceiling), so a
//      movie is judged on its strictest US certification;
//   7. the policy requires no label. Seerr titles carry none, so a label
//      policy hides every Seerr title, which fails closed like library items.
//
// The judgment reads the current policy, so a policy change re-judges every
// cached certification without a request. A Seerr decision never lets a title
// play: a downloaded file is judged again by the library boundary on its own
// Plex or Jellyfin rating.
//
// ─────────────────────────────────────────────────────────────────────────────

extension ContentSafetyGate {
    /// Whether kid screens may show a Seerr title with this certification.
    func isAllowed(_ certification: SeerrCertification) -> Bool {
        decision(for: certification) == .allowed
    }

    /// Why a Seerr title is allowed or rejected, for parent-facing diagnostics. Never shown to children.
    func decision(for certification: SeerrCertification) -> FilterDecision {
        guard !certification.isAdult else { return .rejected(reason: .adultOnlyRating) }
        var recognized: [String] = []
        for rating in certification.usCertifications {
            switch ContentRatingNormalizer.classify(rating) {
            case .adultOnly:
                return .rejected(reason: .adultOnlyRating)
            case .rated:
                recognized.append(rating)
            case .unrated:
                continue
            }
        }
        // `allowUnrated` is forced off: an uncertified Seerr title is never shown.
        let interceptor = SafetyInterceptor(policy: SafetyPolicy(
            labelMatchMode: policy.labelMatchMode,
            maxMovieRating: policy.maxMovieRating,
            maxTVRating: policy.maxTVRating,
            allowUnrated: false,
        ))
        guard !recognized.isEmpty else {
            return interceptor.explain(Self.seerrItem(certification, rating: nil))
        }
        for rating in recognized {
            let decision = interceptor.explain(Self.seerrItem(certification, rating: rating))
            guard decision == .allowed else { return decision }
        }
        return .allowed
    }

    /// The certification a Seerr title page shows: the strictest recognized one. `nil` when none is recognized.
    static func shownRating(of certification: SeerrCertification) -> PlinxRating? {
        certification.usCertifications.compactMap(PlinxRating.from(contentRating:)).max()
    }

    private static func seerrItem(_ certification: SeerrCertification, rating: String?) -> PlinxMediaItem {
        PlinxMediaItem(
            id: "seerr.\(certification.ref.kind.rawValue).\(certification.ref.tmdbID)",
            title: "",
            labels: [],
            contentRating: rating,
        )
    }
}
