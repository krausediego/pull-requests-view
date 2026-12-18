import SwiftUI

@MainActor @Observable
final class Monitor {
    var inbox: Inbox?
    var failure: GitHub.Failure?
    var refreshing = false
    var updated: Date?
    var interval = UserDefaults.standard.integer(forKey: "interval") {
        didSet { UserDefaults.standard.set(interval, forKey: "interval") }
    }
    var minutes: Int { [1, 5, 15, 30].contains(interval) ? interval : 5 }
    private var seen = [String: Date]()
    private var seenKey: String { "seen.\(inbox?.viewer ?? "")" }

    func isNew(_ pr: PullRequest) -> Bool {
        pr.updatedAt > (seen[pr.id] ?? .distantPast)
    }

    func markSeen(_ requests: [PullRequest]) {
        guard let inbox else { return }
        let ids = Set(inbox.requests.map(\.id))
        seen = seen.filter { ids.contains($0.key) }
        for pr in requests where ids.contains(pr.id) { seen[pr.id] = pr.updatedAt }
        UserDefaults.standard.set(seen, forKey: seenKey)
    }

    func refresh() {
        guard !refreshing else { return }
        refreshing = true
        Task {
            defer { refreshing = false }
            do {
                let result = try await Task.detached(priority: .utility) { try GitHub.fetch() }.value
                inbox = result
                seen = UserDefaults.standard.dictionary(forKey: seenKey) as? [String: Date] ?? [:]
                updated = Date()
                failure = nil
            } catch {
                failure = error as? GitHub.Failure ?? .unavailable
                if failure == .disconnected || failure == .missingCLI {
                    inbox = nil
                    updated = nil
                }
            }
        }
    }
}
