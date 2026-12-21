//
//  AppLaunchEnvironment.swift
//  GithubSearch
//
//  Created by Ula on 03/04/2026.
//

import Foundation
import RxSwift

enum AppLaunchEnvironment {

    private enum Key {
        static let uiTestScenario = "UI_TEST_SCENARIO"
        static let repositoryInsightsProxyURL = "RepositoryInsightsProxyURL"
    }

    static func makeSavedStore() -> SavedRepositoriesStore {
        #if DEBUG
        if let suite = ProcessInfo.processInfo.environment["UI_TEST_SAVED_SUITE"],
           let defaults = UserDefaults(suiteName: suite) {
            return SavedRepositoriesStore(defaults: defaults)
        }
        #endif
        return SavedRepositoriesStore()
    }

    static func makeGitHubService() -> GitHubServiceType {
        guard let scenario = UITestScenario(rawValue: ProcessInfo.processInfo.environment[Key.uiTestScenario] ?? "") else {
            return makeDefaultGitHubService()
        }

        return makeDebuggableService(wrapping: UITestGitHubService(scenario: scenario))
    }

    static func makeRepositoryInsightsService(
        bundle: Bundle = .main,
        environment: [String: String] = ProcessInfo.processInfo.environment
    ) -> RepositoryInsightsServicing {
        #if DEBUG
        if environment["REPOSITORY_INSIGHTS_MODE"] != "proxy" {
            return DebugRepositoryInsightsService()
        }
        #endif
        guard let endpointValue = bundle.object(forInfoDictionaryKey: Key.repositoryInsightsProxyURL) as? String,
              let endpoint = URL(string: endpointValue.trimmingCharacters(in: .whitespacesAndNewlines)),
              endpoint.scheme?.lowercased() == "https",
              endpoint.host != nil else {
            return UnavailableRepositoryInsightsService()
        }
        return RepositoryInsightsProxyService(endpoint: endpoint)
    }

    private static func makeDefaultGitHubService() -> GitHubServiceType {
        makeDebuggableService(wrapping: GitHubService())
    }

    private static func makeDebuggableService(wrapping service: GitHubServiceType) -> GitHubServiceType {
        #if DEBUG
        // DEBUG-only service decoration keeps forced debug responses out of
        // SearchViewModel and compiles away entirely in Release builds.
        return DebugGitHubService(wrappedService: service)
        #else
        return service
        #endif
    }
}

private enum UITestScenario: String {
    case success
    case empty
    case offline
    case detailsSparse
    case detailsSectionFailure
}

private final class UITestGitHubService: GitHubServiceType {

    private let scenario: UITestScenario

    init(scenario: UITestScenario) {
        self.scenario = scenario
    }

    func fetchRepos(username: String, page: Int, perPage: Int, sort: SearchSort) -> Single<RepoPage> {
        switch scenario {
        case .success, .detailsSparse, .detailsSectionFailure:
            return .just(RepoPage(
                repos: [
                    Repo(
                        id: 101,
                        name: "ios-github-search",
                        fullName: "\(username)/ios-github-search",
                        description: "UI test repository for the main search flow.",
                        stargazersCount: 42,
                        forksCount: 7,
                        openIssuesCount: 2,
                        watchersCount: 10,
                        language: scenario == .detailsSparse ? nil : "Swift",
                        htmlUrl: URL(string: "https://github.com/\(username)/ios-github-search")!,
                        updatedAt: GitHubDateParser.date(from: "2026-04-03T12:30:00Z"),
                        topics: scenario == .detailsSparse ? [] : ["ios", "github-api"],
                        defaultBranch: "main",
                        license: RepoLicense(name: "MIT License", spdxId: "MIT"),
                        owner: RepoOwner(login: username, avatarUrl: nil)
                    )
                ],
                hasNextPage: false
            ))
        case .offline:
            return .error(URLError(.notConnectedToInternet))
        case .empty:
            return .just(RepoPage(repos: [], hasNextPage: false))
        }
    }

    func fetchLanguages(owner: String, repo: String, forceRefresh: Bool) -> Single<[RepositoryLanguage]> {
        guard scenario != .offline else { return .error(URLError(.notConnectedToInternet)) }
        guard scenario != .detailsSparse else { return .just([]) }
        return .just([
            RepositoryLanguage(name: "Swift", bytes: 900, percentage: 90),
            RepositoryLanguage(name: "Ruby", bytes: 100, percentage: 10)
        ])
    }

    func fetchReadme(owner: String, repo: String, forceRefresh: Bool) -> Single<RepositoryReadme?> {
        guard scenario != .offline, scenario != .detailsSectionFailure else {
            return .error(URLError(.notConnectedToInternet))
        }
        guard scenario != .detailsSparse else { return .just(nil) }
        return .just(RepositoryReadme(text: """
        # iOS GitHub Search

        UI test repository detail preview.

        This fixture keeps the detail screen deterministic during UI tests.

        Full README final paragraph.
        """))
    }

    func fetchLatestRelease(owner: String, repo: String) -> Single<RepositoryRelease?> {
        guard scenario != .offline else { return .error(URLError(.notConnectedToInternet)) }
        guard scenario != .detailsSparse else { return .just(nil) }
        return .just(RepositoryRelease(
            name: "Version 1.0",
            tagName: "v1.0",
            publishedAt: GitHubDateParser.date(from: "2026-04-05T10:00:00Z"),
            body: "Initial UI test release."
        ))
    }
}
