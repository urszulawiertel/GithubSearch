import Foundation
import RxSwift
import RxCocoa

final class SavedRepositoriesStore {
    // Decode each row independently so a schema mismatch doesn't discard its neighbors.
    private struct StoredRow: Decodable {
        let repository: SavedRepository?

        init(from decoder: Decoder) {
            repository = try? SavedRepository(from: decoder)
        }
    }

    private static let key = "savedRepositories.v1"
    private let defaults: UserDefaults
    private let items: BehaviorRelay<[SavedRepository]>
    private var pendingBackup: Any?

    var repositories: Driver<[SavedRepository]> {
        items.asDriver()
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let original = defaults.object(forKey: Self.key)
        if let data = original as? Data,
           let rows = try? JSONDecoder().decode([StoredRow].self, from: data) {
            let saved = rows.compactMap(\.repository)
            items = BehaviorRelay(value: saved)
            if saved.count != rows.count {
                pendingBackup = data
            }
        } else {
            items = BehaviorRelay(value: [])
            pendingBackup = original
        }
    }

    func contains(id: Int) -> Bool {
        items.value.contains { $0.id == id }
    }

    func save(_ repo: SavedRepository) {
        guard !contains(id: repo.id) else { return }
        persist([repo] + items.value)
    }

    func remove(id: Int) {
        guard contains(id: id) else { return }
        persist(items.value.filter { $0.id != id })
    }

    private func persist(_ repositories: [SavedRepository]) {
        guard let data = try? JSONEncoder().encode(repositories) else { return }
        // Keep the original untouched until the first actual change.
        if let pendingBackup {
            defaults.set(pendingBackup, forKey: "\(Self.key).backup.\(UUID().uuidString)")
            self.pendingBackup = nil
        }
        defaults.set(data, forKey: Self.key)
        items.accept(repositories)
    }
}
