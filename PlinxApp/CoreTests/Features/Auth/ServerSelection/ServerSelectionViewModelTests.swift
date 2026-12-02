import Foundation
@testable import Plinx
import Testing

/// The server step must never end the setup on a page with nowhere to go: an account with no server is told what
/// Plinx needs (and, at first launch, offered the sample library), and a failed request is reported as one.
@MainActor
struct ServerSelectionViewModelTests {
    private struct PlexUnavailable: Error {}

    @Test func `an account without servers is told so and offered the sample library`() async {
        let model = ServerSelectionViewModel(
            loadServers: { [] },
            onContinue: { _ in },
            exploreSampleLibrary: { true },
        )

        await model.load()

        #expect(model.emptyReason == .noServers)
        #expect(model.offersSampleLibrary)
    }

    @Test func `the sample library is not offered without a way to start it`() async {
        let model = ServerSelectionViewModel(loadServers: { [] }, onContinue: { _ in })

        await model.load()

        #expect(model.emptyReason == .noServers)
        #expect(!model.offersSampleLibrary)
    }

    @Test func `a failed request is not reported as an account without servers`() async {
        let model = ServerSelectionViewModel(
            loadServers: { throw URLError(.notConnectedToInternet) },
            onContinue: { _ in },
            exploreSampleLibrary: { true },
        )

        await model.load()

        #expect(model.emptyReason == .loadFailed)
        #expect(!model.offersSampleLibrary)
    }

    @Test func `nothing is reported before the first answer`() {
        let model = ServerSelectionViewModel(loadServers: { [] }, onContinue: { _ in }, exploreSampleLibrary: { true })

        #expect(model.emptyReason == nil)
        #expect(!model.offersSampleLibrary)
    }

    @Test func `a request cancelled underneath offers a retry instead of waiting forever`() async {
        let model = ServerSelectionViewModel(
            loadServers: { throw URLError(.cancelled) },
            onContinue: { _ in },
            exploreSampleLibrary: { true },
        )

        await model.load()

        #expect(model.emptyReason == .loadFailed)
    }

    @Test func `a sample library that cannot start says so`() async {
        let model = ServerSelectionViewModel(
            loadServers: { [] },
            onContinue: { _ in },
            exploreSampleLibrary: { false },
        )
        await model.load()

        await model.startSampleLibrary()

        #expect(model.sampleLibraryFailed)
        #expect(!model.isStartingSampleLibrary)
    }
}
