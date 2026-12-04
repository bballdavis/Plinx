import SwiftUI
import PlinxUI

extension PlaybackOffsetKind {
    var title: String {
        switch self {
        case .audio: String(localized: "player.settings.sync.audio")
        case .subtitles: String(localized: "player.settings.sync.subtitles")
        }
    }

    var systemImage: String {
        switch self {
        case .audio: "waveform"
        case .subtitles: "captions.bubble"
        }
    }

    /// The value shown next to the menu entry: "Off" at zero.
    func menuValue(milliseconds: Int) -> String {
        milliseconds == 0
            ? String(localized: "player.settings.sync.off")
            : PlaybackOffsetFormatter.string(milliseconds: milliseconds, kind: self)
    }

    func directionLabel(milliseconds: Int) -> String? {
        switch (self, milliseconds.signum()) {
        case (.audio, 1): String(localized: "player.settings.sync.audio.later")
        case (.audio, -1): String(localized: "player.settings.sync.audio.earlier")
        case (.subtitles, 1): String(localized: "player.settings.sync.subtitles.later")
        case (.subtitles, -1): String(localized: "player.settings.sync.subtitles.earlier")
        default: nil
        }
    }
}

extension PlaybackOffsetAvailability {
    var message: String? {
        switch self {
        case .available, .noSubtitleTrack: nil
        case .unavailableForStream: String(localized: "player.settings.sync.unavailable")
        case .burnedInSubtitles: String(localized: "player.settings.sync.subtitles.burnedIn")
        }
    }
}

/// An entry of the player menu that opens the sync bar.
struct PlaybackOffsetMenuItem: Hashable, Identifiable {
    let kind: PlaybackOffsetKind
    let milliseconds: Int
    let availability: PlaybackOffsetAvailability

    var id: PlaybackOffsetKind {
        kind
    }

    var value: String {
        kind.menuValue(milliseconds: milliseconds)
    }

    var isActive: Bool {
        milliseconds != 0
    }
}

extension PlayerController {
    func offsetMenuItem(_ kind: PlaybackOffsetKind, burnsSubtitles: Bool) -> PlaybackOffsetMenuItem {
        switch kind {
        case .audio:
            PlaybackOffsetMenuItem(
                kind: .audio,
                milliseconds: audioDelayMilliseconds,
                availability: audioDelayAvailability,
            )
        case .subtitles:
            PlaybackOffsetMenuItem(
                kind: .subtitles,
                milliseconds: subtitleDelayMilliseconds,
                availability: subtitleDelayAvailability(burnsSubtitles: burnsSubtitles),
            )
        }
    }

    func offsetMenuItems(burnsSubtitles: Bool) -> [PlaybackOffsetMenuItem] {
        [
            offsetMenuItem(.audio, burnsSubtitles: burnsSubtitles),
            offsetMenuItem(.subtitles, burnsSubtitles: burnsSubtitles),
        ]
    }
}

/// A dot on the control that leads to subtitle sync, while a subtitle offset is active.
struct PlaybackOffsetIndicator: View {
    var body: some View {
        Circle()
            .fill(Color.selectionAccent)
            .frame(width: 9, height: 9)
            .overlay(Circle().stroke(Color.black.opacity(0.4), lineWidth: 1))
            .accessibilityHidden(true)
    }
}

/// The sync bar wired to the player: audio writes the device-wide preference, subtitles stay in the session.
struct PlayerOffsetBar: View {
    @Environment(SettingsManager.self) private var settingsManager
    let controller: PlayerController
    let kind: PlaybackOffsetKind
    let burnsSubtitles: Bool
    let onDone: () -> Void

    var body: some View {
        PlaybackOffsetBar(
            kind: kind,
            milliseconds: milliseconds,
            isApplying: kind == .audio && controller.isApplyingAudioDelay,
            availability: availability,
            onStep: step(direction:coarse:),
            onReset: { setMilliseconds(0) },
            onDone: onDone,
        )
    }

    /// Top of the screen so the bar does not cover subtitles, unless subtitles are drawn at the top.
    static func alignment(for subtitlePosition: SubtitleVerticalPosition) -> Alignment {
        subtitlePosition == .top ? .bottom : .top
    }

    private var milliseconds: Int {
        switch kind {
        case .audio: controller.audioDelayMilliseconds
        case .subtitles: controller.subtitleDelayMilliseconds
        }
    }

    private var availability: PlaybackOffsetAvailability {
        switch kind {
        case .audio: controller.audioDelayAvailability
        case .subtitles: controller.subtitleDelayAvailability(burnsSubtitles: burnsSubtitles)
        }
    }

    private func step(direction: Int, coarse: Bool) {
        let stepped = kind.range.stepped(PlaybackOffset(milliseconds: milliseconds), by: direction, coarse: coarse)
        setMilliseconds(stepped.milliseconds)
    }

    private func setMilliseconds(_ value: Int) {
        switch kind {
        case .audio:
            controller.setAudioDelay(milliseconds: value)
            settingsManager.setAudioDelayMilliseconds(controller.audioDelayMilliseconds)
        case .subtitles:
            controller.setSubtitleDelay(milliseconds: value)
        }
    }
}

struct PlaybackOffsetBar: View {
    let kind: PlaybackOffsetKind
    let milliseconds: Int
    let isApplying: Bool
    let availability: PlaybackOffsetAvailability
    let onStep: (_ direction: Int, _ coarse: Bool) -> Void
    let onReset: () -> Void
    let onDone: () -> Void

    var body: some View {
        content
            .padding(.horizontal, horizontalPadding)
            .padding(.vertical, verticalPadding)
            .plinxGlass(.video, in: RoundedRectangle(cornerRadius: Radius.overlay, style: .continuous))
            .foregroundStyle(.textPrimary)
            .environment(\.colorScheme, .dark)
    }

    private var content: some View {
        #if os(tvOS)
            stackedRows
                .fixedSize()
        #else
            ViewThatFits(in: .horizontal) {
                singleRow
                stackedRows
            }
        #endif
    }

    private var singleRow: some View {
        HStack(spacing: spacing) {
            header
            stepper
            resetButton
            doneButton
        }
        .fixedSize(horizontal: true, vertical: false)
    }

    private var stackedRows: some View {
        VStack(spacing: rowSpacing) {
            HStack(spacing: spacing) {
                header
                Spacer(minLength: 0)
                resetButton
                doneButton
            }
            #if os(tvOS)
            // Up/down must reach the other row even when no control sits right above or below,
            // e.g. when the increase buttons are disabled at the maximum.
            .focusSection()
            #endif
            stepper
            #if os(tvOS)
                .focusSection()
            #endif
        }
    }

    private var header: some View {
        Label(kind.title, systemImage: kind.systemImage)
            .font(headerFont)
            .lineLimit(1)
    }

    private var stepper: some View {
        PlaybackOffsetStepper(
            kind: kind,
            milliseconds: milliseconds,
            caption: caption,
            isEnabled: availability.isAvailable,
            prefersInitialFocus: true,
            onStep: onStep,
        )
    }

    private var resetButton: some View {
        PlaybackOffsetResetButton(isEnabled: availability.isAvailable && milliseconds != 0, action: onReset)
    }

    private var doneButton: some View {
        PlayerBarDoneButton(action: onDone)
    }

    private var caption: String? {
        if let message = availability.message {
            return message
        }
        if isApplying {
            return String(localized: "player.settings.sync.applying")
        }
        return kind.directionLabel(milliseconds: milliseconds)
    }

    private var spacing: CGFloat {
        #if os(tvOS)
            32
        #else
            14
        #endif
    }

    private var rowSpacing: CGFloat {
        #if os(tvOS)
            20
        #else
            10
        #endif
    }

    private var headerFont: Font {
        #if os(tvOS)
            .callout.weight(.semibold)
        #else
            .headline
        #endif
    }

    private var horizontalPadding: CGFloat {
        #if os(tvOS)
            36
        #else
            16
        #endif
    }

    private var verticalPadding: CGFloat {
        #if os(tvOS)
            24
        #else
            10
        #endif
    }
}

/// Done of the sync and zoom bars over the video: the bar's one main action.
struct PlayerBarDoneButton: View {
    let action: () -> Void

    var body: some View {
        Button("common.actions.done", action: action)
            .buttonStyle(.plinx(.primary, width: .fit))
    }
}

/// `[−coarse] [−fine]  value  [+fine] [+coarse]`, shared by the player bar and the settings row, which
/// also puts the reset button at the end.
struct PlaybackOffsetStepper: View {
    let kind: PlaybackOffsetKind
    let milliseconds: Int
    var caption: String?
    var isEnabled = true
    var prefersInitialFocus = false
    let onStep: (_ direction: Int, _ coarse: Bool) -> Void
    var onReset: (() -> Void)?

    #if os(tvOS)
        @FocusState private var focusedControl: PlaybackOffsetControl?
    #endif

    var body: some View {
        HStack(spacing: spacing) {
            stepButton(.coarseDecrease)
            stepButton(.fineDecrease)
            valueView
            stepButton(.fineIncrease)
            stepButton(.coarseIncrease)
            if let onReset {
                resetButton(action: onReset)
            }
        }
        #if os(tvOS)
        .onAppear {
            guard prefersInitialFocus else { return }
            DispatchQueue.main.async { focusedControl = .fineIncrease }
        }
        #endif
    }

    private var offset: PlaybackOffset {
        PlaybackOffset(milliseconds: milliseconds)
    }

    private var formattedValue: String {
        PlaybackOffsetFormatter.string(milliseconds: milliseconds, kind: kind)
    }

    private var valueView: some View {
        VStack(spacing: 2) {
            Text(formattedValue)
                .font(valueFont)
                .monospacedDigit()
                .foregroundStyle(milliseconds == 0 ? Color.textSecondary : Color.textPrimary)
                .lineLimit(1)
                .fixedSize()
            // Kept in the layout when empty so the buttons do not jump.
            Text(caption ?? " ")
                .font(.caption)
                .foregroundStyle(.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        // Gives up width before the step buttons do on narrow rows, which must never truncate.
        .frame(minWidth: compactValueWidth, idealWidth: valueWidth)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(kind.title)
        .accessibilityValue(caption.map { "\(formattedValue), \($0)" } ?? formattedValue)
        .accessibilityAdjustableAction { direction in
            guard isEnabled else { return }
            switch direction {
            case .increment: onStep(1, false)
            case .decrement: onStep(-1, false)
            @unknown default: break
            }
        }
    }

    private func stepButton(_ control: PlaybackOffsetControl) -> some View {
        let stepMilliseconds = control.direction * kind.range.stepMilliseconds(coarse: control.isCoarse)
        let enabled = isEnabled && kind.range.canStep(offset, direction: control.direction)
        return PlaybackOffsetStepButton(
            title: PlaybackOffsetFormatter.stepLabel(milliseconds: stepMilliseconds, kind: kind),
            accessibilityLabel: kind.directionLabel(milliseconds: stepMilliseconds) ?? "",
            accessibilityValue: PlaybackOffsetFormatter.string(milliseconds: stepMilliseconds, kind: kind),
            isEnabled: enabled,
            action: { onStep(control.direction, control.isCoarse) },
        )
        #if os(tvOS)
        .focused($focusedControl, equals: control)
        #endif
    }

    private func resetButton(action: @escaping () -> Void) -> some View {
        PlaybackOffsetResetButton(isEnabled: isEnabled && milliseconds != 0, action: action)
        #if os(tvOS)
            .focused($focusedControl, equals: .reset)
        #endif
    }

    private var spacing: CGFloat {
        #if os(tvOS)
            20
        #else
            8
        #endif
    }

    private var valueWidth: CGFloat {
        #if os(tvOS)
            200
        #else
            96
        #endif
    }

    private var compactValueWidth: CGFloat {
        #if os(tvOS)
            200
        #else
            72
        #endif
    }

    private var valueFont: Font {
        #if os(tvOS)
            .title3.weight(.semibold)
        #else
            .headline
        #endif
    }
}

/// Resets an offset or the zoom. On Apple TV a compact secondary button; on iPhone and iPad a bare glyph, since it
/// also sits beside the title of the Settings audio offset row, whose layout this button must not change.
struct PlaybackOffsetResetButton: View {
    let isEnabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "arrow.counterclockwise")
            #if !os(tvOS)
                .font(.body.weight(.semibold))
                .foregroundStyle(.foreground)
                .frame(width: 36, height: 36)
            #endif
        }
        #if os(tvOS)
        .buttonStyle(.plinx(.secondary, width: .fit))
        .controlSize(.small)
        #else
        .buttonStyle(.plain)
        .opacity(isEnabled ? 1 : 0.35)
        #endif
        .disabled(!isEnabled)
        .accessibilityLabel(Text("player.settings.sync.reset"))
    }
}

enum PlaybackOffsetControl: String, Hashable {
    case coarseDecrease
    case fineDecrease
    case fineIncrease
    case coarseIncrease
    case reset

    var direction: Int {
        switch self {
        case .coarseDecrease, .fineDecrease: -1
        case .fineIncrease, .coarseIncrease: 1
        case .reset: 0
        }
    }

    var isCoarse: Bool {
        self == .coarseDecrease || self == .coarseIncrease
    }
}

#if os(tvOS)
    /// Steps once per Select, and repeats while the remote's Select button is held, faster and faster.
    ///
    /// A short Select is the button's own action: tvOS does not always report a quick click as a press, so a step
    /// driven by the press alone could be lost. A held press starts repeating after the first interval, and the
    /// release that ends it does not add one more step.
    struct PlaybackOffsetStepButton: View {
        let title: String
        let accessibilityLabel: String
        let accessibilityValue: String
        let isEnabled: Bool
        let action: () -> Void

        @State private var repeatTask: Task<Void, Never>?
        @State private var didRepeat = false

        var body: some View {
            Button {
                guard isEnabled else { return }
                if didRepeat {
                    didRepeat = false
                } else {
                    action()
                }
            } label: {
                Text(title)
                    .font(.headline)
                    .monospacedDigit()
                    .frame(minWidth: 72)
            }
            .buttonStyle(PlaybackOffsetRepeatButtonStyle { pressed in
                if pressed {
                    startIfNeeded()
                } else {
                    stop()
                }
            })
            .disabled(!isEnabled)
            .onChange(of: isEnabled) { _, enabled in
                if !enabled {
                    stop()
                }
            }
            .onDisappear(perform: stop)
            .accessibilityLabel(accessibilityLabel)
            .accessibilityValue(accessibilityValue)
            .accessibilityAction {
                if isEnabled {
                    action()
                }
            }
        }

        private func startIfNeeded() {
            guard repeatTask == nil, isEnabled else { return }
            didRepeat = false
            repeatTask = Task { @MainActor in
                var index = 0
                while !Task.isCancelled {
                    try? await Task.sleep(for: PlaybackOffsetRepeat.interval(beforeRepeat: index))
                    guard !Task.isCancelled else { return }
                    // A hold: the press steps now, and its release must not step again.
                    if !didRepeat {
                        didRepeat = true
                        action()
                    }
                    action()
                    index += 1
                }
            }
        }

        private func stop() {
            repeatTask?.cancel()
            repeatTask = nil
        }
    }

    /// `PlinxButtonStyle` hides `isPressed`, so this style draws the same compact Apple TV button itself: a
    /// `surfaceSolid` plate with the Plinx focus surface and no native focus plate.
    private struct PlaybackOffsetRepeatButtonStyle: ButtonStyle {
        let onPressChanged: (Bool) -> Void

        func makeBody(configuration: Configuration) -> some View {
            PlaybackOffsetRepeatButtonBody(configuration: configuration, onPressChanged: onPressChanged)
        }
    }

    private struct PlaybackOffsetRepeatButtonBody: View {
        let configuration: ButtonStyleConfiguration
        let onPressChanged: (Bool) -> Void

        @Environment(\.isFocused) private var isFocused
        @Environment(\.isEnabled) private var isEnabled

        var body: some View {
            configuration.label
                .foregroundStyle(.textPrimary)
                .padding(.horizontal, 32)
                .padding(.vertical, 20)
                .background(.surfaceSolid, in: RoundedRectangle(cornerRadius: Radius.compact, style: .continuous))
                .plinxFocusSurface(
                    isSelected: false,
                    isFocused: isFocused,
                    style: .tvButton(cornerRadius: Radius.compact),
                )
                .focusEffectDisabled()
                .opacity(isEnabled ? (configuration.isPressed ? 0.85 : 1) : 0.5)
                .onChange(of: configuration.isPressed) { _, pressed in
                    onPressChanged(pressed)
                }
        }
    }
#else
    /// The plate of an iPhone and iPad step button, which repeats while held. Its color is the only press cue (it has
    /// no press scale), so while held it adds a selected chip's accent tint and outline over the raised plate: a held
    /// repeat reads at a glance in the sync bar and in Settings > Audio offset, whatever accent a parent picks.
    struct PlaybackOffsetStepPlate: View {
        let isHeld: Bool
        /// The root tint; tests pass each accent a parent can pick.
        var accent: Color = .accentColor

        static let heldTintOpacity = 0.30
        static let heldStrokeOpacity = 0.68

        /// Drawn over the raised plate while held.
        var tint: Color {
            isHeld ? accent.opacity(Self.heldTintOpacity) : .clear
        }

        var stroke: Color {
            isHeld ? accent.opacity(Self.heldStrokeOpacity) : .clear
        }

        var body: some View {
            let shape = RoundedRectangle(cornerRadius: Radius.compact, style: .continuous)
            shape
                .fill(.surfaceRaised)
                .overlay { shape.fill(tint) }
                .overlay { shape.strokeBorder(stroke, lineWidth: 1.5) }
        }
    }

    /// Steps once on press, then repeats while held, faster and faster.
    private struct PlaybackOffsetStepButton: View {
        let title: String
        let accessibilityLabel: String
        let accessibilityValue: String
        let isEnabled: Bool
        let action: () -> Void

        @State private var repeatTask: Task<Void, Never>?

        var body: some View {
            Text(title)
                .font(.callout.weight(.semibold))
                .monospacedDigit()
                .lineLimit(1)
                .fixedSize()
                .padding(.horizontal, 8)
                .frame(minWidth: minSize, minHeight: minSize)
                .background { PlaybackOffsetStepPlate(isHeld: repeatTask != nil) }
                .opacity(isEnabled ? 1 : 0.35)
                .contentShape(RoundedRectangle(cornerRadius: Radius.compact, style: .continuous))
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { _ in startIfNeeded() }
                        .onEnded { _ in stop() },
                )
                .onChange(of: isEnabled) { _, enabled in
                    if !enabled {
                        stop()
                    }
                }
                .onDisappear(perform: stop)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(accessibilityLabel)
                .accessibilityValue(accessibilityValue)
                .accessibilityAddTraits(.isButton)
                .accessibilityAction {
                    if isEnabled {
                        action()
                    }
                }
        }

        private var minSize: CGFloat {
            #if os(iOS)
                44
            #else
                30
            #endif
        }

        private func startIfNeeded() {
            guard repeatTask == nil, isEnabled else { return }
            action()
            repeatTask = Task { @MainActor in
                var index = 0
                while !Task.isCancelled {
                    try? await Task.sleep(for: PlaybackOffsetRepeat.interval(beforeRepeat: index))
                    guard !Task.isCancelled else { return }
                    action()
                    index += 1
                }
            }
        }

        private func stop() {
            repeatTask?.cancel()
            repeatTask = nil
        }
    }
#endif

/// "Audio offset" in Settings > Playback: the same four buttons, without the bar.
struct AudioDelaySettingsRow: View {
    @Environment(SettingsManager.self) private var settingsManager

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("settings.playback.audioDelay")
                #if !os(tvOS)
                    // Beside the title: next to the steppers it pushes them past an iPhone row's width.
                    Spacer(minLength: 0)
                    PlaybackOffsetResetButton(isEnabled: milliseconds != 0, action: reset)
                #endif
            }
            PlaybackOffsetStepper(
                kind: .audio,
                milliseconds: milliseconds,
                caption: PlaybackOffsetKind.audio.directionLabel(milliseconds: milliseconds),
                onStep: { direction, coarse in
                    let current = PlaybackOffset(milliseconds: milliseconds)
                    let stepped = PlaybackOffsetRange.audio.stepped(current, by: direction, coarse: coarse)
                    settingsManager.setAudioDelayMilliseconds(stepped.milliseconds)
                },
                onReset: stepperReset,
            )
        }
    }

    private var milliseconds: Int {
        settingsManager.playback.audioDelayMilliseconds
    }

    /// tvOS keeps reset in the stepper so focus can move to it from the buttons.
    private var stepperReset: (() -> Void)? {
        #if os(tvOS)
            reset
        #else
            nil
        #endif
    }

    private func reset() {
        settingsManager.setAudioDelayMilliseconds(0)
    }
}
