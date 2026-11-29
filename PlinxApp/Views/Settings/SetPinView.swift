import SwiftUI
import PlinxUI

/// Lets the parent set (or clear) a 4-6 digit numeric PIN that will replace
/// the math-equation gate when the settings are opened.
struct SetPinView: View {
    @Environment(ParentalAccessCoordinator.self) private var parentalAccessCoordinator

    @State private var flow = SetPinFlow(hasPIN: false)

    var body: some View {
        PlinxSettingsPage(
            Text("settings.parentalPIN.navigationTitle", tableName: "Plinx"),
            identifier: "settings.parentalPIN.screen"
        ) {
            if parentalAccessCoordinator.hasPIN {
                // MARK: Current PIN status
                Section {
                    Label {
                        Text("settings.parentalPIN.isSet", tableName: "Plinx")
                    } icon: {
                        Image(systemName: "checkmark.shield.fill")
                    }
                        .foregroundStyle(.success)
                    Button(role: .destructive) {
                        flow.removePIN(using: parentalAccessCoordinator)
                    } label: {
                        Label {
                            Text("settings.parentalPIN.remove", tableName: "Plinx")
                        } icon: {
                            Image(systemName: "xmark.shield")
                        }
                    }
                    #if os(tvOS)
                    .plinxSettingsListButton()
                    #endif
                } header: {
                    Text("settings.parentalPIN.current", tableName: "Plinx")
                }
            }

            // MARK: Set new PIN
            Section {
                VStack(alignment: .leading, spacing: 10) {
                    // System text styles: no type role has their Apple TV size, and settings keep their values.
                    Text(stepTitle)
                        .font(.subheadline)
                        .foregroundStyle(.textSecondary)

                    HStack {
                        Group {
                        #if os(tvOS)
                        PlinxTVTextEntry(
                            text: activeEntryBinding,
                            placeholder: String(
                                localized: "settings.parentalPIN.digits",
                                table: "Plinx"
                            ),
                            isSecure: true,
                            keyboardType: .numberPad,
                            showsSurface: true
                        )
                        .plinxSettingsTextEntry()
                        #else
                        SecureField(
                            String(localized: "settings.parentalPIN.digits", table: "Plinx"),
                            text: activeEntryBinding
                        )
                            .keyboardType(.numberPad)
                            .font(.title2.monospacedDigit())
                        #endif
                        }
                    }

                    if let failure = flow.failure {
                        Text(failure.message)
                            .font(.caption)
                            .foregroundStyle(.destructive)
                            .accessibilityIdentifier("settings.parentalPIN.error")
                    }

                    Button {
                        flow.next(using: parentalAccessCoordinator)
                    } label: {
                        Text(
                            flow.step == .confirm
                                ? String(localized: "settings.parentalPIN.save", table: "Plinx")
                                : String(localized: "common.actions.next", table: "Plinx")
                        )
                            .frame(maxWidth: .infinity)
                    }
                    #if os(tvOS)
                    .buttonStyle(PlinxSettingsActionButtonStyle())
                    .focusEffectDisabled()
                    #else
                    .buttonStyle(.plinx(.primary))
                    #endif
                    .disabled(flow.activeEntry.count < 4)
                }
                .padding(.vertical, 4)
            } header: {
                Text(
                    parentalAccessCoordinator.hasPIN
                        ? String(localized: "settings.parentalPIN.change", table: "Plinx")
                        : String(localized: "settings.parentalPIN.set", table: "Plinx")
                )
            } footer: {
                Text("settings.parentalPIN.footer", tableName: "Plinx")
                    .font(.caption)
            }
        }
        .onAppear {
            flow = SetPinFlow(hasPIN: parentalAccessCoordinator.hasPIN)
        }
    }

    private var activeEntryBinding: Binding<String> {
        Binding(get: { flow.activeEntry }, set: { flow.updateActiveEntry($0) })
    }

    private var stepTitle: String {
        switch flow.step {
        case .verifyCurrent:
            return String(localized: "settings.parentalPIN.enterCurrent", table: "Plinx")
        case .enter:
            return String(localized: "settings.parentalPIN.enterNew", table: "Plinx")
        case .confirm:
            return String(localized: "settings.parentalPIN.confirmNew", table: "Plinx")
        }
    }
}

/// The steps of Set PIN, kept apart from the view so its PIN checks can be tested.
///
/// Changing a PIN checks the current one at the first step, with `ParentalAccessCoordinator.verifyPIN(_:)`: a wrong
/// PIN is refused there and counts toward the gate's shared lockout, and the check never unlocks the gate. A failed
/// save says the PIN was not changed and keeps the new PIN, so the parent can save again.
struct SetPinFlow: Equatable {
    enum Step: Equatable { case verifyCurrent, enter, confirm }

    enum Failure: Equatable {
        case currentRequired
        case incorrectCurrent(remainingAttempts: Int)
        case lockedOut
        case unavailable
        case invalidFormat
        case mismatch
        case notChanged
        case notRemoved

        var message: String {
            switch self {
            case .currentRequired:
                String(localized: "settings.parentalPIN.error.currentRequired", table: "Plinx")
            case let .incorrectCurrent(remainingAttempts):
                String(
                    format: String(localized: "settings.parentalPIN.error.incorrectCurrent", table: "Plinx"),
                    remainingAttempts
                )
            case .lockedOut:
                String(localized: "parental.gate.pin.lockedOut", table: "Plinx")
            case .unavailable:
                String(localized: "settings.parentalPIN.error.unavailable", table: "Plinx")
            case .invalidFormat:
                String(localized: "settings.parentalPIN.error.invalidFormat", table: "Plinx")
            case .mismatch:
                String(localized: "settings.parentalPIN.error.mismatch", table: "Plinx")
            case .notChanged:
                String(localized: "settings.parentalPIN.error.notChanged", table: "Plinx")
            case .notRemoved:
                String(localized: "settings.parentalPIN.error.notRemoved", table: "Plinx")
            }
        }
    }

    private(set) var step: Step
    private(set) var currentEntry = ""
    private(set) var firstEntry = ""
    private(set) var secondEntry = ""
    private(set) var failure: Failure?

    init(hasPIN: Bool) {
        step = hasPIN ? .verifyCurrent : .enter
    }

    /// The entry of the current step.
    var activeEntry: String {
        switch step {
        case .verifyCurrent: currentEntry
        case .enter: firstEntry
        case .confirm: secondEntry
        }
    }

    /// Keeps the first six digits of what was typed. Typing clears the last error; the flow clearing an entry does not.
    mutating func updateActiveEntry(_ value: String) {
        let digits = String(value.filter(\.isNumber).prefix(6))
        if !digits.isEmpty {
            failure = nil
        }
        switch step {
        case .verifyCurrent: currentEntry = digits
        case .enter: firstEntry = digits
        case .confirm: secondEntry = digits
        }
    }

    @MainActor
    mutating func next(using access: ParentalAccessCoordinator) {
        switch step {
        case .verifyCurrent:
            verifyCurrent(using: access)
        case .enter:
            guard ParentalAccessCoordinator.isValidPIN(firstEntry) else {
                failure = .invalidFormat
                return
            }
            step = .confirm
            secondEntry = ""
            failure = nil
        case .confirm:
            guard secondEntry == firstEntry else {
                failure = .mismatch
                secondEntry = ""
                return
            }
            save(using: access)
        }
    }

    @MainActor
    mutating func removePIN(using access: ParentalAccessCoordinator) {
        guard currentEntry.count >= 4 else {
            step = .verifyCurrent
            failure = .currentRequired
            return
        }
        switch access.removePIN(currentPIN: currentEntry) {
        case .success:
            self = SetPinFlow(hasPIN: false)
        case .incorrectCurrentPIN:
            restartAtCurrent(with: .notRemoved)
        case .lockedOut:
            restartAtCurrent(with: .lockedOut)
        case .invalidFormat, .storageFailure:
            failure = .notRemoved
        }
    }

    @MainActor
    private mutating func verifyCurrent(using access: ParentalAccessCoordinator) {
        guard currentEntry.count >= 4 else {
            failure = .currentRequired
            return
        }
        switch access.verifyPIN(currentEntry) {
        case .allowed:
            step = .enter
            firstEntry = ""
            failure = nil
        case let .denied(remainingAttempts):
            currentEntry = ""
            failure = .incorrectCurrent(remainingAttempts: remainingAttempts)
        case .lockedOut:
            currentEntry = ""
            failure = .lockedOut
        case .unavailable:
            currentEntry = ""
            failure = .unavailable
        }
    }

    @MainActor
    private mutating func save(using access: ParentalAccessCoordinator) {
        let hadPIN = access.hasPIN
        switch access.setPIN(firstEntry, currentPIN: hadPIN ? currentEntry : nil) {
        case .success:
            self = SetPinFlow(hasPIN: true)
        case .incorrectCurrentPIN:
            // The PIN changed since the first step (another screen). Start over from the current PIN.
            restartAtCurrent(with: .notChanged)
        case .lockedOut:
            restartAtCurrent(with: .lockedOut)
        case .invalidFormat:
            step = .enter
            firstEntry = ""
            secondEntry = ""
            failure = .invalidFormat
        case .storageFailure:
            // Keep both entries so Save can be tried again; the old PIN still works.
            failure = .notChanged
        }
    }

    private mutating func restartAtCurrent(with failure: Failure) {
        step = .verifyCurrent
        currentEntry = ""
        firstEntry = ""
        secondEntry = ""
        self.failure = failure
    }
}
