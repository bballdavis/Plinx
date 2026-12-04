import Observation
import SwiftUI

// Restored from upstream Strimr (`32d0881:PlinxApp/Core/Features/Library/LibraryManageMenu.swift`) for the parent
// Manage area (settings structure, implementation step 5). Plinx changes: Empty Trash asks for the fresh parent PIN
// after its confirmation, and the library actions are rows of a Manage page rather than a library menu, so the
// upstream menu entry and its tvOS dialog are not restored.

/// Runs the Manage actions of a library. Each one covers the whole library and can take long, so it is confirmed
/// first, and a success only means the server accepted it. Empty Trash then asks for the parent PIN.
@MainActor
@Observable
final class LibraryManageController {
    struct Request: Identifiable {
        let id = UUID()
        let action: LibraryManageAction
        let library: Library
    }

    private(set) var isPerforming = false
    var confirmation: Request?
    /// A confirmed Empty Trash waiting for the parent PIN.
    var pinRequest: Request?
    var toast: Toast?

    func request(_ action: LibraryManageAction, on library: Library) {
        confirmation = Request(action: action, library: library)
    }

    /// The confirmation was accepted: an action that needs a fresh parent PIN asks for it next (decision 6A,
    /// confirm then PIN); the others run.
    func confirm(_ request: Request, actions: LibraryManageActions) {
        confirmation = nil
        if LibraryManageActions.destructiveAction(for: request.action) != nil {
            pinRequest = request
        } else {
            perform(request, actions: actions, approval: nil)
        }
    }

    func perform(_ request: Request, actions: LibraryManageActions, approval: ParentPINApproval?) {
        guard !isPerforming else { return }
        isPerforming = true
        Task {
            let outcome = await actions.perform(request.action, on: request.library, approval: approval)
            isPerforming = false
            switch outcome {
            case .succeeded:
                toast = Toast(
                    style: .success,
                    title: request.action.startedTitle,
                    message: request.action.startedMessage,
                )
            case let .failed(message):
                toast = Toast(style: .failure, title: request.action.failureTitle, message: message)
            case .cancelled:
                break
            }
        }
    }
}

/// The actions of a library as rows, each asking for confirmation. Empty Trash is disabled while no parent PIN is
/// set, since it could never run.
struct LibraryManageMenuItems: View {
    let library: Library
    let actions: LibraryManageActions
    let controller: LibraryManageController

    var body: some View {
        ForEach(actions.actions(for: library), id: \.self) { action in
            Button(role: action == .emptyTrash ? .destructive : nil) {
                controller.request(action, on: library)
            } label: {
                PlinxSettingsRowLabel(
                    Text(verbatim: action.title),
                    systemImage: action.systemImage,
                    value: needsPIN(action) ? Text("manage.pin.badge", tableName: "Plinx") : nil,
                )
            }
            .plinxSettingsRowButton(focusID: Self.focusID(for: action))
            .disabled(controller.isPerforming || isUnavailable(action))
            .accessibilityIdentifier("manage.library.action.\(action)")
        }
    }

    /// The settings focus identity of an action's row.
    static func focusID(for action: LibraryManageAction) -> String {
        "manage.library.action.\(action)"
    }

    private func needsPIN(_ action: LibraryManageAction) -> Bool {
        LibraryManageActions.destructiveAction(for: action) != nil
    }

    private func isUnavailable(_ action: LibraryManageAction) -> Bool {
        needsPIN(action) && actions.pinApprover?.isPINSet != true
    }
}

extension View {
    /// The confirmation, the parent PIN prompt and the result toasts of `controller`'s library actions.
    func libraryManagePresentation(
        _ controller: LibraryManageController,
        actions: LibraryManageActions,
    ) -> some View {
        modifier(LibraryManagePresentation(controller: controller, actions: actions))
    }
}

private struct LibraryManagePresentation: ViewModifier {
    @Bindable var controller: LibraryManageController
    let actions: LibraryManageActions
    #if os(tvOS)
        @Environment(\.settingsFocusBinding) private var settingsFocus
        @Environment(\.settingsFocusContext) private var settingsFocusContext
        /// The row whose action asked for the PIN, focused again when the PIN prompt closes.
        @State private var pinActionRowID: String?
    #endif

    func body(content: Content) -> some View {
        content
            .alert(
                controller.confirmation?.action.title ?? "",
                isPresented: Binding(
                    get: { controller.confirmation != nil },
                    set: {
                        if !$0 {
                            controller.confirmation = nil
                        }
                    },
                ),
                presenting: controller.confirmation,
            ) { request in
                Button(
                    request.action.title,
                    role: request.action == .emptyTrash ? .destructive : nil,
                ) {
                    controller.confirm(request, actions: actions)
                }
                Button("common.actions.cancel", role: .cancel) {}
            } message: { request in
                Text(verbatim: request.action.confirmationMessage(for: request.library))
            }
            .taskPresentation(item: $controller.pinRequest, style: .dialog, onDismiss: restoreRowFocus) { request in
                if let destructive = LibraryManageActions.destructiveAction(for: request.action) {
                    ParentPINConfirmationView(
                        approver: actions.pinApprover,
                        action: destructive,
                        targetID: DestructiveManageAction.target(for: request.library),
                        subject: request.library.title,
                    ) { approval in
                        controller.perform(request, actions: actions, approval: approval)
                    }
                }
            }
            .toast($controller.toast)
            #if os(tvOS)
            .onChange(of: controller.pinRequest?.id) { _, _ in
                if let request = controller.pinRequest {
                    pinActionRowID = LibraryManageMenuItems.focusID(for: request.action)
                }
            }
            #endif
    }

    /// Menu or Cancel on the PIN pad, or a finished action: focus returns to the action's row, not to wherever the
    /// focus engine lands when the full-screen prompt goes (the Settings sidebar).
    private func restoreRowFocus() {
        #if os(tvOS)
            guard let settingsFocus, let pageID = settingsFocusContext?.pageID, let rowID = pinActionRowID else { return }
            pinActionRowID = nil
            Task { @MainActor in
                await Task.yield()
                settingsFocus.wrappedValue = .control(pageID: pageID, id: rowID)
            }
        #endif
    }
}
