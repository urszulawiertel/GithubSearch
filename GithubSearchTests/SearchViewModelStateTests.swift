//
//  SearchViewModelStateTests.swift
//  GithubSearchTests
//
//  Created by Codex on 31/03/2026.
//

import XCTest
import RxSwift
import RxTest
@testable import GithubSearch

final class SearchViewModelStateTests: XCTestCase {

    private var disposeBag: DisposeBag!
    private var scheduler: TestScheduler!

    override func setUp() {
        super.setUp()
        disposeBag = DisposeBag()
        scheduler = TestScheduler(initialClock: 0, resolution: 0.001)
    }

    override func tearDown() {
        disposeBag = nil
        scheduler = nil
        super.tearDown()
    }

    func test_retryFailedPage_repeatsOnlyFailedPageAndKeepsResults() {
        let service = GitHubServiceMock()
        let first = Repo.mock(id: 1)
        let second = Repo.mock(id: 2)
        service.fetchReposHandler = { _, page, _, _ in
            if page == 1 { return .just(RepoPage(repos: [first], hasNextPage: true)) }
            if service.fetchReposCallCount == 2 { return .error(GitHubServiceError.connectivity) }
            return .just(RepoPage(repos: [second], hasNextPage: true))
        }
        let input = SearchViewModel.Input(
            username: scheduler.createHotObservable([.next(10, "apple")]).asObservable(),
            sortChanged: .empty(),
            loadNextPage: scheduler.createHotObservable([.next(600, ())]).asObservable(),
            retry: scheduler.createHotObservable([.next(800, ()), .next(900, ())]).asObservable()
        )
        let output = makeViewModel(service: service).transform(input: input)
        let observer = scheduler.createObserver(SearchViewModel.SearchState.self)
        output.state.asObservable().subscribe(observer).disposed(by: disposeBag)

        scheduler.advanceTo(750)
        XCTAssertEqual(service.requestedPages, [1, 2])
        XCTAssertEqual(observer.events.last?.value.element?.repos, [first])
        XCTAssertEqual(observer.events.last?.value.element?.failedPage, 2)

        scheduler.start()
        XCTAssertEqual(service.requestedPages, [1, 2, 2])
        XCTAssertEqual(observer.events.last?.value.element?.repos, [first, second])
        XCTAssertNil(observer.events.last?.value.element?.failedPage)
    }

    func test_scrollRecoveryAfterPageFailure_makesRetryInert() {
        let service = GitHubServiceMock()
        service.fetchReposHandler = { _, page, _, _ in
            if page == 2 && service.fetchReposCallCount == 2 { return .error(GitHubServiceError.connectivity) }
            return .just(RepoPage(repos: [Repo.mock(id: page)], hasNextPage: true))
        }
        let input = SearchViewModel.Input(
            username: scheduler.createHotObservable([.next(10, "apple")]).asObservable(),
            sortChanged: .empty(),
            loadNextPage: scheduler.createHotObservable([.next(600, ()), .next(700, ())]).asObservable(),
            retry: scheduler.createHotObservable([.next(800, ())]).asObservable()
        )
        let output = makeViewModel(service: service).transform(input: input)
        output.state.asObservable().subscribe().disposed(by: disposeBag)

        scheduler.start()
        XCTAssertEqual(service.requestedPages, [1, 2, 2])
    }

    func test_retryAfterQueryChange_doesNotRequestAnotherPage() {
        let service = GitHubServiceMock()
        service.fetchReposHandler = { username, page, _, _ in
            if username == "apple" && page == 2 { return .error(GitHubServiceError.connectivity) }
            return .just(RepoPage(repos: [Repo.mock()], hasNextPage: true))
        }
        let input = SearchViewModel.Input(
            username: scheduler.createHotObservable([.next(10, "apple"), .next(750, "microsoft")]).asObservable(),
            sortChanged: .empty(),
            loadNextPage: scheduler.createHotObservable([.next(600, ())]).asObservable(),
            retry: scheduler.createHotObservable([.next(1_200, ())]).asObservable()
        )
        let output = makeViewModel(service: service).transform(input: input)
        output.state.asObservable().subscribe().disposed(by: disposeBag)

        scheduler.start()
        XCTAssertEqual(service.requestedPages, [1, 2, 1])
        XCTAssertEqual(service.lastUsername, "microsoft")
    }

    func test_retryAfterFailure_repeatsCurrentSearchAndDisplaysResults() {
        let service = GitHubServiceMock()
        let repos = [Repo.mock(name: "Recovered")]
        service.fetchReposHandler = { _, _, _, _ in
            service.fetchReposCallCount == 1
                ? .error(GitHubServiceError.connectivity)
                : .just(RepoPage(repos: repos, hasNextPage: false))
        }
        let input = SearchViewModel.Input(
            username: scheduler.createHotObservable([.next(10, "apple")]).asObservable(),
            sortChanged: .empty(),
            loadNextPage: .empty(),
            retry: scheduler.createHotObservable([.next(600, ())]).asObservable()
        )
        let output = makeViewModel(service: service).transform(input: input)
        let observer = scheduler.createObserver(SearchViewModel.SearchState.self)
        output.state.asObservable().subscribe(observer).disposed(by: disposeBag)

        scheduler.start()

        XCTAssertEqual(service.fetchReposCallCount, 2)
        XCTAssertEqual(observer.events.last?.value.element?.phase, .results)
        XCTAssertEqual(observer.events.last?.value.element?.repos, repos)
    }

    func test_userNotFoundError_producesUserNotFoundState() {
        let service = GitHubServiceMock()
        service.stubbedError = GitHubServiceError.userNotFound
        let output = makeViewModel(service: service).transform(
            input: makeInput(usernameEvents: [.next(10, "ghost-user")])
        )
        let observer = scheduler.createObserver(SearchViewModel.SearchPhase.self)

        output.state
            .asObservable()
            .map(\.phase)
            .distinctUntilChanged()
            .subscribe(observer)
            .disposed(by: disposeBag)

        scheduler.start()

        XCTAssertEqual(
            observer.events.compactMap { $0.value.element },
            [.prompt(L10n.Search.promptMessage), .idle, .loading, .userNotFound]
        )
    }

    func test_userNotFoundError_doesNotProduceGeneralFailureOrAlert() {
        let service = GitHubServiceMock()
        service.stubbedError = GitHubServiceError.userNotFound
        let output = makeViewModel(service: service).transform(
            input: makeInput(usernameEvents: [.next(10, "ghost-user")])
        )
        let stateObserver = scheduler.createObserver(SearchViewModel.SearchPhase.self)
        let alertObserver = scheduler.createObserver(String.self)

        output.state
            .asObservable()
            .map(\.phase)
            .subscribe(stateObserver)
            .disposed(by: disposeBag)
        output.alertMessage
            .asObservable()
            .subscribe(alertObserver)
            .disposed(by: disposeBag)

        scheduler.start()

        XCTAssertFalse(stateObserver.events.compactMap { $0.value.element }.contains(.failure))
        XCTAssertTrue(alertObserver.events.compactMap { $0.value.element }.isEmpty)
    }

    func test_userNotFoundError_clearsPreviousResults() {
        let service = GitHubServiceMock()
        let repos = [Repo.mock(name: "AppleRepo")]
        service.fetchReposHandler = { username, _, _, _ in
            username == "apple"
                ? .just(RepoPage(repos: repos, hasNextPage: true))
                : .error(GitHubServiceError.userNotFound)
        }
        let output = makeViewModel(service: service).transform(input: makeInput(usernameEvents: [
            .next(10, "apple"),
            .next(500, "ghost-user")
        ]))
        let observer = scheduler.createObserver(SearchViewModel.SearchState.self)

        output.state
            .asObservable()
            .subscribe(observer)
            .disposed(by: disposeBag)

        scheduler.start()

        let finalState = observer.events.compactMap { $0.value.element }.last
        XCTAssertEqual(finalState?.phase, .userNotFound)
        XCTAssertEqual(finalState?.repos, [])
        XCTAssertEqual(finalState?.currentPage, 0)
        XCTAssertEqual(finalState?.hasMorePages, false)
        XCTAssertEqual(finalState?.isLoadingNextPage, false)
    }

    func test_queryChange_clearsUserNotFoundAndResultsImmediately_duringDebounce() {
        let service = GitHubServiceMock()
        let repos = [Repo.mock(name: "AppleRepo")]
        service.fetchReposHandler = { username, _, _, _ in
            username == "apple"
                ? .just(RepoPage(repos: repos, hasNextPage: false))
                : .error(GitHubServiceError.userNotFound)
        }
        let output = makeViewModel(service: service).transform(input: makeInput(usernameEvents: [
            .next(10, "apple"),
            .next(500, "ghost-user"),
            .next(1_000, "octocat")
        ]))
        let observer = scheduler.createObserver(SearchViewModel.SearchState.self)

        output.state
            .asObservable()
            .subscribe(observer)
            .disposed(by: disposeBag)

        scheduler.advanceTo(1_000)

        let stateAfterResults = observer.events.first {
            $0.time == 500 && $0.value.element?.query == "ghost-user"
        }?.value.element
        XCTAssertEqual(stateAfterResults?.phase, .idle)
        XCTAssertEqual(stateAfterResults?.repos, [])

        let stateAfterUserNotFound = observer.events.first {
            $0.time == 1_000 && $0.value.element?.query == "octocat"
        }?.value.element
        XCTAssertEqual(stateAfterUserNotFound?.phase, .idle)
        XCTAssertEqual(stateAfterUserNotFound?.repos, [])
        XCTAssertFalse(stateAfterUserNotFound?.isLoadingNextPage ?? true)
    }

    func test_emptyAndWhitespaceOnlyInput_resetImmediately_withoutRequest() {
        let service = GitHubServiceMock()
        let repos = [Repo.mock(name: "AppleRepo")]
        service.stubbedPage = RepoPage(repos: repos, hasNextPage: true)
        let output = makeViewModel(service: service).transform(input: makeInput(usernameEvents: [
            .next(10, "apple"),
            .next(500, ""),
            .next(600, "   ")
        ]))
        let observer = scheduler.createObserver(SearchViewModel.SearchState.self)

        output.state
            .asObservable()
            .subscribe(observer)
            .disposed(by: disposeBag)

        scheduler.start()

        let resetState = observer.events.first {
            $0.time == 500 && $0.value.element?.query == ""
        }?.value.element
        XCTAssertEqual(service.fetchReposCallCount, 1)
        XCTAssertEqual(resetState?.repos, [])
        XCTAssertEqual(resetState?.phase, .prompt(L10n.Search.promptMessage))
        XCTAssertEqual(resetState?.currentPage, 0)
        XCTAssertEqual(resetState?.hasMorePages, false)
        XCTAssertEqual(resetState?.isLoadingNextPage, false)
    }

    func test_successfulSearchAfterUserNotFound_displaysResults() {
        let service = GitHubServiceMock()
        let repos = [Repo.mock(name: "OctocatRepo")]
        service.fetchReposHandler = { username, _, _, _ in
            username == "ghost-user"
                ? .error(GitHubServiceError.userNotFound)
                : .just(RepoPage(repos: repos, hasNextPage: false))
        }
        let output = makeViewModel(service: service).transform(input: makeInput(usernameEvents: [
            .next(10, "ghost-user"),
            .next(500, "octocat")
        ]))
        let observer = scheduler.createObserver(SearchViewModel.SearchState.self)

        output.state
            .asObservable()
            .subscribe(observer)
            .disposed(by: disposeBag)

        scheduler.start()

        let finalState = observer.events.compactMap { $0.value.element }.last
        XCTAssertEqual(finalState?.phase, .results)
        XCTAssertEqual(finalState?.repos, repos)
    }

    func test_connectivityError_remainsGeneralFailureAndEmitsAlert() {
        let service = GitHubServiceMock()
        service.stubbedError = GitHubServiceError.connectivity
        let output = makeViewModel(service: service).transform(
            input: makeInput(usernameEvents: [.next(10, "octocat")])
        )
        let stateObserver = scheduler.createObserver(SearchViewModel.SearchPhase.self)
        let alertObserver = scheduler.createObserver(String.self)

        output.state
            .asObservable()
            .map(\.phase)
            .distinctUntilChanged()
            .subscribe(stateObserver)
            .disposed(by: disposeBag)
        output.alertMessage
            .asObservable()
            .subscribe(alertObserver)
            .disposed(by: disposeBag)

        scheduler.start()

        XCTAssertEqual(stateObserver.events.compactMap { $0.value.element }.last, .failure)
        XCTAssertEqual(
            alertObserver.events.compactMap { $0.value.element },
            [L10n.GitHubServiceError.connectivity]
        )
    }

    func test_staleResponse_cannotRepopulateCurrentQuery() {
        let service = GitHubServiceMock()
        let staleRepos = [Repo.mock(id: 1, name: "StaleRepo")]
        let currentRepos = [Repo.mock(id: 2, name: "CurrentRepo")]
        let scheduler = self.scheduler!
        service.fetchReposHandler = { username, _, _, _ in
            let delay = username == "apple" ? 600 : 10
            let repos = username == "apple" ? staleRepos : currentRepos
            return scheduler.createColdObservable([
                .next(delay, RepoPage(repos: repos, hasNextPage: false)),
                .completed(delay)
            ]).asSingle()
        }
        let output = makeViewModel(service: service).transform(input: makeInput(usernameEvents: [
            .next(10, "apple"),
            .next(500, "microsoft")
        ]))
        let observer = scheduler.createObserver([Repo].self)

        output.state
            .asObservable()
            .map(\.repos)
            .distinctUntilChanged()
            .subscribe(observer)
            .disposed(by: disposeBag)

        scheduler.start()

        XCTAssertEqual(service.fetchReposCallCount, 2)
        XCTAssertEqual(observer.events.compactMap { $0.value.element }, [[], currentRepos])
        XCTAssertFalse(observer.events.compactMap { $0.value.element }.contains(staleRepos))
    }

    private func makeViewModel(service: GitHubServiceMock) -> SearchViewModel {
        SearchViewModel(
            service: service,
            scheduler: scheduler,
            debounceInterval: .milliseconds(400)
        )
    }

    private func makeInput(
        usernameEvents: [Recorded<Event<String>>],
        loadNextPageEvents: [Recorded<Event<Void>>] = []
    ) -> SearchViewModel.Input {
        .init(
            username: scheduler.createHotObservable(usernameEvents).asObservable(),
            sortChanged: .empty(),
            loadNextPage: scheduler.createHotObservable(loadNextPageEvents).asObservable()
        )
    }
}

extension SearchViewModelStateTests {
    func test_staleNextPageAfterUsernameChange_doesNotAlterNewResults() throws {
        let service = GitHubServiceMock()
        let currentRepos = [Repo.mock(id: 3, name: "MicrosoftRepo")]
        let oldPage = scheduler.createColdObservable([
            .next(1_000, RepoPage(repos: [Repo.mock(id: 2, name: "AppleRepo2")], hasNextPage: true)),
            .completed(1_000)
        ])
        let newPage = scheduler.createColdObservable([
            .next(10, RepoPage(repos: currentRepos, hasNextPage: false)),
            .completed(10)
        ])
        service.fetchReposHandler = { username, page, _, _ in
            switch (username, page) {
            case ("apple", 1):
                return .just(RepoPage(repos: [Repo.mock(id: 1, name: "AppleRepo")], hasNextPage: true))
            case ("apple", 2):
                return oldPage.asSingle()
            case ("microsoft", 1):
                return newPage.asSingle()
            default:
                XCTFail("Unexpected request")
                return .never()
            }
        }

        let output = makeViewModel(service: service).transform(input: makeInput(
            usernameEvents: [.next(10, "apple"), .next(900, "microsoft")],
            loadNextPageEvents: [.next(700, ())]
        ))
        let observer = scheduler.createObserver(SearchViewModel.SearchState.self)
        output.state.asObservable().subscribe(observer).disposed(by: disposeBag)

        scheduler.advanceTo(800)
        XCTAssertEqual(observer.events.last?.value.element?.isLoadingNextPage, true)

        scheduler.advanceTo(1_400)
        XCTAssertEqual(oldPage.subscriptions, [Subscription(700, 900)])
        XCTAssertEqual(service.requestedPages, [1, 2, 1])
        let current = try XCTUnwrap(observer.events.last?.value.element)
        XCTAssertEqual(current.query, "microsoft")
        XCTAssertEqual(current.repos, currentRepos)
        XCTAssertEqual(current.currentPage, 1)
        XCTAssertFalse(current.hasMorePages)
        XCTAssertFalse(current.isLoadingNextPage)

        scheduler.advanceTo(1_800)
        XCTAssertEqual(observer.events.last?.value.element, current)
    }
}

extension SearchViewModelStateTests {
    func test_searchAfterClearing_repeatsPreviousUsername() {
        let service = GitHubServiceMock()
        let output = makeViewModel(service: service).transform(input: makeInput(usernameEvents: [
            .next(10, "apple"), .next(600, ""), .next(700, "apple")
        ]))
        output.state.asObservable().subscribe().disposed(by: disposeBag)

        scheduler.start()
        XCTAssertEqual(service.fetchReposCallCount, 2)
        XCTAssertEqual(service.lastUsername, "apple")
    }

    func test_returnToPreviousUsernameBeforeDebounce_repeatsSearch() {
        let service = GitHubServiceMock()
        let output = makeViewModel(service: service).transform(input: makeInput(usernameEvents: [
            .next(10, "apple"), .next(600, "appl"), .next(700, "apple")
        ]))
        output.state.asObservable().subscribe().disposed(by: disposeBag)

        scheduler.start()
        XCTAssertEqual(service.fetchReposCallCount, 2)
        XCTAssertEqual(service.lastUsername, "apple")
    }

    func test_recentSearchesStore_keepsFiveUniqueNamesAndClearsPersistedHistory() throws {
        let suite = "RecentSearchesStoreTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = RecentSearchesStore(defaults: defaults)
        ["one", "two", "three", "four", "five", "six", " TWO ", ""].forEach(store.record)

        let restored = RecentSearchesStore(defaults: defaults)
        let observer = scheduler.createObserver([String].self)
        restored.usernames.asObservable().subscribe(observer).disposed(by: disposeBag)
        XCTAssertEqual(observer.events.last?.value.element, ["TWO", "six", "five", "four", "three"])

        restored.clear()
        XCTAssertEqual(observer.events.last?.value.element, [])
        let cleared = RecentSearchesStore(defaults: defaults)
        cleared.usernames.asObservable().subscribe(observer).disposed(by: disposeBag)
        XCTAssertEqual(observer.events.last?.value.element, [])
    }

    func test_recentSearches_recordsOnlySuccessfulSearches() throws {
        let suite = "RecentSearchesStoreTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let service = GitHubServiceMock()
        service.fetchReposHandler = { username, _, _, _ in
            username == "missing" ? .error(GitHubServiceError.userNotFound) : .just(RepoPage(repos: [], hasNextPage: false))
        }
        let viewModel = SearchViewModel(
            service: service,
            recentSearchesStore: RecentSearchesStore(defaults: defaults),
            scheduler: scheduler,
            debounceInterval: .milliseconds(400)
        )
        let output = viewModel.transform(input: makeInput(usernameEvents: [.next(10, "apple"), .next(600, "missing")]))
        let observer = scheduler.createObserver([String].self)
        output.state.asObservable().subscribe().disposed(by: disposeBag)
        output.recentSearches.asObservable().subscribe(observer).disposed(by: disposeBag)

        scheduler.start()
        XCTAssertEqual(observer.events.last?.value.element, ["apple"])
    }

}

extension SearchViewModelStateTests {
    func test_recentSearches_removesOnlyMatchingNameAndPersists() throws {
        let suite = "RecentSearchesStoreTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = RecentSearchesStore(defaults: defaults)
        ["apple", "swift", "github"].forEach(store.record)

        store.remove(" SWIFT ")
        var names: [String] = []
        let subscription = RecentSearchesStore(defaults: defaults).usernames.drive(onNext: { names = $0 })
        defer { subscription.dispose() }
        XCTAssertEqual(names, ["github", "apple"])
    }
}
