//
//  RepoDetailsCoordinator.swift
//  GithubSearch
//
//  Created by Ula on 19/02/2026.
//

import UIKit
import SafariServices

final class RepoDetailsCoordinator: NavigationCoordinator {

    private let repo: Repo
    private let savedStore: SavedRepositoriesStore
    private let githubService: GitHubServiceType
    private let repositoryInsightsService: RepositoryInsightsServicing
    var onFinish: (() -> Void)?

    init(
        navigationController: UINavigationController,
        repo: Repo,
        savedStore: SavedRepositoriesStore,
        githubService: GitHubServiceType,
        repositoryInsightsService: RepositoryInsightsServicing
    ) {
        self.repo = repo
        self.savedStore = savedStore
        self.githubService = githubService
        self.repositoryInsightsService = repositoryInsightsService
        super.init(navigationController: navigationController)
    }

    override func start() {
        let viewModel = RepoDetailsViewModel(
            repo: repo,
            savedStore: savedStore,
            service: githubService,
            insightsService: repositoryInsightsService
        )
        let viewController = RepoDetailsViewController(viewModel: viewModel)
        viewController.onFinish = { [weak self] in
            self?.onFinish?()
        }
        viewController.onTopicSelected = { [weak self] topic in
            self?.showTopic(topic)
        }
        viewController.onOwnerProfileSelected = { [weak self] url in
            guard let self, self.navigationController.presentedViewController == nil else { return }
            self.navigationController.present(SFSafariViewController(url: url), animated: true)
        }
        navigationController.pushViewController(viewController, animated: true)
    }

    static func topicURL(for topic: String) -> URL? {
        let allowed = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyz0123456789-")
        guard (1...50).contains(topic.count), topic.unicodeScalars.allSatisfy(allowed.contains) else {
            return nil
        }
        return URL(string: "https://github.com/topics")?.appendingPathComponent(topic)
    }

    private func showTopic(_ topic: String) {
        guard let url = Self.topicURL(for: topic),
              navigationController.presentedViewController == nil else { return }
        let controller = SFSafariViewController(url: url)
        navigationController.present(controller, animated: true)
    }
}
