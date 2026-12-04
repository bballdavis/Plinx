import PlinxUI
import SwiftUI
import UIKit

/// Asks for the parent PIN after a destructive Manage action was confirmed (settings structure, "The fresh-PIN
/// rule"). Built from the parental gate's PIN entry: the number pad on iPhone and iPad, the digit pad on Apple TV.
/// It never offers the math challenge. Wrong PINs count toward the gate's shared lockout, and the prompt shows the
/// remaining attempts and the lockout. With no PIN set it only explains how to get one.
struct ParentPINConfirmationView: View {
    @Environment(\.dismiss) private var dismiss
    let approver: ParentPINApprover?
    let action: DestructiveManageAction
    let targetID: String
    /// The title or library the action applies to.
    let subject: String
    /// Set when the prompt is shown inside another modal; nil when it is presented on its own, which dismisses it on
    /// cancel and once approved.
    var onCancel: (() -> Void)?
    let onApproved: (ParentPINApproval) -> Void

    @State private var pin = ""
    @State private var message: String?

    var body: some View {
        TaskModalNavigationView {
            content
                .taskModalTitle(verbatim: String(localized: "manage.pin.title", table: "Plinx"))
                .taskModalActions {
                    #if !os(tvOS)
                    Button(role: .destructive, action: submit) {
                        Text("manage.pin.confirm", tableName: "Plinx")
                    }
                    .disabled(!canSubmit)
                    .accessibilityIdentifier("managePIN.confirm")
                    #endif
                } actions: {
                    // On Apple TV the digit pad's own Confirm key submits; the bar keeps Cancel alone, so the dialog
                    // never shows two Confirm buttons.
                    Button("common.actions.cancel", action: cancel)
                        .accessibilityIdentifier("managePIN.cancel")
                }
        }
        #if os(iOS)
        .presentationDetents([.medium, .large])
        #endif
        .accessibilityIdentifier("managePIN.screen")
    }

    private var content: some View {
        ScrollView {
            VStack(spacing: 20) {
                Text(prompt)
                    .font(.bodyText)
                    .foregroundStyle(.textPrimary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("managePIN.prompt")

                if isPINSet {
                    entry
                    if let message {
                        Text(verbatim: message)
                            .font(.facts)
                            .foregroundStyle(.destructive)
                            .multilineTextAlignment(.center)
                            .accessibilityIdentifier("managePIN.message")
                    }
                } else {
                    Label {
                        Text("manage.pin.needed", tableName: "Plinx")
                    } icon: {
                        Image(systemName: "key.fill")
                    }
                    .font(.bodyText)
                    .foregroundStyle(.textSecondary)
                    .accessibilityIdentifier("managePIN.needed")
                }
            }
            .frame(maxWidth: .infinity)
            .padding(24)
        }
    }

    @ViewBuilder
    private var entry: some View {
        #if os(tvOS)
        TvParentalNumberPad(
            text: $pin,
            isSecure: true,
            maximumDigits: 6,
            accessibilityLabel: NSLocalizedString("parental.gate.pin.accessibilityLabel", tableName: "Plinx", comment: ""),
            onRequestShellNavigationFocus: {},
            contentFocusRequest: 0,
            identifierPrefix: "managePIN",
            submitTitle: Text("manage.pin.confirm", tableName: "Plinx"),
            surface: .darkPanel,
            onSubmit: submit
        )
        #else
        NumberPadEntryField(
            text: $pin,
            placeholder: "",
            isSecure: true,
            maximumDigits: 6,
            accessibilityLabel: NSLocalizedString("parental.gate.pin.accessibilityLabel", tableName: "Plinx", comment: ""),
            identifier: "managePIN.numberEntry",
            focusesOnAppear: true,
            onSubmit: submit
        )
        .frame(width: 140, height: 44)
        .frame(maxWidth: .infinity, minHeight: 72)
        #endif
    }

    private var isPINSet: Bool {
        approver?.isPINSet == true
    }

    private var canSubmit: Bool {
        isPINSet && ParentalAccessCoordinator.isValidPIN(pin)
    }

    private var prompt: String {
        switch action {
        case .deleteMedia:
            String(localized: "manage.pin.prompt.deleteMedia \(subject)", table: "Plinx")
        case .unmatch:
            String(localized: "manage.pin.prompt.unmatch \(subject)", table: "Plinx")
        case .emptyTrash:
            String(localized: "manage.pin.prompt.emptyTrash \(subject)", table: "Plinx")
        }
    }

    private func submit() {
        guard canSubmit, let approver else { return }
        let result = approver.approve(action, targetID: targetID, pin: pin)
        pin = ""
        switch result {
        case let .approved(approval):
            message = nil
            if onCancel == nil {
                dismiss()
            }
            onApproved(approval)
            return
        case let .denied(remainingAttempts):
            message = String(localized: "manage.pin.wrong \(remainingAttempts)", table: "Plinx")
        case .lockedOut:
            message = NSLocalizedString("parental.gate.pin.lockedOut", tableName: "Plinx", comment: "")
        case .noPIN:
            message = String(localized: "manage.pin.needed", table: "Plinx")
        case .unavailable:
            message = String(localized: "manage.pin.unavailable", table: "Plinx")
        }
        UIAccessibility.post(notification: .announcement, argument: message)
    }

    private func cancel() {
        if let onCancel {
            onCancel()
        } else {
            dismiss()
        }
    }
}
