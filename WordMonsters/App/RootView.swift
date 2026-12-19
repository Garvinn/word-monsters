import SwiftUI

struct RootView: View {
    @Environment(AppState.self) private var state
    @Environment(AuthStore.self) private var auth
    @Environment(AppRouter.self) private var router
    @State private var didBootstrap = false

    var body: some View {
        @Bindable var router = router
        ZStack {
            if !auth.isLoggedIn {
                #if DEBUG
                AuthFormView(mode: ProcessInfo.processInfo.arguments.contains("-wmSignUp") ? .signUp : .login)
                #else
                AuthFormView(mode: .login)
                #endif
            } else if !state.isLoaded {
                loadingView
            } else {
                NavigationStack(path: $router.path) {
                    HomeMapView()
                        .navigationDestination(for: AppRoute.self) { route in
                            destination(for: route)
                        }
                }

                if router.showParentGate {
                    ParentGateView(
                        onPass: { router.passedGate() },
                        onCancel: { router.showParentGate = false }
                    )
                    .transition(.opacity)
                    .zIndex(10)
                }

                if let message = state.lastError {
                    VStack {
                        HStack(spacing: 10) {
                            Image(systemName: "exclamationmark.triangle.fill")
                            Text(message)
                                .font(WMFont.rounded(16, weight: .bold))
                                .multilineTextAlignment(.leading)
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 20)
                        .padding(.vertical, 12)
                        .background(WMColor.red.base.opacity(0.95), in: Capsule())
                        .shadow(color: .black.opacity(0.18), radius: 10, y: 4)
                        Spacer()
                    }
                    .padding(.top, 18)
                    .padding(.horizontal, 24)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .zIndex(20)
                }
            }
        }
        .animation(.easeInOut(duration: 0.2), value: router.showParentGate)
        .animation(.easeInOut(duration: 0.2), value: state.lastError)
        .onAppear {
            guard !didBootstrap else { return }
            didBootstrap = true
            #if DEBUG
            if debugArg("-wmLogout") != nil {
                auth.logout()
                return
            }
            if !auth.isLoggedIn, let phone = debugArg("-wmPhone"), let pass = debugArg("-wmPass") {
                Task {
                    try? await auth.login(phone: phone, password: pass)
                    await loadAfterLogin()
                }
                return
            }
            #endif
            if auth.isLoggedIn {
                Task { await loadAfterLogin() }
            }
        }
        .onChange(of: auth.isLoggedIn) { _, loggedIn in
            if loggedIn {
                Task { await loadAfterLogin() }
            } else {
                state.clearLocal()
                router.reset()
            }
        }
    }

    private var loadingView: some View {
        ZStack {
            LinearGradient(colors: [WMColor.skyTop, WMColor.skyBottom],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
            VStack(spacing: 18) {
                MonsterAvatar(code: "teal")
                    .frame(width: 140, height: 140)
                    .floating(amplitude: 4, duration: 2.0)
                Text("正在加载学习数据…")
                    .font(WMFont.rounded(24, weight: .heavy))
                    .foregroundStyle(WMColor.ink)
                ProgressView()
                    .tint(WMColor.orange.base)
                if let error = state.lastError {
                    Text(error)
                        .font(WMFont.rounded(16, weight: .semibold))
                        .foregroundStyle(WMColor.error)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 30)
                    HStack(spacing: 14) {
                        KidButton(title: "重试", palette: WMColor.orange, width: 150, height: 54) {
                            Task { await loadAfterLogin() }
                        }
                        Button("退出登录") {
                            auth.logout()
                        }
                        .font(WMFont.rounded(16, weight: .bold))
                        .foregroundStyle(WMColor.inkSecondary)
                    }
                }
            }
        }
    }

    private func loadAfterLogin() async {
        let ok = await state.refreshState()
        guard ok else { return }
        #if DEBUG
        if let route = debugArg("-wmRoute") {
            state.hasFinishedTutorial = true
            if route == "tutorial" { router.path = [.tutorial] }
            else if route == "gate" { router.requestGate(then: .parent) }
            else if route == "profile" { router.path = [.profile] }
            else if route == "home" { router.openHome() }
            else if route == "family" { router.path = [.family(familyID: state.pack.families.first?.id ?? "family")] }
            else if let family = state.pack.families.first, let word = family.words.first {
                switch route {
                case "look": router.path = [.look(familyID: family.id, wordID: word.id)]
                case "spell": router.path = [.spell(familyID: family.id, wordID: word.id, round: Int(debugArg("-wmRound") ?? "1") ?? 1)]
                case "read": router.path = [.read(familyID: family.id, wordID: word.id)]
                case "feed": router.path = [.feed(familyID: family.id, wordID: word.id)]
                case "trace": router.path = [.trace(familyID: family.id, wordID: word.id)]
                case "complete": router.path = [.complete(familyID: family.id)]
                case "review": router.path = [.review]
                case "album": router.path = [.album]
                case "parent": router.path = [.parent]
                default: router.openHome()
                }
            }
            return
        }
        #endif
        if state.child == nil && !state.hasFinishedTutorial {
            router.path = [.tutorial]
        } else {
            state.hasFinishedTutorial = true
            router.openHome()
        }
    }

    #if DEBUG
    private func debugArg(_ key: String) -> String? {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: key), i + 1 < args.count else { return nil }
        return args[i + 1]
    }
    #endif

    @ViewBuilder
    private func destination(for route: AppRoute) -> some View {
        switch route {
        case .tutorial:
            TutorialView {
                state.hasFinishedTutorial = true
                if state.child == nil {
                    router.replaceTop(.profile)
                } else {
                    router.openHome()
                }
            }
            .navigationBarBackButtonHidden(true)
        case .profile:
            ChildProfileView(profile: state.child ?? ChildProfile()) { profile in
                let cameFromParent = router.path.contains(.parent)
                if state.child == nil && !cameFromParent {
                    state.dailyLimitMinutes = ChildAge(rawValue: profile.age)?.defaultSessionMinutes ?? 15
                }
                let ok = await state.updateProfile(profile)
                if ok {
                    if cameFromParent {
                        router.pop()
                    } else {
                        router.openHome()
                    }
                }
            }
            .navigationBarBackButtonHidden(true)
        case .family(let familyID):
            FamilyWordsView(familyID: familyID)
                .navigationBarBackButtonHidden(true)
        case .look(let familyID, let wordID):
            LookAndListenView(familyID: familyID, wordID: wordID)
                .navigationBarBackButtonHidden(true)
        case .spell(let familyID, let wordID, let round):
            SpellingPlayView(familyID: familyID, wordID: wordID, initialRound: round)
                .navigationBarBackButtonHidden(true)
        case .trace(let familyID, let wordID):
            TraceAndSayView(familyID: familyID, wordID: wordID)
                .navigationBarBackButtonHidden(true)
        case .read(let familyID, let wordID):
            ReadAloudView(familyID: familyID, wordID: wordID)
                .navigationBarBackButtonHidden(true)
        case .feed(let familyID, let wordID):
            FeedMonsterView(familyID: familyID, wordID: wordID)
                .navigationBarBackButtonHidden(true)
        case .complete(let familyID):
            FamilyCompleteView(familyID: familyID)
                .navigationBarBackButtonHidden(true)
        case .review:
            ReviewView()
                .navigationBarBackButtonHidden(true)
        case .album:
            MonsterAlbumView()
                .navigationBarBackButtonHidden(true)
        case .parent:
            ParentCenterView()
                .navigationBarBackButtonHidden(true)
        case .login:
            AuthFormView(mode: .login)
                .navigationBarBackButtonHidden(true)
        case .signup:
            AuthFormView(mode: .signUp)
                .navigationBarBackButtonHidden(true)
        }
    }
}