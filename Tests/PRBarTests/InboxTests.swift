import Foundation
import Testing
@testable import PRBar

private func request(_ id: String, author: String, draft: Bool = false) throws -> PullRequest {
    let json = """
    {"id":"\(id)","number":42,"title":"Corrige paginação","url":"https://github.com/acme/api/pull/42",
    "author":{"login":"\(author)"},"repository":{"nameWithOwner":"acme/api"},
    "comments":{"totalCount":3},"commits":{"nodes":[{"commit":{"statusCheckRollup":{"state":"FAILURE"}}}]},
    "updatedAt":"2026-12-10T22:20:00Z","isDraft":\(draft),"reviewDecision":"APPROVED"}
    """
    let decoder = JSONDecoder()
    decoder.dateDecodingStrategy = .iso8601
    return try decoder.decode(PullRequest.self, from: Data(json.utf8))
}

@Test func overlappingSearches() throws {
    let mine = try request("a", author: "me")
    let review = try request("b", author: "ana")
    let mention = try request("c", author: "lia")
    let inbox = Inbox(viewer: "Me", authored: [mine], reviews: [review], mentions: [mine, review, mention])
    #expect(inbox.count(.all) == 3)
    #expect(inbox.count(.mine) == 1)
    #expect(inbox.count(.review) == 1)
    #expect(inbox.requests.first { $0.needsReview }?.id == "b")
}

@Test func combinedFilters() throws {
    let pr = try request("a", author: "marina")
    var filters = Filters(approved: true, failed: true, hideDrafts: true)
    for term in ["  PAGINAÇÃO", "acme", "API", "#42", "mari"] {
        filters.query = term
        #expect(filters.matches(pr, viewer: "me"))
    }
    let draft = try request("b", author: "marina", draft: true)
    #expect(!filters.matches(draft, viewer: "me"))
    filters.query = "missing"
    #expect(!filters.matches(pr, viewer: "me"))
    filters = Filters(scope: .review)
    #expect(!filters.matches(pr, viewer: "me"))
}
