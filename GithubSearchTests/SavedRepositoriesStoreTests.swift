import XCTest
import RxSwift
import RxCocoa
@testable import GithubSearch

final class SavedRepositoriesStoreTests: XCTestCase {
    private let storageKey = "savedRepositories.v1"

    func testMalformedJSONIsBackedUpBeforeSavingAndSurvivesRelaunch() throws {
        let defaults = try makeDefaults()
        let original = Data("[{".utf8)
        defaults.set(original, forKey: storageKey)
        let store = SavedRepositoriesStore(defaults: defaults)
        XCTAssertTrue(snapshot(store).isEmpty)
        store.remove(id: 1)
        XCTAssertEqual(defaults.data(forKey: storageKey), original)
        XCTAssertTrue(backups(in: defaults).isEmpty)

        let saved = SavedRepository(repo: try makeRepo())
        store.save(saved)
        XCTAssertEqual(backups(in: defaults), [original])
        let reopened = SavedRepositoriesStore(defaults: defaults)
        XCTAssertEqual(snapshot(reopened), [saved])
        reopened.remove(id: saved.id)
        XCTAssertEqual(backups(in: defaults), [original])
    }

    func testInvalidRowDoesNotDiscardValidNeighborsOnRemoval() throws {
        let defaults = try makeDefaults()
        let original = Data("""
        [
            {"id":1,"fullName":"owner/one","stargazersCount":1},
            {"id":"invalid"},
            {"id":2,"fullName":"owner/two","stargazersCount":2}
        ]
        """.utf8)
        defaults.set(original, forKey: storageKey)
        let store = SavedRepositoriesStore(defaults: defaults)
        XCTAssertEqual(snapshot(store).map(\.id), [1, 2])
        XCTAssertEqual(defaults.data(forKey: storageKey), original)

        store.remove(id: 1)

        XCTAssertEqual(snapshot(store).map(\.id), [2])
        XCTAssertEqual(snapshot(SavedRepositoriesStore(defaults: defaults)).map(\.id), [2])
        XCTAssertEqual(backups(in: defaults), [original])
    }

    func testSeparateDecodingFailuresPreserveBothOriginals() throws {
        let defaults = try makeDefaults()
        let originals = [Data("null".utf8), Data("{}".utf8)]
        for data in originals {
            defaults.set(data, forKey: storageKey)
            let store = SavedRepositoriesStore(defaults: defaults)
            store.save(SavedRepository(repo: try makeRepo()))
        }
        XCTAssertEqual(Set(backups(in: defaults)), Set(originals))
    }

    func testUnexpectedDefaultsTypeIsPreservedBeforeFirstSave() throws {
        let defaults = try makeDefaults()
        defaults.set("unexpected", forKey: storageKey)
        let store = SavedRepositoriesStore(defaults: defaults)
        let saved = SavedRepository(repo: try makeRepo())
        store.save(saved)

        let backupKey = try XCTUnwrap(defaults.dictionaryRepresentation().keys.first {
            $0.hasPrefix("\(storageKey).backup.")
        })
        XCTAssertEqual(defaults.string(forKey: backupKey), "unexpected")
        XCTAssertEqual(snapshot(SavedRepositoriesStore(defaults: defaults)), [saved])
    }

    func testHealthyStoreDoesNotCreateBackups() throws {
        let defaults = try makeDefaults()
        let saved = SavedRepository(repo: try makeRepo())
        SavedRepositoriesStore(defaults: defaults).save(saved)
        SavedRepositoriesStore(defaults: defaults).remove(id: saved.id)
        SavedRepositoriesStore(defaults: defaults).save(saved)

        XCTAssertTrue(backups(in: defaults).isEmpty)
    }

    func testSavePublishesRowData() throws {
        let store = SavedRepositoriesStore(defaults: try makeDefaults())
        let repo = try makeRepo()
        var rows: [SavedRepositoriesViewModel.Row] = []
        let subscription = SavedRepositoriesViewModel(store: store).rows.drive(onNext: { rows = $0 })
        defer { subscription.dispose() }

        store.save(SavedRepository(repo: repo))

        XCTAssertEqual(rows.map(\.id), [repo.id])
        XCTAssertEqual(rows.first?.title, repo.fullName)
        XCTAssertEqual(rows.first?.subtitle, "A description\nSwift  ·  ★ 42")
    }

    func testSortByNameAndReturnToSaveOrderWithoutChangingStorage() throws {
        let defaults = try makeDefaults()
        let store = SavedRepositoriesStore(defaults: defaults)
        store.save(SavedRepository(repo: try makeRepo(id: 1, name: "alpha")))
        store.save(SavedRepository(repo: try makeRepo(id: 2, name: "zeta")))
        let list = SavedRepositoriesViewModel(store: store)
        var ids: [Int] = []
        let subscription = list.rows.drive(onNext: { ids = $0.map(\.id) })
        defer { subscription.dispose() }

        XCTAssertEqual(ids, [2, 1])
        list.setSort(.name)
        XCTAssertEqual(ids, [1, 2])
        store.save(SavedRepository(repo: try makeRepo(id: 3, name: "beta")))
        XCTAssertEqual(ids, [1, 3, 2])
        list.setSort(.recentlySaved)
        XCTAssertEqual(ids, [3, 2, 1])
        XCTAssertEqual(snapshot(SavedRepositoriesStore(defaults: defaults)).map(\.id), [3, 2, 1])
    }

    func testSortByUpdateDatePlacesUnknownDatesLast() throws {
        let store = SavedRepositoriesStore(defaults: try makeDefaults())
        let old = Repo.mock(id: 1, name: "Old", updatedAt: Date(timeIntervalSince1970: 10))
        let new = Repo.mock(id: 2, name: "New", updatedAt: Date(timeIntervalSince1970: 20))
        let unknown = Repo.mock(id: 3, name: "Unknown")
        for repo in [new, old, unknown] {
            store.save(SavedRepository(repo: repo))
        }
        let list = SavedRepositoriesViewModel(store: store)
        var ids: [Int] = []
        let subscription = list.rows.drive(onNext: { ids = $0.map(\.id) })
        defer { subscription.dispose() }

        list.setSort(.updated)
        XCTAssertEqual(ids, [2, 1, 3])
        list.setQuery("owner/")
        XCTAssertEqual(ids, [2, 1, 3])
    }

    func testSortByStarsAppliesToFilteredRows() throws {
        let store = SavedRepositoriesStore(defaults: try makeDefaults())
        let low = try makeRepo(id: 1, name: "Alpha")
        let high = Repo.mock(id: 2, name: "Beta", fullName: "owner/Beta", stargazersCount: 100)
        store.save(SavedRepository(repo: high))
        store.save(SavedRepository(repo: low))
        let list = SavedRepositoriesViewModel(store: store)
        var ids: [Int] = []
        let subscription = list.rows.drive(onNext: { ids = $0.map(\.id) })
        defer { subscription.dispose() }

        XCTAssertEqual(ids, [1, 2])
        list.setSort(.stars)
        XCTAssertEqual(ids, [2, 1])
        list.setQuery("owner/")
        XCTAssertEqual(ids, [2, 1])
        list.setQuery("alpha")
        XCTAssertEqual(ids, [1])
    }

    func testSearchFiltersFullNamesAndRestoresSelectedSortWhenCleared() throws {
        let store = SavedRepositoriesStore(defaults: try makeDefaults())
        store.save(SavedRepository(repo: try makeRepo(id: 1, name: "Alpha")))
        store.save(SavedRepository(repo: try makeRepo(id: 2, name: "Beta")))
        store.save(SavedRepository(repo: try makeRepo(id: 3, name: "Alpine")))
        let list = SavedRepositoriesViewModel(store: store)
        var ids: [Int] = []
        let subscription = list.rows.drive(onNext: { ids = $0.map(\.id) })
        defer { subscription.dispose() }

        list.setSort(.name)
        list.setQuery("  AL  ")
        XCTAssertEqual(ids, [1, 3])
        list.setQuery("owner/b")
        XCTAssertEqual(ids, [2])
        list.setQuery("missing")
        XCTAssertTrue(ids.isEmpty)
        list.setQuery("  ")
        XCTAssertEqual(ids, [1, 3, 2])
        list.setSort(.recentlySaved)
        XCTAssertEqual(ids, [3, 2, 1])
    }

    func testSearchMatchesLanguageAndDescription() throws {
        let store = SavedRepositoriesStore(defaults: try makeDefaults())
        store.save(SavedRepository(repo: try makeRepo(id: 1, name: "Alpha")))
        let list = SavedRepositoriesViewModel(store: store)
        var ids: [Int] = []
        let subscription = list.rows.drive(onNext: { ids = $0.map(\.id) })
        defer { subscription.dispose() }

        list.setQuery(" swift ")
        XCTAssertEqual(ids, [1])
        list.setQuery("DESCRIPTION")
        XCTAssertEqual(ids, [1])
        list.setQuery("python")
        XCTAssertTrue(ids.isEmpty)
    }

    func testRemovePersistsAndKeepsOtherIDsWithSameName() throws {
        let defaults = try makeDefaults()
        let store = SavedRepositoriesStore(defaults: defaults)
        store.save(SavedRepository(repo: try makeRepo(id: 1)))
        store.save(SavedRepository(repo: try makeRepo(id: 2)))

        store.remove(id: 1)

        let reopened = SavedRepositoriesStore(defaults: defaults)
        XCTAssertFalse(reopened.contains(id: 1))
        XCTAssertTrue(reopened.contains(id: 2))
    }

    func testSavingRenamedRepositoryDoesNotDuplicateID() throws {
        let store = SavedRepositoriesStore(defaults: try makeDefaults())
        store.save(SavedRepository(repo: try makeRepo()))
        store.save(SavedRepository(repo: try makeRepo(name: "renamed")))

        XCTAssertEqual(snapshot(store).map(\.id), [1])
    }

    func testNewStoreRestoresAllRowFields() throws {
        let defaults = try makeDefaults()
        let saved = SavedRepository(repo: try makeRepo())
        SavedRepositoriesStore(defaults: defaults).save(saved)

        let reopened = SavedRepositoriesStore(defaults: defaults)
        XCTAssertEqual(snapshot(reopened), [saved])
    }

    func testDetailsToggleUpdatesSavedState() throws {
        let store = SavedRepositoriesStore(defaults: try makeDefaults())
        let repo = try makeRepo()
        let details = RepoDetailsViewModel(repo: repo, savedStore: store, service: GitHubServiceMock())
        var states: [Bool] = []
        let subscription = details.isSaved.drive(onNext: { states.append($0) })
        defer { subscription.dispose() }

        details.toggleSaved()
        details.toggleSaved()

        XCTAssertEqual(states, [false, true, false])
        XCTAssertFalse(store.contains(id: repo.id))
    }

    func testReopenedBookmarkRestoresRepositoryDetails() throws {
        let defaults = try makeDefaults()
        let repo = Repo.mock(
            description: "Local details",
            stargazersCount: 42,
            forksCount: 7,
            openIssuesCount: 2,
            watchersCount: 10,
            updatedAt: Date(timeIntervalSince1970: 12345),
            topics: ["ios"],
            defaultBranch: "main",
            license: RepoLicense(name: "MIT License", spdxId: "MIT")
        )
        SavedRepositoriesStore(defaults: defaults).save(SavedRepository(repo: repo))

        let reopened = SavedRepositoriesStore(defaults: defaults)
        XCTAssertEqual(snapshot(reopened).first?.repository, repo)
    }

    func testLegacyRowOpensDetailsWithoutNetworkLookup() throws {
        let defaults = try makeDefaults()
        let json = """
        [{"id":1,"fullName":"owner/project","description":"A description","language":"Swift","stargazersCount":42}]
        """
        defaults.set(Data(json.utf8), forKey: storageKey)

        let store = SavedRepositoriesStore(defaults: defaults)
        let repo = try XCTUnwrap(snapshot(store).first?.repository)
        XCTAssertEqual(repo, try makeRepo())
    }

    func testRemovingFromDetailsUpdatesObservedListByID() throws {
        let store = SavedRepositoriesStore(defaults: try makeDefaults())
        store.save(SavedRepository(repo: try makeRepo(id: 1)))
        store.save(SavedRepository(repo: try makeRepo(id: 2)))
        let list = SavedRepositoriesViewModel(store: store)
        var rows: [SavedRepositoriesViewModel.Row] = []
        let subscription = list.rows.drive(onNext: { rows = $0 })
        defer { subscription.dispose() }

        let selected = try XCTUnwrap(rows.first { $0.id == 1 }?.saved.repository)
        let details = RepoDetailsViewModel(repo: selected, savedStore: store, service: GitHubServiceMock())
        details.toggleSaved()

        XCTAssertEqual(rows.map(\.id), [2])
        details.toggleSaved()
        XCTAssertEqual(rows.map(\.id), [1, 2])
    }

    private func snapshot(_ store: SavedRepositoriesStore) -> [SavedRepository] {
        var items: [SavedRepository] = []
        store.repositories.drive(onNext: { items = $0 }).dispose()
        return items
    }

    private func backups(in defaults: UserDefaults) -> [Data] {
        defaults.dictionaryRepresentation().compactMap { key, value in
            key.hasPrefix("\(storageKey).backup.") ? value as? Data : nil
        }
    }

    private func makeDefaults() throws -> UserDefaults {
        let suite = "SavedRepositoriesStoreTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        addTeardownBlock { defaults.removePersistentDomain(forName: suite) }
        return defaults
    }

    private func makeRepo(id: Int = 1, name: String = "project") throws -> Repo {
        Repo(
            id: id,
            name: name,
            fullName: "owner/\(name)",
            description: "A description",
            stargazersCount: 42,
            language: "Swift",
            htmlUrl: try XCTUnwrap(URL(string: "https://github.com/owner/\(name)")),
            owner: nil
        )
    }
}

extension SavedRepositoriesStoreTests {
    func testShareTextUsesOnlyFilteredRepositories() throws {
        let store = SavedRepositoriesStore(defaults: try makeDefaults())
        store.save(SavedRepository(repo: try makeRepo(id: 1, name: "alpha")))
        store.save(SavedRepository(repo: try makeRepo(id: 2, name: "beta")))
        let viewModel = SavedRepositoriesViewModel(store: store)
        var shared: String?
        let subscription = viewModel.rows.drive(onNext: { rows in
            shared = viewModel.shareText(for: rows)
        })

        viewModel.setQuery("alpha")
        XCTAssertEqual(shared, "https://github.com/owner/alpha")
        viewModel.setQuery("missing")
        XCTAssertNil(shared)
        subscription.dispose()
    }

    func testShareTextUsesVisibleOrderAndOmitsEmptyLists() throws {
        let defaults = try makeDefaults()
        let viewModel = SavedRepositoriesViewModel(store: SavedRepositoriesStore(defaults: defaults))
        let first = SavedRepository(repo: try makeRepo())
        let secondURL = try XCTUnwrap(URL(string: "https://github.com/owner/second"))
        let second = SavedRepository(repo: Repo.mock(id: 2, fullName: "owner/second", htmlUrl: secondURL))
        let rows = [
            SavedRepositoriesViewModel.Row(saved: second, subtitle: ""),
            SavedRepositoriesViewModel.Row(saved: first, subtitle: "")
        ]

        XCTAssertNil(viewModel.shareText(for: []))
        XCTAssertEqual(viewModel.shareText(for: rows), "\(secondURL.absoluteString)\n\(try XCTUnwrap(first.repository?.htmlUrl.absoluteString))")
    }
}

extension SavedRepositoriesStoreTests {
    func testSearchMatchesTopicsWithoutCaseSensitivity() throws {
        let store = SavedRepositoriesStore(defaults: try makeDefaults())
        store.save(SavedRepository(repo: .mock(id: 1, topics: ["swift-ios"])))
        store.save(SavedRepository(repo: .mock(id: 2, topics: ["server"])))
        let list = SavedRepositoriesViewModel(store: store)
        var ids: [Int] = []
        let subscription = list.rows.drive(onNext: { ids = $0.map(\.id) })
        defer { subscription.dispose() }

        list.setQuery(" SWIFT-IOS ")
        XCTAssertEqual(ids, [1])
        list.setQuery("SERVER")
        XCTAssertEqual(ids, [2])
        list.setQuery("")
        XCTAssertEqual(ids, [2, 1])
    }
}

extension SavedRepositoriesStoreTests {
    func testSortByLanguageGroupsNamesAndPlacesMissingLanguagesLast() throws {
        let store = SavedRepositoriesStore(defaults: try makeDefaults())
        for repo in [
            Repo.mock(id: 1, fullName: "owner/Z", language: "Swift"),
            Repo.mock(id: 2, fullName: "owner/A", language: "swift"),
            Repo.mock(id: 3, fullName: "owner/P", language: "Python"),
            Repo.mock(id: 4, fullName: "owner/M", language: nil),
            Repo.mock(id: 5, fullName: "owner/N", language: "  ")
        ] {
            store.save(SavedRepository(repo: repo))
        }
        let list = SavedRepositoriesViewModel(store: store)
        var ids: [Int] = []
        let subscription = list.rows.drive(onNext: { ids = $0.map(\.id) })
        defer { subscription.dispose() }

        list.setSort(.language)
        XCTAssertEqual(ids, [3, 2, 1, 4, 5])
        list.setQuery("swift")
        XCTAssertEqual(ids, [2, 1])
    }
}

extension SavedRepositoriesStoreTests {
    func testSortByForksPlacesLegacyUnknownCountsLast() throws {
        let defaults = try makeDefaults()
        defaults.set(Data("""
        [
            {"id":1,"fullName":"owner/one","stargazersCount":0,"forksCount":2},
            {"id":2,"fullName":"owner/two","stargazersCount":0},
            {"id":3,"fullName":"owner/three","stargazersCount":0,"forksCount":10},
            {"id":4,"fullName":"owner/four","stargazersCount":0,"forksCount":0},
            {"id":5,"fullName":"owner/alpha","stargazersCount":0,"forksCount":2},
            {"id":6,"fullName":"owner/absent","stargazersCount":0}
        ]
        """.utf8), forKey: storageKey)
        let list = SavedRepositoriesViewModel(store: SavedRepositoriesStore(defaults: defaults))
        var ids: [Int] = []
        let subscription = list.rows.drive(onNext: { ids = $0.map(\.id) })
        defer { subscription.dispose() }

        list.setSort(.forks)
        XCTAssertEqual(ids, [3, 5, 1, 4, 6, 2])
        list.setQuery("owner/one")
        XCTAssertEqual(ids, [1])
    }
}

extension SavedRepositoriesStoreTests {
    func testForkSortDisplaysCountsOnlyWhenKnown() throws {
        let defaults = try makeDefaults()
        defaults.set(Data("""
        [
            {"id":1,"fullName":"owner/one","stargazersCount":0,"forksCount":12},
            {"id":2,"fullName":"owner/two","stargazersCount":0}
        ]
        """.utf8), forKey: storageKey)
        let list = SavedRepositoriesViewModel(store: SavedRepositoriesStore(defaults: defaults))
        var rows: [SavedRepositoriesViewModel.Row] = []
        let subscription = list.rows.drive(onNext: { rows = $0 })
        defer { subscription.dispose() }

        list.setSort(.forks)
        XCTAssertTrue(try XCTUnwrap(rows.first { $0.id == 1 }).subtitle.contains("\(L10n.RepoDetails.forksTitle): 12"))
        XCTAssertFalse(try XCTUnwrap(rows.first { $0.id == 2 }).subtitle.contains(L10n.RepoDetails.forksTitle))
        list.setSort(.name)
        XCTAssertFalse(try XCTUnwrap(rows.first { $0.id == 1 }).subtitle.contains(L10n.RepoDetails.forksTitle))
    }
}

extension SavedRepositoriesStoreTests {
    func testUpdatedSortDisplaysDatesOnlyWhenKnown() throws {
        let store = SavedRepositoriesStore(defaults: try makeDefaults())
        let date = Date(timeIntervalSince1970: 1_700_000_000)
        store.save(SavedRepository(repo: .mock(id: 1, updatedAt: date)))
        store.save(SavedRepository(repo: .mock(id: 2)))
        let list = SavedRepositoriesViewModel(store: store)
        var rows: [SavedRepositoriesViewModel.Row] = []
        let subscription = list.rows.drive(onNext: { rows = $0 })
        defer { subscription.dispose() }

        list.setSort(.updated)
        let dateText = try XCTUnwrap(RepoDetailsDateFormatter.exactDate(date))
        XCTAssertTrue(try XCTUnwrap(rows.first { $0.id == 1 }).subtitle.contains(dateText))
        XCTAssertFalse(try XCTUnwrap(rows.first { $0.id == 2 }).subtitle.contains(dateText))
        list.setSort(.name)
        XCTAssertFalse(try XCTUnwrap(rows.first { $0.id == 1 }).subtitle.contains(dateText))
    }
}

extension SavedRepositoriesStoreTests {
    func testMatchDescriptionOnlyAppearsForActiveQuery() throws {
        let list = SavedRepositoriesViewModel(store: SavedRepositoriesStore(defaults: try makeDefaults()))
        XCTAssertNil(list.matchDescription(count: 2, query: ""))
        XCTAssertEqual(list.matchDescription(count: 0, query: "swift"), L10n.Saved.matchCount(0))
        XCTAssertEqual(list.matchDescription(count: 2, query: "swift"), L10n.Saved.matchCount(2))
    }
}
