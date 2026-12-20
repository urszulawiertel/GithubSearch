import XCTest
import RxSwift
import RxCocoa
@testable import GithubSearch

final class SavedRepositoriesStoreTests: XCTestCase {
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
        defaults.set(Data(json.utf8), forKey: "savedRepositories.v1")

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
