import Foundation

enum GitHub {
    enum Failure: Error { case missingCLI, disconnected, unavailable, incomplete }

    static var executable: URL? {
        let paths = ["/opt/homebrew/bin", "/usr/local/bin", "/opt/local/bin"]
            + (ProcessInfo.processInfo.environment["PATH"] ?? "").components(separatedBy: ":")
        return paths.filter { $0.hasPrefix("/") }.map { URL(fileURLWithPath: $0 + "/gh") }
            .first { FileManager.default.isExecutableFile(atPath: $0.path) }
    }

    private static let query = """
    query($search: String!, $endCursor: String) {
      viewer { login }
      search(type: ISSUE, query: $search, first: 50, after: $endCursor) {
        issueCount
        pageInfo { hasNextPage endCursor }
        nodes {
          ... on PullRequest {
            id number title url updatedAt isDraft reviewDecision
            author { login }
            repository { nameWithOwner }
            comments { totalCount }
            commits(last: 1) { nodes { commit { statusCheckRollup { state } } } }
          }
        }
      }
    }
    """

    private struct Page: Decodable {
        struct Payload: Decodable {
            struct Search: Decodable {
                let issueCount: Int
                let nodes: [PullRequest]
            }
            let viewer: PullRequest.Author
            let search: Search
        }
        let data: Payload
    }

    static func fetch() throws -> Inbox {
        guard let gh = executable else { throw Failure.missingCLI }
        var viewer: String?
        func search(_ qualifier: String) throws -> [PullRequest] {
            let output = try run(gh, ["api", "--hostname", "github.com", "graphql", "--paginate",
                "--slurp", "-f", "query=\(query)", "-f", "search=is:pr is:open \(qualifier):@me sort:updated-desc"])
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            let pages = try decoder.decode([Page].self, from: output)
            guard let first = pages.first else { throw Failure.unavailable }
            if viewer == nil { viewer = first.data.viewer.login }
            guard pages.allSatisfy({ $0.data.viewer.login == viewer && $0.data.search.issueCount <= 1000 })
            else { throw Failure.incomplete }
            return pages.flatMap { $0.data.search.nodes }
        }
        let authored = try search("author")
        let reviews = try search("review-requested")
        let mentions = try search("mentions")
        guard let viewer else { throw Failure.unavailable }
        return Inbox(viewer: viewer, authored: authored, reviews: reviews, mentions: mentions)
    }

    private static func run(_ gh: URL, _ arguments: [String]) throws -> Data {
        let process = Process()
        process.executableURL = gh
        process.arguments = arguments
        var env = ProcessInfo.processInfo.environment
        env["GH_PROMPT_DISABLED"] = "1"
        env["GH_NO_UPDATE_NOTIFIER"] = "1"
        process.environment = env
        process.standardInput = FileHandle.nullDevice
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe
        try process.run()
        let timeout = DispatchWorkItem { if process.isRunning { process.terminate() } }
        DispatchQueue.global().asyncAfter(deadline: .now() + 45, execute: timeout)
        defer { timeout.cancel() }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else {
            let message = String(decoding: data, as: UTF8.self)
            if message.contains("gh auth login") || message.contains("HTTP 401") || message.contains("Bad credentials") {
                throw Failure.disconnected
            }
            throw Failure.unavailable
        }
        return data
    }
}
