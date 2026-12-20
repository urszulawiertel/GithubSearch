import RxCocoa
import RxSwift

final class SavedRepositoriesViewModel {
    enum Sort {
        case recentlySaved
        case name
    }

    struct Row {
        let saved: SavedRepository
        var id: Int { saved.id }
        var title: String { saved.fullName }
        let subtitle: String
    }

    private let store: SavedRepositoriesStore
    private let sort = BehaviorRelay<Sort>(value: .recentlySaved)

    var selectedSort: Driver<Sort> { sort.asDriver() }

    init(store: SavedRepositoriesStore) {
        self.store = store
    }

    var rows: Driver<[Row]> {
        Driver.combineLatest(store.repositories, selectedSort) { repositories, sort in
            let sorted: [SavedRepository]
            switch sort {
            case .recentlySaved:
                sorted = repositories
            case .name:
                sorted = repositories.sorted {
                    $0.fullName.localizedCaseInsensitiveCompare($1.fullName) == .orderedAscending
                }
            }
            return sorted.map { repo in
                let stars = L10n.SearchResults.starsCount(repo.stargazersCount)
                let metadata = [repo.language, stars].compactMap { $0 }.joined(separator: "  ·  ")
                let subtitle = [repo.description, metadata].compactMap { $0 }.joined(separator: "\n")
                return Row(saved: repo, subtitle: subtitle)
            }
        }
    }

    func setSort(_ sort: Sort) {
        self.sort.accept(sort)
    }

    func remove(id: Int) {
        store.remove(id: id)
    }
}
