import RxCocoa
import RxSwift

final class SavedRepositoriesViewModel {
    enum Sort {
        case recentlySaved
        case name
        case stars
        case updated
        case language
        case forks
    }

    struct Row {
        let saved: SavedRepository
        var id: Int { saved.id }
        var title: String { saved.fullName }
        let subtitle: String
    }

    private let store: SavedRepositoriesStore
    private let sort = BehaviorRelay<Sort>(value: .recentlySaved)

    private let query = BehaviorRelay<String>(value: "")

    var selectedSort: Driver<Sort> { sort.asDriver() }
    var searchQuery: Driver<String> { query.asDriver() }

    init(store: SavedRepositoriesStore) {
        self.store = store
    }

    var rows: Driver<[Row]> {
        Driver.combineLatest(store.repositories, selectedSort, searchQuery) { repositories, sort, query in
            let matches = repositories.filter {
                let searchableText = [$0.fullName, $0.language, $0.description].compactMap { $0 }
                return query.isEmpty || (searchableText + ($0.topics ?? []))
                    .contains { $0.localizedCaseInsensitiveContains(query) }
            }
            let sorted: [SavedRepository]
            switch sort {
            case .recentlySaved:
                sorted = matches
            case .updated:
                sorted = matches.sorted {
                    guard let first = $0.updatedAt else { return false }
                    guard let second = $1.updatedAt else { return true }
                    return first > second
                }
            case .stars:
                sorted = matches.sorted {
                    $0.stargazersCount > $1.stargazersCount
                }
            case .name:
                sorted = matches.sorted {
                    $0.fullName.localizedCaseInsensitiveCompare($1.fullName) == .orderedAscending
                }
            case .forks:
                sorted = matches.sorted { first, second in
                    if first.forksCount == second.forksCount {
                        return first.fullName.localizedCaseInsensitiveCompare(second.fullName) == .orderedAscending
                    }
                    guard let firstCount = first.forksCount else { return false }
                    guard let secondCount = second.forksCount else { return true }
                    return firstCount > secondCount
                }
            case .language:
                sorted = matches.sorted { first, second in
                    let firstLanguage = first.language?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                    let secondLanguage = second.language?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                    if firstLanguage.isEmpty != secondLanguage.isEmpty {
                        return !firstLanguage.isEmpty
                    }
                    let comparison = firstLanguage.localizedCaseInsensitiveCompare(secondLanguage)
                    if comparison != .orderedSame {
                        return comparison == .orderedAscending
                    }
                    return first.fullName.localizedCaseInsensitiveCompare(second.fullName) == .orderedAscending
                }
            }
            return sorted.map { repo in
                let stars = L10n.SearchResults.starsCount(repo.stargazersCount)
                let forks = sort == .forks ? repo.forksCount.map { "\(L10n.RepoDetails.forksTitle): \($0)" } : nil
                let updated = sort == .updated
                    ? RepoDetailsDateFormatter.exactDate(repo.updatedAt).map { "\(L10n.RepoDetails.updatedTitle): \($0)" }
                    : nil
                let metadata = [repo.language, stars, forks, updated].compactMap { $0 }.joined(separator: "  ·  ")
                let subtitle = [repo.description, metadata].compactMap { $0 }.joined(separator: "\n")
                return Row(saved: repo, subtitle: subtitle)
            }
        }
    }

    func matchDescription(count: Int, query: String) -> String? {
        query.isEmpty ? nil : L10n.Saved.matchCount(count)
    }

    func shareText(for rows: [Row]) -> String? {
        let urls = rows.compactMap { $0.saved.repository?.htmlUrl.absoluteString }
        return urls.isEmpty ? nil : urls.joined(separator: "\n")
    }

    func setSort(_ sort: Sort) {
        self.sort.accept(sort)
    }

    func setQuery(_ text: String) {
        query.accept(text.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    func remove(id: Int) {
        store.remove(id: id)
    }
}
