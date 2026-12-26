import SwiftUI

/// The feed's title, which opens a menu of whose news it shows until the next visit.
struct FeedScopeMenu: View {
    let model: FeedTabModel
    let onPickOther: () -> Void

    var body: some View {
        Menu {
            Picker("Show news from", selection: scope) {
                Text("All teams").tag(FeedScope.all)
                if let favorite = model.favorite {
                    Text(favorite.name).tag(FeedScope.team(favorite.id))
                    let division = FeedScope.division(
                        conference: favorite.conference, name: favorite.division)
                    Text(title(of: division)).tag(division)
                }
                if let otherTeam { Text(otherTeam.name).tag(model.scope) }
            }
            .pickerStyle(.inline)
            Button("Another team…", action: onPickOther)
        } label: {
            HStack(spacing: DesignTokens.Spacing.xs) {
                Text(model.scope == .all ? "Feed" : title(of: model.scope)).font(.headline)
                Image(systemName: "chevron.down").font(.caption2.weight(.bold))
            }
            .foregroundStyle(.white)
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle())
        }
        .accessibilityLabel("Feed, showing \(title(of: model.scope))")
        .accessibilityIdentifier("feed-scope")
    }

    private var scope: Binding<FeedScope> {
        Binding(get: { model.scope }, set: { model.show($0) })
    }

    private var otherTeam: Team? {
        guard case .team(let id) = model.scope, id != model.favoriteId else { return nil }
        return model.teams[id]
    }

    private func title(of scope: FeedScope) -> String {
        switch scope {
        case .all: "All teams"
        case .division(let conference, let name): "\(conference) \(name)"
        case .team(let id): model.teams[id]?.name ?? "One team"
        case .teams(let ids): "\(ids.count) teams"
        }
    }
}
