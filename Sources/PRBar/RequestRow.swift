import SwiftUI

struct RequestRow: View {
    let pr: PullRequest
    let viewer: String
    let unread: Bool
    let now: Date
    let open: () -> Void
    @ViewState private var hover = false

    private var badge: (String, Color)? {
        if pr.isDraft { return ("Rascunho", Stone.secondary) }
        if pr.needsReview { return ("Revisar", Stone.review) }
        switch pr.reviewDecision {
        case "APPROVED": return ("Aprovada", Stone.approved)
        case "CHANGES_REQUESTED": return ("Alterações solicitadas", Stone.changes)
        case "REVIEW_REQUIRED": return ("Em revisão", Stone.secondary)
        default: return nil
        }
    }

    private var check: (String, Color, String) {
        switch pr.ci {
        case .success: ("circle-check", Stone.success, "CI passou")
        case .failure, .error: ("circle-x", Stone.error, "CI falhou")
        case .expected, .pending: ("circle-dot", Stone.warning, "CI em andamento")
        case nil: ("circle-dashed", Stone.secondary, "Sem checks")
        }
    }

    var body: some View {
        Button(action: open) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 4) {
                    Text(verbatim: pr.reference).truncationMode(.middle)
                    Spacer()
                    Text(age(pr.updatedAt, now)).fixedSize()
                }
                .font(.prMono).foregroundStyle(Stone.secondary)
                .overlay(alignment: .leading) {
                    if unread { Circle().fill(Stone.accent).frame(width: 6, height: 6).offset(x: -14) }
                }
                Text(verbatim: pr.title).font(.prBody).foregroundStyle(Stone.ink)
                    .frame(height: 18).help(pr.title)
                HStack(spacing: 6) {
                    let mine = pr.belongs(to: .mine, viewer: viewer)
                    Text(String(pr.login.prefix(2)).uppercased()).font(.custom("Inter", size: 8).weight(.medium))
                        .frame(width: 18, height: 18).background(Stone.border, in: Circle())
                    Text(verbatim: mine ? "Você" : pr.login).font(.custom("Inter", size: 12))
                    if let (label, color) = badge {
                        Text(label).font(.prCaption.weight(.medium)).foregroundStyle(color)
                            .padding(.horizontal, 6).frame(height: 18)
                            .background(color.opacity(0.08), in: RoundedRectangle(cornerRadius: 4))
                            .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(color.opacity(0.22)))
                            .fixedSize()
                    }
                    Spacer(minLength: 0)
                    Icon(check.0).foregroundStyle(check.1).help(check.2)
                        .accessibilityElement().accessibilityLabel(check.2)
                    HStack(spacing: 3) {
                        Icon("message-square", 12)
                        Text("\(pr.comments.totalCount)").font(.prCaption)
                    }.fixedSize().help("Comentários")
                }.foregroundStyle(Stone.secondary)
            }
            .lineLimit(1).padding(.leading, 22).padding(.trailing, 12).frame(height: 80)
            .background(hover ? Stone.muted : .clear, in: RoundedRectangle(cornerRadius: 8))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain).onHover { hover = $0 }
    }
}

func age(_ date: Date, _ now: Date) -> String {
    let minutes = max(0, Int(now.timeIntervalSince(date) / 60))
    if minutes == 0 { return "agora" }
    if minutes < 60 { return "\(minutes) min" }
    if minutes < 1440 { return "\(minutes / 60) h" }
    return "\(minutes / 1440) d"
}
