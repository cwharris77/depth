import SwiftUI

// Native equivalent of web's boxed OtpInput (backend/components/ui/OtpInput.tsx) — one box per
// digit instead of a bare numeric TextField, so the code step reads as a real native
// verification control rather than a stock Form row. A single invisible TextField
// captures all keyboard input (typing, backspace, paste of a full code) and drives the
// visible boxes purely from the `code` string; this avoids juggling per-box SwiftUI
// focus state to reproduce web's auto-advance/backspace/paste behavior.
struct OtpCodeField: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.depthChrome) private var chrome
    let length: Int
    @Binding var code: String
    var disabled: Bool = false
    /// Draws the digits as six players on the line instead of boxes.
    var look: TeamLook?
    var onComplete: () -> Void = {}

    @FocusState private var isFocused: Bool

    init(
        length: Int = 6, code: Binding<String>, disabled: Bool = false, look: TeamLook? = nil,
        onComplete: @escaping () -> Void = {}
    ) {
        self.length = length
        self._code = code
        self.disabled = disabled
        self.look = look
        self.onComplete = onComplete
    }

    var body: some View {
        ZStack {
            TextField("", text: $code)
                .keyboardType(.numberPad)
                .textContentType(.oneTimeCode)
                .focused($isFocused)
                // At accessibility sizes use the native field, which scrolls its text and
                // keeps the same paste, autofill, and verification behavior.
                .opacity(dynamicTypeSize.isAccessibilitySize ? 1 : 0.01)
                // The digit boxes' fill is translucent, so the capture field's own text and
                // caret would show through them; clear both while the boxes draw the code.
                .foregroundStyle(dynamicTypeSize.isAccessibilitySize ? Color.primary : .clear)
                .tint(dynamicTypeSize.isAccessibilitySize ? nil : Color.clear)
                .font(.title2.monospacedDigit())
                .disabled(disabled)
                .accessibilityIdentifier("auth-code")
                .accessibilityLabel("\(length)-digit sign-in code")
                .onChange(of: code) { _, newValue in
                    let filtered = String(newValue.filter(\.isNumber).prefix(length))
                    if filtered != newValue { code = filtered }
                    if filtered.count == length { onComplete() }
                }

            if !dynamicTypeSize.isAccessibilitySize {
                HStack(spacing: DesignTokens.Spacing.sm) {
                    ForEach(0..<length, id: \.self) { index in
                        if let look { digitDot(index, look: look) } else { digitBox(index) }
                    }
                }
                .allowsHitTesting(false)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { isFocused = true }
        .task { isFocused = true }
    }

    /// An empty spot until its digit arrives. All six light up together.
    private func digitDot(_ index: Int, look: TeamLook) -> some View {
        let digits = Array(code)
        let digit = index < digits.count ? String(digits[index]) : nil
        let isLit = digits.count == length
        let isNext = isFocused && index == digits.count
        let fill = isLit ? look.bright : look.surface
        let ring: Color =
            digit != nil ? (isLit ? .white : Color(hex: look.brightOnSurface)) : .white
        return Circle()
            .fill(Color(hex: fill).opacity(digit == nil ? 0.55 : 1))
            .overlay {
                Circle().strokeBorder(
                    ring.opacity(digit == nil && !isNext ? 0.55 : 1),
                    style: StrokeStyle(
                        lineWidth: isNext || digit != nil ? 3 : 2,
                        dash: digit == nil && !isNext ? [5, 4] : []))
            }
            .overlay {
                Text(digit ?? "").font(.title2.weight(.heavy))
                    .foregroundStyle(isLit ? Color(hex: look.onBright) : .white)
            }
            .frame(maxWidth: 52)
            .aspectRatio(1, contentMode: .fit)
    }

    private func digitBox(_ index: Int) -> some View {
        let chars = Array(code)
        let char = index < chars.count ? String(chars[index]) : ""
        let isActiveBox = isFocused && index == chars.count
        return Text(char)
            .font(.title2.bold())
            .foregroundStyle(DesignTokens.Colors.textPrimary)
            .frame(width: 44, height: 56)
            .background(
                RoundedRectangle(cornerRadius: DesignTokens.Radius.sm)
                    .fill(DesignTokens.Colors.surfaceRaised)
            )
            .overlay(
                RoundedRectangle(cornerRadius: DesignTokens.Radius.sm)
                    .strokeBorder(
                        isActiveBox ? chrome.mark : DesignTokens.Colors.borderInput,
                        lineWidth: isActiveBox ? 2 : 1)
            )
    }
}
