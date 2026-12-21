//
//  SearchCoordinator.swift
//  GithubSearch
//
//  Created by Ula on 19/02/2026.
//

import UIKit
import RxSwift
import RxCocoa

final class SearchCoordinator: NavigationCoordinator {

    private var childCoordinators: [Coordinator] = []
    private let disposeBag = DisposeBag()
    private let savedStore: SavedRepositoriesStore
    private let githubService: GitHubServiceType
    private let repositoryInsightsService: RepositoryInsightsServicing

    init(
        navigationController: UINavigationController,
        savedStore: SavedRepositoriesStore = AppLaunchEnvironment.makeSavedStore(),
        githubService: GitHubServiceType = AppLaunchEnvironment.makeGitHubService(),
        repositoryInsightsService: RepositoryInsightsServicing = AppLaunchEnvironment.makeRepositoryInsightsService()
    ) {
        self.savedStore = savedStore
        self.githubService = githubService
        self.repositoryInsightsService = repositoryInsightsService
        super.init(navigationController: navigationController)
    }

    override func start() {
        let viewModel = SearchViewModel(service: githubService, recentSearchesStore: RecentSearchesStore())
        let viewController = SearchViewController(viewModel: viewModel)

        viewController.onSavedSelected
            .subscribe(onNext: { [weak self] in
                self?.showSavedRepositories()
            })
            .disposed(by: disposeBag)

        viewController.onRepoSelected
            .subscribe(onNext: { [weak self] repo in
                self?.showRepoDetails(repo: repo)
            })
            .disposed(by: disposeBag)

        #if DEBUG
        // DEBUG-only route to the debug menu. This subscription and destination
        // view controller are removed from Release builds by the compiler.
        viewController.onDebugSelected
            .subscribe(onNext: { [weak self] in
                self?.showDebugMenu()
            })
            .disposed(by: disposeBag)
        #endif

        navigationController.setViewControllers([viewController], animated: false)
    }

    private func showSavedRepositories() {
        guard navigationController.transitionCoordinator == nil else { return }
        let viewModel = SavedRepositoriesViewModel(store: savedStore)
        let controller = SavedRepositoriesViewController(viewModel: viewModel)
        controller.onRepoSelected = { [weak self] repo in
            self?.showRepoDetails(repo: repo)
        }
        navigationController.pushViewController(controller, animated: true)
    }

    private func showRepoDetails(repo: Repo) {
        guard navigationController.transitionCoordinator == nil else { return }
        let coordinator = RepoDetailsCoordinator(
            navigationController: navigationController,
            repo: repo,
            savedStore: savedStore,
            githubService: githubService,
            repositoryInsightsService: repositoryInsightsService
        )
        coordinator.onFinish = { [weak self, weak coordinator] in
            guard let self, let coordinator else { return }
            self.removeChildCoordinator(coordinator)
        }
        childCoordinators.append(coordinator)
        coordinator.start()
    }

    private func removeChildCoordinator(_ coordinator: Coordinator) {
        childCoordinators.removeAll { $0 === coordinator }
    }

    #if DEBUG
    private func showDebugMenu() {
        navigationController.pushViewController(DebugViewController(), animated: true)
    }
    #endif
}
