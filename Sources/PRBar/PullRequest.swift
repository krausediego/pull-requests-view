import Foundation

enum Scope: String, CaseIterable {
    case all = "Todas", review = "Para revisar", mine = "Minhas"
}

enum CI: String, Decodable {
    case success = "SUCCESS", pending = "PENDING", expected = "EXPECTED"
    case failure = "FAILURE", error = "ERROR"

    var failed: Bool { self == .failure || self == .error }
}

struct PullRequest: Identifiable, Decodable {
    struct Author: Decodable { let login: String }
    struct Repository: Decodable { let nameWithOwner: String }
    struct Comments: Decodable { let totalCount: Int }
    struct Commits: Decodable {
        struct Node: Decodable {
            struct Commit: Decodable {
                struct Rollup: Decodable { let state: CI }
                let statusCheckRollup: Rollup?
            }
            let commit: Commit
        }
        let nodes: [Node]
    }

    let id: String
    let number: Int
    let url: URL
    let title: String
    let author: Author?
    let repository: Repository
    let comments: Comments
    let commits: Commits
    let updatedAt: Date
    let isDraft: Bool
    let reviewDecision: String?
    var needsReview = false

    enum CodingKeys: CodingKey {
        case id, number, url, title, author, repository, comments, commits, updatedAt, isDraft, reviewDecision
    }

    var ci: CI? { commits.nodes.first?.commit.statusCheckRollup?.state }
    var login: String { author?.login ?? "ghost" }
    var reference: String { "\(repository.nameWithOwner) #\(number)" }

    func belongs(to scope: Scope, viewer: String) -> Bool {
        switch scope {
        case .all: true
        case .review: needsReview
        case .mine: login.caseInsensitiveCompare(viewer) == .orderedSame
        }
    }
}

struct Filters: Equatable {
    var scope = Scope.all
    var query = ""
    var approved = false
    var failed = false
    var hideDrafts = false

    func matches(_ pr: PullRequest, viewer: String) -> Bool {
        let search = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return pr.belongs(to: scope, viewer: viewer)
            && (!approved || pr.reviewDecision == "APPROVED")
            && (!failed || pr.ci?.failed == true)
            && (!hideDrafts || !pr.isDraft)
            && (search.isEmpty || [pr.title, pr.reference, pr.login].contains {
                $0.localizedStandardContains(search)
            })
    }
}

struct Inbox {
    let viewer: String
    let requests: [PullRequest]

    init(viewer: String, authored: [PullRequest], reviews: [PullRequest], mentions: [PullRequest]) {
        self.viewer = viewer
        var unique = [String: PullRequest]()
        for var pr in authored + mentions + reviews {
            if let previous = unique[pr.id], previous.updatedAt > pr.updatedAt { pr = previous }
            unique[pr.id] = pr
        }
        for pr in reviews { unique[pr.id]?.needsReview = true }
        requests = unique.values.sorted { ($0.updatedAt, $0.id) > ($1.updatedAt, $1.id) }
    }

    func count(_ scope: Scope) -> Int {
        requests.filter { $0.belongs(to: scope, viewer: viewer) }.count
    }
}
