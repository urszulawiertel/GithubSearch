import RxCocoa

final class SavedRepositoriesViewModel {
    struct Row {
        let saved: SavedRepository
        var id: Int { saved.id }
        var title: String { saved.fullName }
        let subtitle: String
    }

    private let store: SavedRepositoriesStore

    init(store: SavedRepositoriesStore) {
        self.store = store
    }

    var rows: Driver<[Row]> {
        store.repositories.map { repositories in
            repositories.map { repo in
                let stars = L10n.SearchResults.starsCount(repo.stargazersCount)
                let metadata = [repo.language, stars].compactMap { $0 }.joined(separator: "  ·  ")
                let subtitle = [repo.description, metadata].compactMap { $0 }.joined(separator: "\n")
                return Row(saved: repo, subtitle: subtitle)
            }
        }
    }

    func remove(id: Int) {
        store.remove(id: id)
    }
}
