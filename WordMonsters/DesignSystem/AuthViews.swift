import SwiftUI

// MARK: - Validation

/// 输入校验规则集中放在这里，界面和后端必须使用同一套规则。
public enum Validation {
    /// 中国大陆手机号：11 位，以 13–19 开头。
    public static func isPhoneValid(_ phone: String) -> Bool {
        phone.range(of: #"^1[3-9]\d{9}$"#, options: .regularExpression) != nil
    }

    /// 8–20 位，至少包含一个字母和一个数字。
    public static func isPasswordValid(_ password: String) -> Bool {
        password.range(of: #"^(?=.*[A-Za-z])(?=.*\d).{8,20}$"#, options: .regularExpression) != nil
    }
}

// MARK: - Auth service

public struct Session: Equatable, Sendable {
    public let userID: String
    public let token: String

    public init(userID: String, token: String) {
        self.userID = userID
        self.token = token
    }
}

public enum AuthError: LocalizedError {
    case invalidCredentials
    case phoneAlreadyRegistered
    case network
    case message(String)

    public var errorDescription: String? {
        switch self {
        case .invalidCredentials: return "手机号或密码不正确"
        case .phoneAlreadyRegistered: return "该手机号已注册"
        case .network: return "网络连接失败，请稍后重试"
        case .message(let message): return message
        }
    }
}

/// 登录 / 注册的接口抽象。实现方负责调用后端并安全保存 token。
public protocol AuthService: Sendable {
    func login(phone: String, password: String) async throws -> Session
    func register(phone: String, password: String) async throws -> Session
}

// MARK: - View model

@Observable
public final class AuthViewModel {
    public enum Mode {
        case login
        case signUp
    }

    public let mode: Mode
    public var phone = ""
    public var password = ""
    public var confirmPassword = ""
    public var agreedToTerms = false
    public private(set) var attempted = false
    public private(set) var isSubmitting = false
    public private(set) var session: Session?
    public var serverError: String?

    public init(mode: Mode) {
        self.mode = mode
    }

    public var phoneError: String? {
        attempted && !Validation.isPhoneValid(phone) ? "请输入 11 位手机号" : nil
    }

    public var passwordError: String? {
        attempted && !Validation.isPasswordValid(password) ? "密码为 8-20 位，需包含字母和数字" : nil
    }

    public var confirmPasswordError: String? {
        guard mode == .signUp, attempted, confirmPassword != password else { return nil }
        return "两次输入的密码不一致"
    }

    public var termsError: String? {
        guard mode == .signUp, attempted, !agreedToTerms else { return nil }
        return "请先阅读并同意用户协议和隐私政策"
    }

    public var canSubmit: Bool {
        [phoneError, passwordError, confirmPasswordError, termsError].allSatisfy { $0 == nil }
    }

    public var submitTitle: LocalizedStringKey {
        switch (mode, isSubmitting) {
        case (.login, false): return "登录"
        case (.login, true): return "登录中…"
        case (.signUp, false): return "注册并登录"
        case (.signUp, true): return "注册中…"
        }
    }

    public func submit(using service: AuthService) async {
        attempted = true
        serverError = nil
        guard canSubmit else { return }
        isSubmitting = true
        defer { isSubmitting = false }
        do {
            switch mode {
            case .login:
                session = try await service.login(phone: phone, password: password)
            case .signUp:
                session = try await service.register(phone: phone, password: password)
            }
        } catch {
            serverError = (error as? AuthError)?.errorDescription ?? "出错了，请稍后重试"
        }
    }
}

// MARK: - Shared pieces

/// 彩色字母的应用名。
struct BrandTitle: View {
    private static let colors: [Color] = [
        WMColor.yellow.base, WMColor.orange.base, WMColor.pink.base, WMColor.purple.base,
        WMColor.teal.base, WMColor.green.base, WMColor.blue.base, WMColor.red.base,
    ]

    var body: some View {
        let letters = Array("Word Monsters")
        HStack(spacing: 0) {
            ForEach(Array(letters.enumerated()), id: \.offset) { index, letter in
                Text(String(letter))
                    .font(WMFont.kidsTitle)
                    .foregroundStyle(letter == " " ? .clear : Self.colors[index % Self.colors.count])
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("单词小怪物"))
    }
}

/// 登录 / 注册共用的 iPad 横屏布局：左侧草地小剧场，右侧云端表单卡片。
struct AuthLayout<Form: View>: View {
    let subtitle: LocalizedStringKey
    @ViewBuilder let form: () -> Form

    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width
            let h = proxy.size.height
            let compact = h < 720
            if WMLayout.isPhone {
                ZStack {
                    SceneBackground().ignoresSafeArea()
                    VStack(spacing: 2) {
                        HStack(spacing: 10) {
                            BrandLogo(size: 26)
                            HStack(spacing: 5) {
                                Image(systemName: "sparkles")
                                Text(subtitle)
                            }
                            .font(WMFont.rounded(14, weight: .heavy))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 12).padding(.vertical, 5)
                            .background(WMColor.orange.base.opacity(0.92), in: Capsule())
                            .overlay(Capsule().strokeBorder(.white.opacity(0.65), lineWidth: 1.5))
                            Spacer()
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 4)

                        ScrollView(.vertical, showsIndicators: false) {
                            form()
                                .padding(.horizontal, 16)
                                .padding(.vertical, 10)
                                .frame(maxWidth: 700)
                                .background(
                                    RoundedRectangle(cornerRadius: 26, style: .continuous)
                                        .fill(WMColor.paper.opacity(0.97))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 22, style: .continuous)
                                                .strokeBorder(WMColor.creamCard, lineWidth: 2)
                                                .padding(4)
                                        )
                                        .shadow(color: Color(hex: 0x1E5B78).opacity(0.18), radius: 16, y: 8)
                                )
                                .padding(.horizontal, 16)
                                .padding(.top, 4)
                                .padding(.bottom, 8)
                        }
                    }
                }
            } else {
            ZStack {
                SceneBackground()
                // 额外的装饰：草地小花、漂浮云朵和字母块
                MeadowFlower(color: WMColor.blossomPink, scale: 1.3)
                    .position(x: w * 0.08, y: h * 0.88)
                MeadowFlower(color: WMColor.blossomYellow, scale: 1.05)
                    .position(x: w * 0.36, y: h * 0.92)
                MeadowFlower(color: WMColor.blossomPink, scale: 0.9)
                    .position(x: w * 0.46, y: h * 0.82)

                HStack(alignment: .center, spacing: min(36, w * 0.03)) {
                    hero(w: w, h: h, compact: compact)
                        .frame(width: w * 0.53)
                    form()
                        .padding(.horizontal, compact ? 26 : 34)
                        .padding(.vertical, compact ? 22 : 30)
                        .frame(width: min(458, w * 0.40))
                        .background(
                            RoundedRectangle(cornerRadius: 36, style: .continuous)
                                .fill(WMColor.paper.opacity(0.97))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 32, style: .continuous)
                                        .strokeBorder(WMColor.creamCard, lineWidth: 2)
                                        .padding(5)
                                )
                                .shadow(color: Color(hex: 0x1E5B78).opacity(0.22), radius: 28, y: 16)
                        )
                    Spacer(minLength: 0)
                }
                .padding(.leading, max(24, w * 0.04))
            }
            }
        }
        .ignoresSafeArea(.keyboard, edges: .bottom)
    }

    @ViewBuilder
    private func hero(w: CGFloat, h: CGFloat, compact: Bool) -> some View {
        VStack(alignment: .leading, spacing: compact ? 8 : 12) {
            BrandLogo(size: compact ? 42 : 52)
            HStack(spacing: 8) {
                Image(systemName: "sparkles")
                Text(subtitle)
            }
            .font(WMFont.rounded(compact ? 18 : 21, weight: .heavy))
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
            .padding(.vertical, 7)
            .background(WMColor.orange.base.opacity(0.92), in: Capsule())
            .overlay(Capsule().strokeBorder(.white.opacity(0.65), lineWidth: 2))
            .shadow(color: WMColor.orange.shade.opacity(0.35), radius: 6, y: 4)

            ZStack {
                // 白色圆角展示板
                RoundedRectangle(cornerRadius: 42, style: .continuous)
                    .fill(WMColor.creamCard.opacity(0.96))
                    .overlay(
                        RoundedRectangle(cornerRadius: 36, style: .continuous)
                            .strokeBorder(.white.opacity(0.85), lineWidth: 3)
                            .padding(7)
                    )
                    .shadow(color: Color(hex: 0x1E5B78).opacity(0.22), radius: 24, y: 14)

                Image("stage_theater")
                    .resizable()
                    .scaledToFit()
                    .frame(width: min(420, w * 0.36))
                    .offset(y: 22)

                MonsterAvatar(code: "teal")
                    .frame(width: min(180, w * 0.16), height: min(180, w * 0.16))
                    .offset(x: -min(150, w * 0.13), y: 44)
                    .floating(amplitude: 5, duration: 2.3)
                MonsterAvatar(code: "pink")
                    .frame(width: min(142, w * 0.13), height: min(142, w * 0.13))
                    .offset(x: min(156, w * 0.135), y: 58)
                    .floating(amplitude: 4, duration: 1.9)

                // 中间的单词小卡
                VStack(spacing: 2) {
                    Text("ABC")
                        .font(WMFont.rounded(34, weight: .heavy))
                        .foregroundStyle(WMColor.orange.base)
                    Text("一起学单词吧！")
                        .font(WMFont.rounded(14, weight: .bold))
                        .foregroundStyle(WMColor.inkSecondary)
                }
                .padding(.horizontal, 22)
                .padding(.vertical, 12)
                .background(.white, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 17, style: .continuous)
                    .strokeBorder(WMColor.orange.base.opacity(0.4), style: StrokeStyle(lineWidth: 2, dash: [6, 5]))
                    .padding(4))
                .shadow(color: .black.opacity(0.12), radius: 8, y: 4)
                .rotationEffect(.degrees(-4))
                .offset(x: 10, y: -84)

                // 漂浮字母块
                LetterTile(letter: "A", size: compact ? 50 : 58)
                    .rotationEffect(.degrees(-12))
                    .offset(x: -min(210, w * 0.18), y: -min(112, h * 0.15))
                    .floating(amplitude: 5, duration: 2.0)
                LetterTile(letter: "B", size: compact ? 46 : 52)
                    .rotationEffect(.degrees(10))
                    .offset(x: min(206, w * 0.175), y: -min(128, h * 0.17))
                    .floating(amplitude: 4, duration: 2.4)
            }
            .frame(height: compact ? min(h * 0.50, 350) : min(h * 0.55, 400))

            HStack(spacing: 10) {
                Label("每天 10 分钟", systemImage: "clock.fill")
                Text("·")
                Label("230+ 趣味单词", systemImage: "book.fill")
                Text("·")
                Label("云端同步", systemImage: "icloud.fill")
            }
            .font(WMFont.rounded(compact ? 13 : 15, weight: .bold))
            .foregroundStyle(WMColor.inkSecondary)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(.white.opacity(0.78), in: Capsule())
        }
    }
}

/// 表单卡片顶部的登录 / 注册切换胶囊。
private struct AuthModeSwitch: View {
    let isLogin: Bool
    let onLogin: () -> Void
    let onSignUp: () -> Void

    var body: some View {
        HStack(spacing: 4) {
            pill("登录", active: isLogin, action: onLogin)
            pill("注册", active: !isLogin, action: onSignUp)
        }
        .padding(5)
        .background(WMColor.paperMuted, in: Capsule())
        .overlay(Capsule().strokeBorder(WMColor.outline.opacity(0.45), lineWidth: 1))
    }

    private func pill(_ title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: {
            guard !active else { return }
            SoundFX.play(SoundFX.tap)
            Haptic.tap()
            action()
        }) {
            Text(title)
                .font(WMFont.rounded(17, weight: .heavy))
                .foregroundStyle(active ? .white : WMColor.inkSecondary)
                .frame(maxWidth: .infinity)
                .frame(height: 48)
                .background(active ? WMColor.orange.base : Color.clear, in: Capsule())
                .shadow(color: active ? WMColor.orange.shade.opacity(0.35) : .clear, radius: 4, y: 2)
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .animation(.spring(response: 0.3, dampingFraction: 0.82), value: active)
    }
}

/// 表单顶部的小图标 + 标题区。
private struct AuthCardHeader: View {
    let icon: String
    let palette: WMPalette
    let title: String
    let detail: String

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle().fill(palette.shade).offset(y: 3)
                Circle().fill(palette.base)
                Image(systemName: icon)
                    .font(.system(size: 23, weight: .heavy))
                    .foregroundStyle(.white)
            }
            .frame(width: 52, height: 56)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(WMFont.rounded(28, weight: .heavy))
                    .foregroundStyle(WMColor.ink)
                Text(detail)
                    .font(WMFont.adult(13, weight: .medium))
                    .foregroundStyle(WMColor.inkTertiary)
            }
            Spacer(minLength: 0)
        }
    }
}

private struct AuthSubmitButton: View {
    let title: LocalizedStringKey
    let isLoading: Bool
    var compact = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(WMColor.orange.shade)
                    .offset(y: 5)
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(LinearGradient(colors: [Color(hex: 0xFFA14F), WMColor.orange.base],
                                         startPoint: .top, endPoint: .bottom))
                HStack(spacing: 8) {
                    if isLoading {
                        ProgressView().tint(.white)
                    }
                    Text(title)
                        .font(WMFont.rounded(compact ? 19 : 21, weight: .heavy))
                    if !isLoading {
                        Image(systemName: "arrow.right")
                            .font(.system(size: 17, weight: .heavy))
                    }
                }
                .foregroundStyle(.white)
                .offset(y: -2)
            }
            .frame(height: compact ? 52 : 64)
            .frame(maxWidth: .infinity)
            .contentShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
        .buttonStyle(WMPressStyle())
        .disabled(isLoading)
        .opacity(isLoading ? 0.82 : 1)
    }
}

private struct AuthFieldLabel: View {
    let text: LocalizedStringKey
    var body: some View {
        Text(text)
            .font(WMFont.adult(13, weight: .semibold))
            .foregroundStyle(WMColor.inkSecondary)
    }
}

// MARK: - Login

/// 家长登录页（重新设计的 iPad 横屏卡片式布局）。
public struct LoginView: View {
    @State private var model = AuthViewModel(mode: .login)
    var onSignUp: () -> Void = {}
    var onLoggedIn: (Session) -> Void = { _ in }
    var service: any AuthService

    public init(service: any AuthService, onSignUp: @escaping () -> Void = {}, onLoggedIn: @escaping (Session) -> Void = { _ in }) {
        self.service = service
        self.onSignUp = onSignUp
        self.onLoggedIn = onLoggedIn
    }

    public var body: some View {
        AuthLayout(subtitle: "家长登录") {
            if WMLayout.isPhone {
                HStack(alignment: .center, spacing: 16) {
                    VStack(alignment: .leading, spacing: 8) {
                        AuthModeSwitch(isLogin: true, onLogin: {}, onSignUp: onSignUp)
                        AuthCardHeader(icon: "person.fill", palette: WMColor.orange,
                                       title: "欢迎回来", detail: "登录后同步孩子的学习进度")
                    }
                    .frame(width: 230, alignment: .leading)

                    VStack(alignment: .leading, spacing: 6) {
                        AuthFieldLabel(text: "手机号")
                        PhoneField(text: $model.phone, isValid: model.phoneError == nil)
                        if let message = model.phoneError {
                            FieldMessage(LocalizedStringKey(message), kind: .error)
                        }
                        AuthFieldLabel(text: "密码")
                        PasswordField(text: $model.password, placeholder: "请输入密码", isValid: model.passwordError == nil)
                        if let message = model.passwordError ?? model.serverError {
                            FieldMessage(LocalizedStringKey(message), kind: .error)
                        }
                        AuthSubmitButton(title: model.submitTitle, isLoading: model.isSubmitting, compact: true) {
                            Task { await submit() }
                        }
                        .padding(.top, 2)
                        Button(action: onSignUp) {
                            HStack(spacing: 4) {
                                Text("还没有账号？").foregroundStyle(WMColor.inkSecondary)
                                Text("立即注册").foregroundStyle(WMColor.orange.base).underline()
                            }
                            .font(WMFont.adult(14, weight: .semibold))
                            .frame(maxWidth: .infinity)
                            .frame(height: 34)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            } else {
            VStack(alignment: .leading, spacing: 14) {
                    AuthModeSwitch(isLogin: true, onLogin: {}, onSignUp: onSignUp)
                    AuthCardHeader(icon: "person.fill", palette: WMColor.orange,
                                   title: "欢迎回来", detail: "登录后同步孩子的学习进度")

                    VStack(alignment: .leading, spacing: 6) {
                        AuthFieldLabel(text: "手机号")
                        PhoneField(text: $model.phone, isValid: model.phoneError == nil)
                        if let message = model.phoneError {
                            FieldMessage(LocalizedStringKey(message), kind: .error)
                        }
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        AuthFieldLabel(text: "密码")
                        PasswordField(text: $model.password, placeholder: "请输入密码", isValid: model.passwordError == nil)
                        if let message = model.passwordError ?? model.serverError {
                            FieldMessage(LocalizedStringKey(message), kind: .error)
                        }
                    }

                    AuthSubmitButton(title: model.submitTitle, isLoading: model.isSubmitting) {
                        Task { await submit() }
                    }
                    .padding(.top, 2)

                    Button(action: onSignUp) {
                        HStack(spacing: 4) {
                            Text("还没有账号？")
                                .foregroundStyle(WMColor.inkSecondary)
                            Text("立即注册")
                                .foregroundStyle(WMColor.orange.base)
                                .underline()
                        }
                        .font(WMFont.adult(16, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    HStack(spacing: 6) {
                        Image(systemName: "lock.shield.fill")
                            .foregroundStyle(WMColor.green.shade)
                        Text("学习数据加密保存在云端 · 换设备登录即可继续")
                    }
                    .font(WMFont.adult(12, weight: .medium))
                    .foregroundStyle(WMColor.inkTertiary)
                    .frame(maxWidth: .infinity, alignment: .center)
            }
            }
        }
        .onChange(of: model.session, initial: false) { _, session in
            if let session { onLoggedIn(session) }
        }
    }

    private func submit() async {
        await model.submit(using: service)
    }
}

// MARK: - Sign up

/// 家长注册页（重新设计的 iPad 横屏卡片式布局）。
public struct SignUpView: View {
    @State private var model = AuthViewModel(mode: .signUp)
    var onBackToLogin: () -> Void = {}
    var onRegistered: (Session) -> Void = { _ in }
    var service: any AuthService

    public init(service: any AuthService, onBackToLogin: @escaping () -> Void = {}, onRegistered: @escaping (Session) -> Void = { _ in }) {
        self.service = service
        self.onBackToLogin = onBackToLogin
        self.onRegistered = onRegistered
    }

    public var body: some View {
        AuthLayout(subtitle: "创建家长账号") {
            if WMLayout.isPhone {
                HStack(alignment: .center, spacing: 16) {
                    VStack(alignment: .leading, spacing: 6) {
                        AuthModeSwitch(isLogin: false, onLogin: onBackToLogin, onSignUp: {})
                        AuthCardHeader(icon: "person.badge.plus.fill", palette: WMColor.purple,
                                       title: "注册新账号", detail: "只需手机号和密码，30 秒完成")
                        TermsRow(isOn: $model.agreedToTerms)
                        if let message = model.termsError ?? model.serverError {
                            FieldMessage(LocalizedStringKey(message), kind: .error)
                        }
                    }
                    .frame(width: 230, alignment: .leading)

                    VStack(alignment: .leading, spacing: 4) {
                        AuthFieldLabel(text: "手机号")
                        PhoneField(text: $model.phone, isValid: model.phoneError == nil)
                        if let message = model.phoneError {
                            FieldMessage(LocalizedStringKey(message), kind: .error)
                        }
                        AuthFieldLabel(text: "设置密码")
                        PasswordField(text: $model.password, placeholder: "8-20位，含字母和数字", isValid: model.passwordError == nil)
                        if let message = model.passwordError {
                            FieldMessage(LocalizedStringKey(message), kind: .error)
                        }
                        AuthFieldLabel(text: "确认密码")
                        PasswordField(text: $model.confirmPassword, placeholder: "再次输入密码", isValid: model.confirmPasswordError == nil)
                        if let message = model.confirmPasswordError {
                            FieldMessage(LocalizedStringKey(message), kind: .error)
                        }
                        AuthSubmitButton(title: model.submitTitle, isLoading: model.isSubmitting, compact: true) {
                            Task { await model.submit(using: service) }
                        }
                        Button(action: onBackToLogin) {
                            HStack(spacing: 4) {
                                Text("已有账号？").foregroundStyle(WMColor.inkSecondary)
                                Text("去登录").foregroundStyle(WMColor.orange.base).underline()
                            }
                            .font(WMFont.adult(14, weight: .semibold))
                            .frame(maxWidth: .infinity)
                            .frame(height: 32)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            } else {
            VStack(alignment: .leading, spacing: 10) {
                    AuthModeSwitch(isLogin: false, onLogin: onBackToLogin, onSignUp: {})
                    AuthCardHeader(icon: "person.badge.plus.fill", palette: WMColor.purple,
                                   title: "注册新账号", detail: "只需手机号和密码，30 秒完成")

                    VStack(alignment: .leading, spacing: 4) {
                        AuthFieldLabel(text: "手机号")
                        PhoneField(text: $model.phone, isValid: model.phoneError == nil)
                        if let message = model.phoneError {
                            FieldMessage(LocalizedStringKey(message), kind: .error)
                        }
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        AuthFieldLabel(text: "设置密码")
                        PasswordField(text: $model.password, placeholder: "8-20位，含字母和数字", isValid: model.passwordError == nil)
                        if let message = model.passwordError {
                            FieldMessage(LocalizedStringKey(message), kind: .error)
                        } else {
                            FieldMessage("8-20位，需包含字母和数字")
                        }
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        AuthFieldLabel(text: "确认密码")
                        PasswordField(text: $model.confirmPassword, placeholder: "再次输入密码", isValid: model.confirmPasswordError == nil)
                        if let message = model.confirmPasswordError {
                            FieldMessage(LocalizedStringKey(message), kind: .error)
                        }
                    }
                    TermsRow(isOn: $model.agreedToTerms)
                    if let message = model.termsError ?? model.serverError {
                        FieldMessage(LocalizedStringKey(message), kind: .error)
                    }
                    AuthSubmitButton(title: model.submitTitle, isLoading: model.isSubmitting) {
                        Task { await model.submit(using: service) }
                    }
                    Button(action: onBackToLogin) {
                        HStack(spacing: 4) {
                            Text("已有账号？")
                                .foregroundStyle(WMColor.inkSecondary)
                            Text("去登录")
                                .foregroundStyle(WMColor.orange.base)
                                .underline()
                        }
                        .font(WMFont.adult(16, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
            }
            }
        }
        .onChange(of: model.session, initial: false) { _, session in
            if let session { onRegistered(session) }
        }
    }
}

struct TermsRow: View {
    @Binding var isOn: Bool

    var body: some View {
        Button {
            isOn.toggle()
        } label: {
            HStack(spacing: WMSpacing.s) {
                Image(systemName: isOn ? "checkmark.square.fill" : "square")
                    .font(.system(size: 20))
                    .foregroundStyle(isOn ? WMColor.orange.base : WMColor.inkTertiary)
                (Text("已阅读并同意")
                    + Text("《用户协议》").foregroundStyle(WMColor.orange.base)
                    + Text("和")
                    + Text("《隐私政策》").foregroundStyle(WMColor.orange.base))
                    .font(WMFont.adultCaption)
                    .foregroundStyle(WMColor.inkSecondary)
            }
            .frame(minHeight: 48, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
