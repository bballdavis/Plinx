import SwiftUI

struct PlayerWrapper: View {
    let viewModel: PlayerViewModel
    let isPlaybackAuthorized: @MainActor (MediaItem) -> Bool
    let onViewModelChange: @MainActor (PlayerViewModel) -> Void

    /// The default authorization is the shared safety boundary, so a caller that passes nothing still plays only
    /// what the active policy allows.
    init(
        viewModel: PlayerViewModel,
        isPlaybackAuthorized: @escaping @MainActor (MediaItem) -> Bool = { ContentSafetyGate.shared.isAllowed($0) },
        onViewModelChange: @escaping @MainActor (PlayerViewModel) -> Void = { _ in },
    ) {
        self.viewModel = viewModel
        self.isPlaybackAuthorized = isPlaybackAuthorized
        self.onViewModelChange = onViewModelChange
    }

    var body: some View {
        PlayerView(
            viewModel: viewModel,
            isPlaybackAuthorized: isPlaybackAuthorized,
            onViewModelChange: onViewModelChange,
        )
        .transition(.opacity)
    }
}
