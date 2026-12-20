import Foundation
import RxSwift
import RxCocoa

final class SavedRepositoriesStore {
    private static let key = "savedRepositories.v1"
    private let defaults: UserDefaults
    private let items: BehaviorRelay<[SavedRepository]>

    var repositories: Driver<[SavedRepository]> {
        items.asDriver()
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let saved = defaults.data(forKey: Self.key).flatMap {
            try? JSONDecoder().decode([SavedRepository].self, from: $0)
        }
        items = BehaviorRelay(value: saved ?? [])
    }

    func contains(id: Int) -> Bool {
        items.value.contains { $0.id == id }
    }

    func save(_ repo: SavedRepository) {
        guard !contains(id: repo.id) else { return }
        persist([repo] + items.value)
    }

    func remove(id: Int) {
        persist(items.value.filter { $0.id != id })
    }

    private func persist(_ repositories: [SavedRepository]) {
        guard let data = try? JSONEncoder().encode(repositories) else { return }
        defaults.set(data, forKey: Self.key)
        items.accept(repositories)
    }
}
