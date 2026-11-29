import SwiftUI
import UIKit
import PlinxCore
import PlinxUI

struct ParentalGateView: View {
    @Environment(ParentalAccessCoordinator.self) private var parentalAccessCoordinator

    // Math gate state
    @State private var challenge: MathGate.Challenge
    @State private var answerText = ""
    private var mathGate = MathGate()

    // PIN gate state
    @State private var pinEntry = ""
    @State private var pinError = false
    @State private var lockoutMessage: String?

    var onAllowed: () -> Void
    var onRequestShellNavigationFocus: () -> Void
    var contentFocusRequest: Int

    init(
        onAllowed: @escaping () -> Void,
        onRequestShellNavigationFocus: @escaping () -> Void = {},
        contentFocusRequest: Int = 0
    ) {
        var rng = SystemRandomNumberGenerator()
        _challenge = State(initialValue: mathGate.makeChallenge(rng: &rng))
        self.onAllowed = onAllowed
        self.onRequestShellNavigationFocus = onRequestShellNavigationFocus
        self.contentFocusRequest = contentFocusRequest
    }

    private var usePIN: Bool { parentalAccessCoordinator.hasPIN }
    private let entryFieldSize = CGSize(width: 100, height: 44)
    private let entryFieldSlotHeight: CGFloat = 72

    var body: some View {
        VStack(spacing: 24) {
            PlinxBrandLogoView(
                asset: parentalGateLogoAsset,
                accessibilityIdentifier: "parentalGate.logo",
                maxWidth: 176
            )
            .frame(height: 200)

            if usePIN {
                pinChallengeView
            } else {
                mathChallengeView
            }
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            PlinxBrand.gradient
                .ignoresSafeArea()
        }
    }

    private var parentalGateLogoAsset: PlinxBrandAsset {
        #if os(tvOS)
        .stackedOnLight
        #else
        .stackedOnGradient
        #endif
    }

    // MARK: - PIN gate

    private var pinChallengeView: some View {
        VStack(spacing: 20) {
            Text("parental.gate.pin.title", tableName: "Plinx")
                .font(.title2.bold())
                .foregroundStyle(PlinxBrand.shell)
                .accessibilityIdentifier("parentalGate.title")
                .plinxDesignSemantic(PlinxBrandingSemantics.parentalGateTitleColorValue)

            Group {
                #if os(tvOS)
                TvParentalNumberPad(
                    text: $pinEntry,
                    isSecure: true,
                    maximumDigits: 6,
                    accessibilityLabel: NSLocalizedString(
                        "parental.gate.pin.accessibilityLabel",
                        tableName: "Plinx",
                        comment: ""
                    ),
                    onRequestShellNavigationFocus: onRequestShellNavigationFocus,
                    contentFocusRequest: contentFocusRequest,
                    onSubmit: submitPin
                )
                #else
                NumberPadEntryField(
                    text: $pinEntry,
                    placeholder: "",
                    isSecure: true,
                    maximumDigits: 6,
                    accessibilityLabel: NSLocalizedString(
                        "parental.gate.pin.accessibilityLabel",
                        tableName: "Plinx",
                        comment: ""
                    ),
                    onSubmit: submitPin
                )
                .frame(width: entryFieldSize.width, height: entryFieldSize.height)
                .frame(maxWidth: .infinity, minHeight: entryFieldSlotHeight, maxHeight: entryFieldSlotHeight, alignment: .center)
                #endif
            }
            .onChange(of: pinEntry) { _, _ in
                if !pinEntry.isEmpty {
                    pinError = false
                }
            }

            if pinError {
                ParentalGateMessage(text: Text("parental.gate.pin.wrong", tableName: "Plinx"))
            } else if let lockoutMessage {
                ParentalGateMessage(text: Text(lockoutMessage))
            }

            #if !os(tvOS)
            unlockButton(action: submitPin)
            #endif
        }
    }

    // MARK: - Math gate

    private var mathChallengeView: some View {
        VStack(spacing: 20) {
            Text("parental.gate.title", tableName: "Plinx")
                .font(.title2.bold())
                .foregroundStyle(PlinxBrand.shell)
                .accessibilityIdentifier("parentalGate.title")
                .plinxDesignSemantic(PlinxBrandingSemantics.parentalGateTitleColorValue)

            Text(challenge.prompt)
                .font(.system(size: 48, weight: .black, design: .rounded))
                .foregroundStyle(PlinxBrand.shell)
                .accessibilityIdentifier("parentalGate.challenge")

            #if os(tvOS)
            TvParentalNumberPad(
                text: $answerText,
                isSecure: false,
                maximumDigits: 4,
                accessibilityLabel: NSLocalizedString(
                    "parental.gate.answer.accessibilityLabel",
                    tableName: "Plinx",
                    comment: ""
                ),
                onRequestShellNavigationFocus: onRequestShellNavigationFocus,
                contentFocusRequest: contentFocusRequest,
                onSubmit: submitMathAnswer
            )
            #else
            NumberPadEntryField(
                text: $answerText,
                placeholder: NSLocalizedString("parental.gate.placeholder", tableName: "Plinx", comment: ""),
                accessibilityLabel: NSLocalizedString(
                    "parental.gate.answer.accessibilityLabel",
                    tableName: "Plinx",
                    comment: ""
                ),
                onSubmit: submitMathAnswer
            )
                .frame(width: entryFieldSize.width, height: entryFieldSize.height)
                .frame(maxWidth: .infinity, minHeight: entryFieldSlotHeight, maxHeight: entryFieldSlotHeight, alignment: .center)
            #endif

            #if !os(tvOS)
            unlockButton(action: submitMathAnswer)
            #endif
        }
    }

    private func unlockButton(action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text("parental.gate.unlock", tableName: "Plinx")
        }
        .buttonStyle(.plinx(.brand, width: .fit))
        .accessibilityIdentifier("parentalGate.unlock")
        .plinxDesignSemantic(PlinxBrandingSemantics.parentalGateUnlockStyleValue)
    }
}

extension ParentalGateView {
    private func submitPin() {
        pinError = false
        lockoutMessage = nil
        switch parentalAccessCoordinator.unlock(withPIN: pinEntry) {
        case .allowed:
            onAllowed()
        case .denied:
            pinError = true
            pinEntry = ""
            UIAccessibility.post(
                notification: .announcement,
                argument: NSLocalizedString("parental.gate.pin.wrong", tableName: "Plinx", comment: "")
            )
        case .lockedOut:
            pinEntry = ""
            lockoutMessage = NSLocalizedString(
                "parental.gate.pin.lockedOut",
                tableName: "Plinx",
                comment: ""
            )
            UIAccessibility.post(notification: .announcement, argument: lockoutMessage)
        case .unavailable:
            pinEntry = ""
        }
    }

    private func submitMathAnswer() {
        if let answer = Int(answerText), mathGate.validate(answer: answer, for: challenge) {
            if parentalAccessCoordinator.unlockWithMathChallenge() == .allowed {
                onAllowed()
            }
        } else {
            var rng = SystemRandomNumberGenerator()
            challenge = mathGate.makeChallenge(rng: &rng)
            answerText = ""
        }
    }
}

/// The gate's wrong-PIN and lockout message. The gate's background is the bright lime-to-teal brand gradient, so the
/// message is primary text on a dark capsule (at least 4.5:1 over either end, `BrandingAssetsTests`), not red text.
struct ParentalGateMessage: View {
    static let textColor: Color = .textPrimary
    static let capsuleColor: Color = .badgeBackground

    let text: Text

    var body: some View {
        Label {
            text
        } icon: {
            Image(systemName: "exclamationmark.circle.fill")
                .accessibilityHidden(true)
        }
        .font(.caption.weight(.semibold))
        .foregroundStyle(Self.textColor)
        .multilineTextAlignment(.center)
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(Self.capsuleColor, in: Capsule())
    }
}

#if os(tvOS)
/// The Siri Remote digit pad of the parental gate, also used by `ParentPINConfirmationView`.
struct TvParentalNumberPad: View {
    private enum Key: Hashable {
        case digit(Int)
        case delete
        case unlock
    }

    @Binding var text: String
    let isSecure: Bool
    let maximumDigits: Int
    let accessibilityLabel: String
    let onRequestShellNavigationFocus: () -> Void
    let contentFocusRequest: Int
    /// Prefix of the keys' and entry's accessibility identifiers.
    var identifierPrefix = "parentalGate"
    /// Title of the key that submits the entry.
    var submitTitle = Text("parental.gate.unlock", tableName: "Plinx")
    /// What the pad sits on: the gate's bright brand gradient, or a dark Plinx panel such as a Manage dialog.
    var surface: Surface = .brandGradient
    let onSubmit: () -> Void

    enum Surface {
        /// Light keys and a dark Unlock key, on the parental gate's gradient.
        case brandGradient
        /// Dark keys with light digits and the Plinx focus ring, on a dark modal panel.
        case darkPanel
    }

    @FocusState private var focusedKey: Key?
    @State private var contentFocusGeneration = 0

    private let columns = Array(repeating: GridItem(.fixed(150), spacing: 14), count: 3)
    private let keys: [Key] = (1...9).map(Key.digit) + [.delete, .digit(0), .unlock]

    var body: some View {
        VStack(spacing: 18) {
            Text(displayText)
                .font(.system(size: 38, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(surface == .darkPanel ? Color.textPrimary : PlinxBrand.shell)
                .frame(width: 478, height: 68)
                .background(
                    surface == .darkPanel ? Color.surfaceSolid : Color.white.opacity(0.88),
                    in: RoundedRectangle(cornerRadius: 18, style: .continuous)
                )
                .accessibilityLabel(accessibilityLabel)
                .accessibilityValue(text.isEmpty ? "Empty" : text)
                .accessibilityIdentifier("\(identifierPrefix).numberEntry")

            LazyVGrid(columns: columns, spacing: 14) {
                ForEach(keys, id: \.self) { key in
                    keyButton(key)
                }
            }
        }
        .onAppear {
            focusedKey = .digit(1)
        }
        .onChange(of: contentFocusRequest) { _, _ in
            contentFocusGeneration &+= 1
            let generation = contentFocusGeneration
            focusedKey = nil
            Task { @MainActor in
                await Task.yield()
                guard generation == contentFocusGeneration else { return }
                focusedKey = .digit(1)
            }
        }
    }

    private var displayText: String {
        guard !text.isEmpty else { return "—" }
        return isSecure ? String(repeating: "●", count: text.count) : text
    }

    private func keyButton(_ key: Key) -> some View {
        Button {
            activate(key)
        } label: {
            Group {
                switch key {
                case let .digit(value):
                    Text(String(value))
                        .font(.system(size: 34, weight: .bold, design: .rounded))
                case .delete:
                    Image(systemName: "delete.left.fill")
                        .font(.system(size: 28, weight: .semibold))
                case .unlock:
                    submitTitle
                        .font(.system(size: 24, weight: .bold, design: .rounded))
                        .minimumScaleFactor(0.75)
                }
            }
            .frame(width: 150, height: 70)
        }
        .buttonStyle(TvParentalKeyStyle(isUnlock: key == .unlock, surface: surface))
        .focused($focusedKey, equals: key)
        .onMoveCommand { direction in
            guard direction == .up, isTopRow(key) else { return }
            contentFocusGeneration &+= 1
            onRequestShellNavigationFocus()
        }
        .accessibilityIdentifier(accessibilityIdentifier(for: key))
        .plinxDesignSemantic(
            key == .unlock ? PlinxBrandingSemantics.parentalGateTVUnlockStyleValue : ""
        )
    }

    private func activate(_ key: Key) {
        switch key {
        case let .digit(value):
            guard text.count < maximumDigits else { return }
            text.append(String(value))
        case .delete:
            guard !text.isEmpty else { return }
            text.removeLast()
        case .unlock:
            onSubmit()
        }
    }

    private func isTopRow(_ key: Key) -> Bool {
        switch key {
        case .digit(1), .digit(2), .digit(3):
            true
        default:
            false
        }
    }

    private func accessibilityIdentifier(for key: Key) -> String {
        switch key {
        case let .digit(value):
            return "\(identifierPrefix).key.\(value)"
        case .delete:
            return "\(identifierPrefix).delete"
        case .unlock:
            return "\(identifierPrefix).unlock"
        }
    }
}

private struct TvParentalKeyStyle: ButtonStyle {
    let isUnlock: Bool
    let surface: TvParentalNumberPad.Surface

    func makeBody(configuration: Configuration) -> some View {
        TvParentalKeyBody(configuration: configuration, isUnlock: isUnlock, surface: surface)
    }
}

private struct TvParentalKeyBody: View {
    let configuration: TvParentalKeyStyle.Configuration
    let isUnlock: Bool
    let surface: TvParentalNumberPad.Surface

    @Environment(\.isFocused) private var isFocused

    var body: some View {
        switch surface {
        case .brandGradient:
            brandGradientKey
        case .darkPanel:
            darkPanelKey
        }
    }

    /// A dark Plinx plate with a light label; the submit key carries the accent. Focus is the Plinx focus surface.
    private var darkPanelKey: some View {
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        return configuration.label
            .foregroundStyle(Color.textPrimary)
            .background {
                shape.fill(Color.surfaceSolid)
                if isUnlock {
                    shape.fill(Color.accentColor.opacity(0.24))
                }
            }
            .overlay {
                shape.strokeBorder(isUnlock ? Color.accentColor.opacity(0.6) : Color.strokeSubtle, lineWidth: 1)
            }
            .opacity(configuration.isPressed ? 0.85 : 1)
            .plinxFocusSurface(isSelected: false, isFocused: isFocused, style: .tvButton(cornerRadius: 18))
    }

    private var brandGradientKey: some View {
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)

        return configuration.label
            .foregroundStyle(isUnlock ? Color.white.opacity(0.96) : PlinxBrand.shell)
            .background(
                shape.fill(
                    isUnlock
                        ? PlinxBrand.shell
                        : Color.white.opacity(isFocused ? 0.98 : 0.78)
                )
            )
            .overlay {
                if isUnlock {
                    shape.stroke(
                        PlinxBrand.gradient,
                        lineWidth: isFocused ? 4 : 2
                    )
                    .opacity(isFocused ? 1 : 0.78)
                } else if isFocused {
                    shape.stroke(PlinxBrand.shell, lineWidth: 4)
                }
            }
            .shadow(
                color: isFocused
                    ? (isUnlock ? PlinxBrand.lime.opacity(0.42) : PlinxBrand.shell.opacity(0.32))
                    : .clear,
                radius: 14
            )
            .scaleEffect(isFocused ? 1.06 : 1)
            .animation(.easeOut(duration: 0.12), value: isFocused)
    }
}
#endif

/// The number-pad field of the parental gate on iPhone and iPad, also used by `ParentPINConfirmationView`.
struct NumberPadEntryField: UIViewRepresentable {
    @Binding var text: String
    let placeholder: String
    var isSecure: Bool = false
    var maximumDigits: Int? = nil
    var accessibilityLabel: String
    var identifier = "parentalGate.numberEntry"
    /// Shows the number pad as soon as the field appears.
    var focusesOnAppear = false
    var onSubmit: () -> Void = {}

    func makeCoordinator() -> Coordinator {
        Coordinator(text: $text, maximumDigits: maximumDigits, onSubmit: onSubmit)
    }

    func makeUIView(context: Context) -> UITextField {
        let textField = UITextField(frame: .zero)
        textField.delegate = context.coordinator
        textField.borderStyle = .roundedRect
        textField.backgroundColor = .white
        textField.textColor = .black
        textField.keyboardType = .numberPad
        textField.keyboardAppearance = .light
        textField.returnKeyType = .done
        textField.enablesReturnKeyAutomatically = false
        textField.font = .preferredFont(forTextStyle: .title2)
        textField.adjustsFontForContentSizeCategory = true
        textField.textAlignment = .center
        textField.placeholder = placeholder
        textField.isSecureTextEntry = isSecure
        textField.accessibilityLabel = accessibilityLabel
        textField.accessibilityIdentifier = identifier
        textField.addTarget(context.coordinator, action: #selector(Coordinator.textDidChange(_:)), for: .editingChanged)
        #if !os(tvOS)
        let toolbar = UIToolbar()
        toolbar.items = [
            UIBarButtonItem.flexibleSpace(),
            UIBarButtonItem(
                title: NSLocalizedString("common.actions.done", tableName: "Plinx", comment: ""),
                style: .done,
                target: context.coordinator,
                action: #selector(Coordinator.submit)
            )
        ]
        textField.inputAccessoryView = NumberPadAccessoryView(toolbar: toolbar)
        #endif
        if focusesOnAppear {
            DispatchQueue.main.async {
                textField.becomeFirstResponder()
            }
        }
        return textField
    }

    func updateUIView(_ uiView: UITextField, context: Context) {
        if uiView.text != text {
            uiView.text = text
        }
        uiView.placeholder = placeholder
        uiView.isSecureTextEntry = isSecure
        uiView.accessibilityLabel = accessibilityLabel
    }

    final class Coordinator: NSObject, UITextFieldDelegate {
        @Binding private var text: String
        private let maximumDigits: Int?
        private let onSubmit: () -> Void

        init(text: Binding<String>, maximumDigits: Int?, onSubmit: @escaping () -> Void) {
            _text = text
            self.maximumDigits = maximumDigits
            self.onSubmit = onSubmit
        }

        @objc func textDidChange(_ sender: UITextField) {
            let filtered = filteredText(from: sender.text ?? "")
            if sender.text != filtered {
                sender.text = filtered
            }
            text = filtered
        }

        func textField(
            _ textField: UITextField,
            shouldChangeCharactersIn range: NSRange,
            replacementString string: String
        ) -> Bool {
            let current = textField.text ?? ""
            guard let stringRange = Range(range, in: current) else { return false }
            let updated = current.replacingCharacters(in: stringRange, with: string)
            let filtered = filteredText(from: updated)

            if filtered != updated {
                textField.text = filtered
                text = filtered
                return false
            }

            return true
        }

        func textFieldShouldReturn(_ textField: UITextField) -> Bool {
            submit()
            return false
        }

        @objc func submit() {
            onSubmit()
        }

        private func filteredText(from source: String) -> String {
            let digitsOnly = source.filter { $0.isNumber }
            guard let maximumDigits else { return digitsOnly }
            return String(digitsOnly.prefix(maximumDigits))
        }
    }
}

#if !os(tvOS)
/// Leaves room for modern toolbar buttons and the home indicator, including
/// when a hardware keyboard hides the software number pad.
private final class NumberPadAccessoryView: UIInputView {
    init(toolbar: UIToolbar) {
        super.init(frame: CGRect(x: 0, y: 0, width: 0, height: 64), inputViewStyle: .keyboard)
        autoresizingMask = [.flexibleHeight]
        allowsSelfSizing = true
        toolbar.translatesAutoresizingMaskIntoConstraints = false
        addSubview(toolbar)
        NSLayoutConstraint.activate([
            toolbar.leadingAnchor.constraint(equalTo: safeAreaLayoutGuide.leadingAnchor),
            toolbar.trailingAnchor.constraint(equalTo: safeAreaLayoutGuide.trailingAnchor),
            toolbar.topAnchor.constraint(equalTo: topAnchor),
            toolbar.bottomAnchor.constraint(equalTo: safeAreaLayoutGuide.bottomAnchor),
            toolbar.heightAnchor.constraint(equalToConstant: 64),
        ])
    }

    required init?(coder: NSCoder) { nil }

    override var intrinsicContentSize: CGSize {
        CGSize(width: UIView.noIntrinsicMetric, height: 64 + safeAreaInsets.bottom)
    }

    override func safeAreaInsetsDidChange() {
        super.safeAreaInsetsDidChange()
        invalidateIntrinsicContentSize()
    }
}
#endif
