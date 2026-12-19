import SwiftUI

enum AuthFormMode {
    case login
    case signUp
}

/// 13 / 14 · 家长登录与注册（连接云端后端，学习数据全部存 MySQL）。
struct AuthFormView: View {
    @Environment(AuthStore.self) private var auth
    @State private var mode: AuthFormMode
    @State private var service: RemoteAuthService?

    init(mode: AuthFormMode) {
        _mode = State(initialValue: mode)
    }

    private var modeTransition: AnyTransition {
        .asymmetric(
            insertion: .opacity.combined(with: .offset(x: mode == .signUp ? 64 : -64))
                .combined(with: .scale(scale: 0.985)),
            removal: .opacity.combined(with: .offset(x: mode == .signUp ? -64 : 64))
                .combined(with: .scale(scale: 0.985))
        )
    }

    var body: some View {
        ZStack {
            if let service {
                if mode == .login {
                    LoginView(
                        service: service,
                        onSignUp: {
                            withAnimation(.spring(response: 0.42, dampingFraction: 0.88)) { mode = .signUp }
                        },
                        onLoggedIn: { _ in }
                    )
                    .transition(modeTransition)
                    .zIndex(1)
                } else {
                    SignUpView(
                        service: service,
                        onBackToLogin: {
                            withAnimation(.spring(response: 0.42, dampingFraction: 0.88)) { mode = .login }
                        },
                        onRegistered: { _ in }
                    )
                    .transition(modeTransition)
                    .zIndex(1)
                }
            } else {
                ZStack {
                    WMColor.paperAlt.ignoresSafeArea()
                    ProgressView()
                }
            }
        }
        .animation(.spring(response: 0.42, dampingFraction: 0.88), value: mode)
        .onAppear {
            if service == nil {
                service = RemoteAuthService(store: auth)
            }
        }
    }
}