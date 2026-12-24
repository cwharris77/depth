import Observation

// One season's league bracket. A season with no postseason games yet loads as a bracket of
// empty slots, so only a failed read is an error.
@Observable
@MainActor
final class PlayoffBracketViewModel: Identifiable {
    enum LoadState: Equatable {
        case loading
        case loaded(PostseasonBracket)
        case failed(DepthError)
    }

    let season: Int
    private(set) var loadState: LoadState = .loading

    private let repository: DepthRepository

    init(season: Int, repository: DepthRepository) {
        self.season = season
        self.repository = repository
    }

    nonisolated var id: Int { season }

    func load() async {
        if case .loaded = loadState { return }
        loadState = .loading
        do {
            loadState = .loaded(try await repository.postseasonBracket(season: season))
        } catch let error as DepthError {
            loadState = .failed(error)
        } catch {
            loadState = .failed(.server("\(error)"))
        }
    }
}
