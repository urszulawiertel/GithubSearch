import Foundation
import RxSwift
import RxCocoa

final class RecentSearchesStore {
    private static let key = "recentSearches.v1"
    private static let limit = 5
    private let lock = NSRecursiveLock()
    private let defaults: UserDefaults
    private let searches: BehaviorRelay<[String]>

    var usernames: Driver<[String]> {
        searches.asDriver()
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        searches = BehaviorRelay(value: defaults.stringArray(forKey: Self.key) ?? [])
    }

    func record(_ username: String) {
        lock.lock()
        defer { lock.unlock() }
        let query = username.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return }
        let previous = searches.value.filter { $0.caseInsensitiveCompare(query) != .orderedSame }
        persist(Array(([query] + previous).prefix(Self.limit)))
    }

    func remove(_ username: String) {
        lock.lock()
        defer { lock.unlock() }
        let query = username.trimmingCharacters(in: .whitespacesAndNewlines)
        let remaining = searches.value.filter { $0.caseInsensitiveCompare(query) != .orderedSame }
        guard remaining.count != searches.value.count else { return }
        persist(remaining)
    }

    func clear() {
        lock.lock()
        defer { lock.unlock() }
        persist([])
    }

    private func persist(_ usernames: [String]) {
        defaults.set(usernames, forKey: Self.key)
        searches.accept(usernames)
    }
}
