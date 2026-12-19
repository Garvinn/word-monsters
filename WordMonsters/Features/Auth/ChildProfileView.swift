import SwiftUI

struct ChildProfileView: View {
    let initial: ChildProfile
    let onStart: (ChildProfile) async -> Void

    @Environment(AppRouter.self) private var router
    @Environment(AppState.self) private var state
    @State private var profile: ChildProfile
    @State private var isSaving = false

    init(profile: ChildProfile, onStart: @escaping (ChildProfile) async -> Void) {
        self.initial = profile
        self.onStart = onStart
        _profile = State(initialValue: profile)
    }

    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width
            let h = proxy.size.height
            let compact = WMLayout.isPhone || h < 520
            ZStack {
                SceneBackground().ignoresSafeArea()
                MeadowFlower(color: WMColor.blossomPink, scale: 1.1).position(x: w * 0.88, y: h * 0.88)
                MeadowFlower(color: WMColor.blossomYellow, scale: 0.9).position(x: w * 0.08, y: h * 0.81)

                VStack {
                    HStack {
                        SceneRoundButton(icon: "chevron.left", diameter: compact ? 38 : 54, accessibility: "返回") {
                            if state.child == nil {
                                state.hasFinishedTutorial = true
                            }
                            router.openHome()
                        }
                        Spacer()
                        BrandLogo(size: compact ? 20 : 32)
                        Spacer()
                        Image(systemName: "star.fill")
                            .font(.system(size: compact ? 17 : 25))
                            .foregroundStyle(WMColor.gold)
                            .frame(width: compact ? 38 : 54, height: compact ? 38 : 54)
                            .background(WMColor.paper, in: Circle())
                            .overlay(Circle().strokeBorder(WMColor.outline.opacity(0.5), lineWidth: 1.5))
                    }
                    .padding(.horizontal, compact ? 12 : 30)
                    .padding(.top, compact ? 4 : 18)
                    Spacer()
                }

                DashedCard(padding: compact ? 8 : 28, dashColor: WMColor.orange.base.opacity(0.55)) {
                    VStack(spacing: compact ? 5 : 22) {
                        HStack(spacing: compact ? 6 : 10) {
                            Image(systemName: "star.fill").foregroundStyle(WMColor.gold)
                            Text("为孩子创建档案")
                                .font(WMFont.rounded(compact ? 21 : 34, weight: .heavy))
                                .foregroundStyle(WMColor.orange.base)
                            Image(systemName: "star.fill").foregroundStyle(WMColor.gold)
                        }

                        HStack(spacing: compact ? 14 : 26) {
                            ForEach(MonsterCode.allCases) { avatar in
                                avatarButton(avatar, compact: compact)
                            }
                        }

                        HStack(spacing: 10) {
                            Image(systemName: "person.fill")
                                .foregroundStyle(WMColor.inkTertiary)
                            TextField("昵称（可选）", text: $profile.nickname)
                                .font(WMFont.rounded(compact ? 16 : 19, weight: .semibold))
                                .foregroundStyle(WMColor.ink)
                                .submitLabel(.done)
                            Image(systemName: "pencil")
                                .foregroundStyle(WMColor.inkTertiary)
                        }
                        .padding(.horizontal, compact ? 12 : 18)
                        .frame(width: compact ? min(w * 0.48, 360) : min(w * 0.58, 520), height: compact ? 38 : 58)
                        .background(WMColor.paperMuted, in: Capsule())
                        .overlay(Capsule().strokeBorder(WMColor.outline.opacity(0.5), style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])))

                        HStack(spacing: compact ? 8 : 18) {
                            ForEach(ChildAge.allCases) { age in
                                Button {
                                    SoundFX.play(SoundFX.tap)
                                    Haptic.tap()
                                    profile.age = age.rawValue
                                } label: {
                                    Text("\(age.rawValue)岁")
                                        .font(WMFont.rounded(compact ? 15 : 22, weight: .heavy))
                                        .foregroundStyle(profile.age == age.rawValue ? .white : WMColor.ink)
                                        .frame(width: compact ? 66 : 104, height: compact ? 32 : 52)
                                        .background(profile.age == age.rawValue ? WMColor.orange.base : WMColor.paperMuted, in: Capsule())
                                        .overlay(Capsule().strokeBorder(profile.age == age.rawValue ? WMColor.orange.shade : WMColor.outline.opacity(0.5), lineWidth: 1.5))
                                }
                                .buttonStyle(WMPressStyle())
                                .accessibilityAddTraits(profile.age == age.rawValue ? .isSelected : [])
                            }
                        }

                        KidButton(title: isSaving ? "保存中…" : "开始学习",
                                  icon: isSaving ? "arrow.triangle.2.circlepath" : "star.fill",
                                  palette: WMColor.orange,
                                  width: compact ? 210 : 340, height: compact ? 44 : 66, dashed: true) {
                            guard !isSaving else { return }
                            isSaving = true
                            Task {
                                await onStart(profile)
                                isSaving = false
                            }
                        }
                        .disabled(isSaving)
                        .opacity(isSaving ? 0.7 : 1)
                        .padding(.top, compact ? 0 : 4)
                    }
                    .padding(.horizontal, compact ? 8 : 20)
                }
                .frame(width: compact ? min(w * 0.84, 620) : min(w * 0.74, 860))
            }
        }
        .onAppear {
            if profile.nickname.isEmpty { profile.avatar = profile.avatar.isEmpty ? "teal" : profile.avatar }
        }
    }

    private func avatarButton(_ avatar: MonsterCode, compact: Bool = false) -> some View {
        let selected = profile.avatar == avatar.rawValue
        return Button {
            SoundFX.play(SoundFX.pop)
            Haptic.tap()
            withAnimation(WMMotion.pop) { profile.avatar = avatar.rawValue }
        } label: {
            ZStack {
                Circle()
                    .fill(avatarColor(avatar).opacity(0.25))
                    .overlay(Circle().strokeBorder(selected ? WMColor.orange.base : avatarColor(avatar).opacity(0.55), lineWidth: selected ? 4 : 2))
                MonsterAvatar(code: avatar.rawValue)
                    .padding(compact ? 4 : 8)
            }
            .frame(width: compact ? 58 : 122, height: compact ? 58 : 122)
            .overlay(alignment: .bottom) {
                if selected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: compact ? 17 : 30))
                        .foregroundStyle(.white, WMColor.orange.base)
                        .offset(y: compact ? 5 : 10)
                }
            }
            .scaleEffect(selected ? 1.06 : 1)
        }
        .buttonStyle(WMPressStyle())
        .accessibilityLabel(Text(avatar.displayName))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func avatarColor(_ avatar: MonsterCode) -> Color {
        switch avatar {
        case .teal: return WMColor.teal.base
        case .pink: return WMColor.pink.base
        case .purple: return WMColor.purple.base
        case .orange: return WMColor.orange.base
        }
    }
}
