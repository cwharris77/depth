import Foundation
import Observation

/// The current season's playoff picture, read once for the Feed's card, the Schedule's card and
/// the bracket they open.
@Observable
@MainActor
final class PlayoffPictureStore {
    private(set) var picture: PlayoffPicture?

    private static let lifetime: TimeInterval = 10 * 60

    private let repository: any DepthRepository
    private let isActive: (Date) -> Bool
    private let now: () -> Date
    @ObservationIgnored private var readAt: Date?
    @ObservationIgnored private var read: Task<Void, Never>?

    init(
        repository: any DepthRepository, isActive: @escaping (Date) -> Bool,
        now: @escaping () -> Date = Date.init
    ) {
        self.repository = repository
        self.isActive = isActive
        self.now = now
    }

    /// Reads nothing out of season or within a few minutes of the last read. A failed read keeps
    /// the picture already here and is tried again next time. `force` reads again however recent
    /// the last one was.
    func refresh(force: Bool = false) async {
        let date = now()
        guard isActive(date) else {
            picture = nil
            return
        }
        if let read { return await read.value }
        let season = PostseasonCalendar.season(at: date)
        if !force, let readAt, picture?.season == season,
            date.timeIntervalSince(readAt) < Self.lifetime
        {
            return
        }
        let task = Task {
            if let fresh = try? await repository.playoffPicture(season: season) {
                picture = fresh
                readAt = date
            }
        }
        read = task
        await task.value
        read = nil
    }

    func viewModel(
        season: Int, teamId: String?
    ) -> PlayoffPictureViewModel {
        PlayoffPictureViewModel(
            season: season, teamId: teamId, repository: repository,
            picture: picture?.season == season ? picture : nil)
    }
}

/// One season's bracket screen. `teamId` is the team it opens on and outlines.
@Observable
@MainActor
final class PlayoffPictureViewModel: Identifiable {
    enum LoadState: Equatable {
        case loading
        case loaded(PlayoffPicture)
        case failed(DepthError)
    }

    let season: Int
    let teamId: String?
    let repository: any DepthRepository
    private(set) var loadState: LoadState

    init(
        season: Int, teamId: String?, repository: any DepthRepository,
        picture: PlayoffPicture? = nil
    ) {
        self.season = season
        self.teamId = teamId
        self.repository = repository
        loadState = picture.map(LoadState.loaded) ?? .loading
    }

    func load() async {
        if case .loaded = loadState { return }
        loadState = .loading
        do {
            loadState = .loaded(try await repository.playoffPicture(season: season))
        } catch let error as DepthError {
            loadState = .failed(error)
        } catch {
            guard !(error is CancellationError) else { return }
            loadState = .failed(.server("\(error)"))
        }
    }
}
