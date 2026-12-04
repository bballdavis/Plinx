import Foundation
@testable import Plinx
import Testing

@MainActor
struct MediaDeletionViewModelTests {
    private final class Calls {
        var deleted: [String] = []
    }

    private func makeViewModel(
        calls: Calls = Calls(),
        impactError: Error? = nil,
        deletionError: Error? = nil,
        approver: ParentPINApprover? = nil,
    ) -> MediaDeletionViewModel {
        let quickActions = MediaQuickActions(
            supportsFavorites: true,
            setPlayed: { _, _ in },
            setFavorite: { _, _ in },
            management: MediaQuickActions.Management(
                canManageLibrary: false,
                canDelete: true,
                supportsAnalyze: false,
                refreshMetadata: { _ in },
                analyze: { _ in },
                deletionImpact: { _ in
                    if let impactError {
                        throw impactError
                    }
                    return .files(count: 1, totalSize: 4_200_000_000)
                },
                delete: { item in
                    if let deletionError {
                        throw deletionError
                    }
                    calls.deleted.append(item.id)
                },
            ),
            approver: approver,
        )
        return MediaDeletionViewModel(item: item, quickActions: quickActions)
    }

    private let item = MediaItem.make(id: "item", server: ServerIdentity(provider: .plex, id: "server"))

    /// An approver and its approval of deleting `item`.
    private func approved() -> (approver: ParentPINApprover, approval: ParentPINApproval) {
        let approver = ParentPINTestSupport.makeApprover().approver
        let approval = ParentPINTestSupport.approval(
            from: approver,
            for: .deleteMedia,
            targetID: DestructiveManageAction.target(for: item),
        )
        return (approver, approval)
    }

    @Test func `deletion is offered once the impact is known, then deletes the item with the parent PIN`() async {
        let calls = Calls()
        let (approver, approval) = approved()
        let viewModel = makeViewModel(calls: calls, approver: approver)
        #expect(!viewModel.canDelete)

        await viewModel.load()
        #expect(viewModel.state == .ready(.files(count: 1, totalSize: 4_200_000_000)))
        #expect(viewModel.canDelete)
        #expect(viewModel.pinApprover === approver)

        await viewModel.delete(approval: approval)
        #expect(viewModel.state == .deleted)
        #expect(calls.deleted == ["item"])
    }

    @Test func `deletion without the parent PIN keeps the confirmation and deletes nothing`() async {
        let calls = Calls()
        let (approver, _) = approved()
        let viewModel = makeViewModel(calls: calls, approver: approver)

        await viewModel.load()
        await viewModel.delete(approval: nil)

        #expect(viewModel.state == .ready(.files(count: 1, totalSize: 4_200_000_000)))
        #expect(calls.deleted.isEmpty)
    }

    @Test func `an item the server refuses to delete cannot be confirmed`() async {
        let viewModel = makeViewModel(impactError: JellyfinAPIError.permissionDenied)

        await viewModel.load()

        #expect(viewModel.state == .failed(message: String(localized: "media.manage.delete.error.forbidden")))
        #expect(!viewModel.canDelete)
    }

    @Test func `a failed deletion shows the server refusal`() async {
        let (approver, approval) = approved()
        let viewModel = makeViewModel(deletionError: PlexAPIError.requestFailed(statusCode: 403), approver: approver)

        await viewModel.load()
        await viewModel.delete(approval: approval)

        #expect(viewModel.state == .failed(message: String(localized: "media.manage.delete.error.plexDisabled")))
    }
}
