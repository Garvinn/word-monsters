import Foundation
import Observation

enum AppRoute: Hashable {
    case tutorial
    case profile
    case family(familyID: String)
    case look(familyID: String, wordID: String)
    case spell(familyID: String, wordID: String, round: Int)
    case trace(familyID: String, wordID: String)
    case read(familyID: String, wordID: String)
    case complete(familyID: String)
    case review
    case album
    case parent
    case login
    case signup
}

enum GateDestination {
    case parent
    case login
    case signup
}

@Observable
final class AppRouter {
    var path: [AppRoute] = []
    var showParentGate = false
    var gateDestination: GateDestination = .parent

    func openHome() {
        path = []
    }

    /// 暂停学习后回到当前主题的单词列表（保留已保存进度）。
    func backToFamily(_ familyID: String) {
        path = [.family(familyID: familyID)]
    }

    func reset() {
        path = []
        showParentGate = false
        gateDestination = .parent
    }

    func push(_ route: AppRoute) {
        path.append(route)
    }

    func replaceTop(_ route: AppRoute) {
        if path.isEmpty {
            path = [route]
        } else {
            path[path.count - 1] = route
        }
    }

    func pop() {
        if !path.isEmpty { path.removeLast() }
    }

    func requestGate(then destination: GateDestination = .parent) {
        gateDestination = destination
        showParentGate = true
    }

    func passedGate() {
        showParentGate = false
        switch gateDestination {
        case .parent: push(.parent)
        case .login: push(.login)
        case .signup: push(.signup)
        }
    }
}
