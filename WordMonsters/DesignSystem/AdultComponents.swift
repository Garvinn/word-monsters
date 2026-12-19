import SwiftUI

// MARK: - Phone field

/// 手机号输入框：固定的 +86 前缀 + 纯数字键盘。
public struct PhoneField: View {
    @Binding private var text: String
    private let isValid: Bool

    public init(text: Binding<String>, isValid: Bool = true) {
        _text = text
        self.isValid = isValid
    }

    public var body: some View {
        HStack(spacing: WMSpacing.m) {
            Image(systemName: "iphone")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(WMColor.orange.base)
            Text("+86")
                .font(WMFont.adult(16, weight: .semibold))
                .foregroundStyle(WMColor.inkSecondary)
            Rectangle()
                .fill(WMColor.outline.opacity(0.7))
                .frame(width: 1, height: 24)
            TextField("请输入手机号", text: $text)
                .keyboardType(.phonePad)
                .textContentType(.telephoneNumber)
                .font(WMFont.adultBody)
                .foregroundStyle(WMColor.ink)
                .onChange(of: text) { _, newValue in
                    let filtered = newValue.filter(\.isNumber)
                    if filtered != newValue {
                        text = filtered
                    } else if text.count > 11 {
                        text = String(text.prefix(11))
                    }
                }
        }
        .padding(.horizontal, WMSpacing.l)
        .frame(height: 56)
        .background(WMColor.paperMuted.opacity(0.55), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(isValid ? WMColor.outline.opacity(0.65) : WMColor.error, lineWidth: isValid ? 1.5 : 2)
        }
        .accessibilityLabel(Text("手机号"))
    }
}

// MARK: - Password field

/// 密码输入框：右侧眼睛按钮切换显示 / 隐藏。
public struct PasswordField: View {
    @Binding private var text: String
    private let placeholder: LocalizedStringKey
    private let isValid: Bool
    @State private var isRevealed = false

    public init(text: Binding<String>, placeholder: LocalizedStringKey, isValid: Bool = true) {
        _text = text
        self.placeholder = placeholder
        self.isValid = isValid
    }

    public var body: some View {
        HStack(spacing: WMSpacing.m) {
            Image(systemName: "lock.fill")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(WMColor.purple.base)
            Group {
                if isRevealed {
                    TextField(placeholder, text: $text)
                } else {
                    SecureField(placeholder, text: $text)
                }
            }
            .font(WMFont.adultBody)
            .foregroundStyle(WMColor.ink)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()

            Button {
                isRevealed.toggle()
            } label: {
                Image(systemName: isRevealed ? "eye.slash.fill" : "eye.fill")
                    .font(.system(size: 16))
                    .foregroundStyle(WMColor.inkSecondary)
                    .frame(width: 40, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(isRevealed ? "隐藏密码" : "显示密码"))
        }
        .padding(.leading, WMSpacing.l)
        .padding(.trailing, 8)
        .frame(height: 56)
        .background(WMColor.paperMuted.opacity(0.55), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(isValid ? WMColor.outline.opacity(0.65) : WMColor.error, lineWidth: isValid ? 1.5 : 2)
        }
    }
}

// MARK: - Field message

/// 输入框下方的提示或错误文字。不用弹窗报错。
public struct FieldMessage: View {
    public enum Kind {
        case hint
        case error
    }

    private let kind: Kind
    private let text: LocalizedStringKey

    public init(_ text: LocalizedStringKey, kind: Kind = .hint) {
        self.text = text
        self.kind = kind
    }

    public var body: some View {
        HStack(spacing: 6) {
            Image(systemName: kind == .error ? "exclamationmark.circle.fill" : "info.circle")
            Text(text)
        }
        .font(WMFont.adult(13, weight: kind == .error ? .semibold : .regular))
        .foregroundStyle(kind == .error ? WMColor.error : WMColor.inkTertiary)
        .padding(.horizontal, kind == .error ? 10 : 2)
        .padding(.vertical, kind == .error ? 6 : 2)
        .background(kind == .error ? WMColor.error.opacity(0.09) : Color.clear,
                    in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Text link

public struct TextLink: View {
    private let title: LocalizedStringKey
    private let tint: Color
    private let action: () -> Void

    public init(_ title: LocalizedStringKey, tint: Color = WMColor.inkSecondary, action: @escaping () -> Void) {
        self.title = title
        self.tint = tint
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            Text(title)
                .font(WMFont.adultBody)
                .foregroundStyle(tint)
                .frame(minHeight: WMSizing.adultMinTarget)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Parent challenge

/// 家长门禁的加法题。选项在构造时洗牌一次，避免每次渲染都变化。
public struct ParentChallenge: Equatable, Sendable {
    public let left: Int
    public let right: Int
    public let options: [Int]

    public init(left: Int, right: Int) {
        self.left = left
        self.right = right
        let answer = left + right
        options = [answer, answer + 2, answer - 3].shuffled()
    }

    public static func random() -> ParentChallenge {
        ParentChallenge(left: Int.random(in: 3...9), right: Int.random(in: 3...9))
    }

    public func isCorrect(_ value: Int) -> Bool {
        value == left + right
    }
}

// MARK: - Parent gate

public struct ParentGate: View {
    @Binding private var isPresented: Bool
    private let onPass: () -> Void
    @State private var challenge = ParentChallenge.random()
    @State private var shakeX: CGFloat = 0

    public init(isPresented: Binding<Bool>, onPass: @escaping () -> Void) {
        _isPresented = isPresented
        self.onPass = onPass
    }

    public var body: some View {
        ZStack {
            WMColor.ink.opacity(0.45)
                .ignoresSafeArea()
                .onTapGesture { }
            VStack(spacing: WMSpacing.l) {
                Image(systemName: "lock.fill")
                    .font(.system(size: 28))
                    .foregroundStyle(WMColor.orange.base)
                Text("家长验证")
                    .font(WMFont.adultTitle)
                    .foregroundStyle(WMColor.ink)
                Text("请回答问题以继续")
                    .font(WMFont.adultCaption)
                    .foregroundStyle(WMColor.inkTertiary)
                Text("\(challenge.left) + \(challenge.right) = ?")
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .foregroundStyle(WMColor.ink)
                HStack(spacing: WMSpacing.m) {
                    ForEach(challenge.options, id: \.self) { option in
                        Button {
                            choose(option)
                        } label: {
                            Text("\(option)")
                                .font(WMFont.adultTitle)
                                .foregroundStyle(WMColor.ink)
                                .frame(width: 72, height: 56)
                                .background(WMColor.paperMuted, in: .rect(cornerRadius: WMRadius.l))
                        }
                        .buttonStyle(WMPressStyle())
                    }
                }
                TextLink("取消", tint: WMColor.inkTertiary) {
                    isPresented = false
                }
            }
            .padding(WMSpacing.xxl)
            .frame(maxWidth: 380)
            .background(WMColor.paper, in: .rect(cornerRadius: WMRadius.xxl))
            .offset(x: shakeX)
        }
        .transition(.opacity)
    }

    private func choose(_ value: Int) {
        if challenge.isCorrect(value) {
            onPass()
            isPresented = false
        } else {
            withAnimation(.easeInOut(duration: 0.08).repeatCount(4, autoreverses: true)) {
                shakeX = 10
            }
            Task {
                try? await Task.sleep(for: .milliseconds(400))
                shakeX = 0
            }
        }
    }
}

// MARK: - Stat card

public struct StatCard: View {
    private let title: LocalizedStringKey
    private let value: String

    public init(title: LocalizedStringKey, value: String) {
        self.title = title
        self.value = value
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: WMSpacing.xs) {
            Text(title)
                .font(WMFont.adultCaption)
                .foregroundStyle(WMColor.inkSecondary)
            Text(value)
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(WMColor.ink)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(WMSpacing.l)
        .background(WMColor.paperMuted, in: .rect(cornerRadius: WMRadius.l))
    }
}
