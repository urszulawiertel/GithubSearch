//
//  SearchViewController.swift
//  GithubSearch
//
//  Created by Ula on 16/02/2026.
//

import UIKit
import SnapKit
import RxSwift
import RxCocoa

final class SearchViewController: UIViewController {

    private enum Constants {
        static let estimatedRowHeight: CGFloat = 104
        static let searchTextFieldAccessibilityIdentifier = "search.usernameField"
        static let resultsTableAccessibilityIdentifier = "search.resultsTable"
        static let emptyStateAccessibilityIdentifier = "search.emptyStateLabel"
        static let userNotFoundAccessibilityIdentifier = "search.userNotFoundPlaceholder"
        static let placeholderHorizontalInset: CGFloat = 32
    }

    let onSavedSelected = PublishRelay<Void>()
    let onRepoSelected = PublishRelay<Repo>()
    #if DEBUG
    /// DEBUG-only navigation event for the debug menu. Release builds do not
    /// expose this relay or the button that triggers it.
    let onDebugSelected = PublishRelay<Void>()
    #endif

    private let disposeBag = DisposeBag()
    private let viewModel: SearchViewModel

    fileprivate let resultsTableView = UITableView(frame: .zero, style: .plain)
    fileprivate let activityIndicatorView = UIActivityIndicatorView(style: .medium)
    fileprivate let emptyStateLabel = UILabel()
    fileprivate let userNotFoundPlaceholderView = SearchPlaceholderView()

    private let loadingVisibleAreaLayoutGuide = UILayoutGuide()
    private let searchController = UISearchController(searchResultsController: nil)
    private let sortChangedRelay = PublishRelay<SearchSort>()
    private let recentSearchSelected = PublishRelay<String>()
    private let recentSearchButton = UIBarButtonItem(
        image: UIImage(systemName: "clock.arrow.circlepath"),
        style: .plain,
        target: nil,
        action: nil
    )
    private lazy var sortBarButtonItem = UIBarButtonItem(
        title: L10n.Search.sortButtonTitle,
        image: nil,
        primaryAction: nil,
        menu: makeSortMenu(selectedSort: .bestMatch)
    )

    init(viewModel: SearchViewModel) {
        self.viewModel = viewModel
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = L10n.Search.navigationTitle
        view.backgroundColor = .systemBackground

        setupSearch()
        setupNavigationBar()
        setupUI()
        setupLayout()
        setupBindings()
    }

    private func setupSearch() {
        navigationItem.searchController = searchController
        navigationItem.hidesSearchBarWhenScrolling = false

        searchController.obscuresBackgroundDuringPresentation = false
        searchController.hidesNavigationBarDuringPresentation = false
        searchController.searchBar.placeholder = L10n.Search.usernamePlaceholder
        searchController.searchBar.searchTextField.accessibilityIdentifier = Constants.searchTextFieldAccessibilityIdentifier
        definesPresentationContext = true
    }

    private func setupNavigationBar() {
        let savedButton = UIBarButtonItem(
            image: UIImage(systemName: "bookmark"),
            style: .plain,
            target: nil,
            action: nil
        )
        savedButton.accessibilityIdentifier = "search.saved"
        savedButton.accessibilityLabel = L10n.Saved.title
        savedButton.rx.tap.bind(to: onSavedSelected).disposed(by: disposeBag)
        navigationItem.leftBarButtonItem = savedButton

        recentSearchButton.accessibilityLabel = L10n.Search.recentSearches
        recentSearchButton.accessibilityIdentifier = "search.recent"
        recentSearchButton.isEnabled = false

        #if DEBUG
        // DEBUG-only navigation item that is compiled out of Release builds.
        let debugBarButtonItem = UIBarButtonItem(
            title: "Debug",
            style: .plain,
            target: nil,
            action: nil
        )
        debugBarButtonItem.rx.tap
            .bind(to: onDebugSelected)
            .disposed(by: disposeBag)
        navigationItem.rightBarButtonItems = [sortBarButtonItem, recentSearchButton, debugBarButtonItem]
        #else
        navigationItem.rightBarButtonItems = [sortBarButtonItem, recentSearchButton]
        #endif
    }

    private func setupUI() {
        resultsTableView.register(RepositoryCell.self, forCellReuseIdentifier: RepositoryCell.reuseID)
        resultsTableView.rowHeight = UITableView.automaticDimension
        resultsTableView.estimatedRowHeight = Constants.estimatedRowHeight
        resultsTableView.separatorStyle = .singleLine
        resultsTableView.keyboardDismissMode = .onDrag
        resultsTableView.tableFooterView = UIView()
        resultsTableView.accessibilityIdentifier = Constants.resultsTableAccessibilityIdentifier

        emptyStateLabel.numberOfLines = 0
        emptyStateLabel.textAlignment = .center
        emptyStateLabel.textColor = .secondaryLabel
        emptyStateLabel.isHidden = true
        emptyStateLabel.accessibilityIdentifier = Constants.emptyStateAccessibilityIdentifier

        emptyStateLabel.frame = resultsTableView.bounds
        emptyStateLabel.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        resultsTableView.backgroundView = emptyStateLabel

        view.addLayoutGuide(loadingVisibleAreaLayoutGuide)
        view.addSubview(resultsTableView)

        userNotFoundPlaceholderView.isHidden = true
        userNotFoundPlaceholderView.accessibilityIdentifier = Constants.userNotFoundAccessibilityIdentifier
        view.addSubview(userNotFoundPlaceholderView)

        activityIndicatorView.hidesWhenStopped = true
        activityIndicatorView.stopAnimating()
        view.addSubview(activityIndicatorView)

        view.bringSubviewToFront(activityIndicatorView)
    }

    private func setupLayout() {
        resultsTableView.snp.makeConstraints {
            $0.edges.equalTo(view.safeAreaLayoutGuide)
        }

        loadingVisibleAreaLayoutGuide.snp.makeConstraints {
            $0.top.leading.trailing.equalTo(resultsTableView)
            $0.bottom.equalTo(view.keyboardLayoutGuide.snp.top)
        }

        activityIndicatorView.snp.makeConstraints {
            $0.centerX.equalToSuperview()
            $0.centerY.equalTo(loadingVisibleAreaLayoutGuide.snp.centerY)
        }

        userNotFoundPlaceholderView.snp.makeConstraints {
            $0.center.equalTo(loadingVisibleAreaLayoutGuide.snp.center)
            $0.leading.greaterThanOrEqualTo(view.safeAreaLayoutGuide)
                .offset(Constants.placeholderHorizontalInset)
            $0.trailing.lessThanOrEqualTo(view.safeAreaLayoutGuide)
                .inset(Constants.placeholderHorizontalInset)
        }
    }

    private func setupBindings() {
        let loadNextPageRelay = PublishRelay<Void>()
        let retryRelay = PublishRelay<Void>()
        let queryText = Observable.merge(
            searchController.searchBar.rx.text.orEmpty.asObservable(),
            recentSearchSelected.asObservable()
        )

        let input = SearchViewModel.Input(
            username: queryText,
            sortChanged: sortChangedRelay.asObservable(),
            loadNextPage: loadNextPageRelay.asObservable(),
            retry: retryRelay.asObservable()
        )

        let output = viewModel.transform(input: input)

        output.state
            .drive(rx.searchState)
            .disposed(by: disposeBag)

        output.recentSearches
            .drive(onNext: { [weak self] usernames in
                self?.updateRecentSearchMenu(usernames)
            })
            .disposed(by: disposeBag)

        output.alertMessage
            .emit(onNext: { [weak self] message in
                self?.showErrorAlert(message: message, onRetry: { retryRelay.accept(()) })
            })
            .disposed(by: disposeBag)

        output.state
            .map(\.repos)
            .distinctUntilChanged()
            .drive(resultsTableView.rx.items(
                cellIdentifier: RepositoryCell.reuseID,
                cellType: RepositoryCell.self
            )) { _, repo, cell in
                cell.configure(with: repo)
            }
            .disposed(by: disposeBag)

        resultsTableView.rx.modelSelected(Repo.self)
            .bind(to: onRepoSelected)
            .disposed(by: disposeBag)

        resultsTableView.rx.itemSelected
            .subscribe(onNext: { [weak self] indexPath in
                self?.resultsTableView.deselectRow(at: indexPath, animated: true)
            })
            .disposed(by: disposeBag)

        resultsTableView.rx.didScroll
            .withLatestFrom(output.state.asObservable()) { [weak self] _, state -> Void? in
                guard let self else {
                    return nil
                }

                let thresholdOffset = max(
                    self.resultsTableView.contentSize.height - (self.resultsTableView.bounds.height * 1.5),
                    0
                )

                guard self.resultsTableView.contentOffset.y >= thresholdOffset,
                      !state.repos.isEmpty,
                      state.hasMorePages,
                      !state.isLoadingNextPage else {
                    return nil
                }
                return ()
            }
            .compactMap { $0 }
            .bind(to: loadNextPageRelay)
            .disposed(by: disposeBag)
    }

    fileprivate func showErrorAlert(message: String, onRetry: @escaping () -> Void) {
        if let alertController = presentedViewController as? UIAlertController {
            alertController.message = message
            return
        }

        let alertController = UIAlertController(
            title: L10n.Common.errorTitle,
            message: message,
            preferredStyle: .alert
        )
        alertController.addAction(UIAlertAction(title: L10n.Common.retryButton, style: .default) { [weak alertController] _ in
            alertController?.dismiss(animated: true, completion: onRetry)
        })
        alertController.addAction(UIAlertAction(title: L10n.Common.okButton, style: .cancel))
        present(alertController, animated: true)
    }

    fileprivate func updateSortMenu(selectedSort: SearchSort) {
        sortBarButtonItem.menu = makeSortMenu(selectedSort: selectedSort)
    }

    private func updateRecentSearchMenu(_ usernames: [String]) {
        recentSearchButton.isEnabled = !usernames.isEmpty
        let searches = usernames.map { username in
            UIAction(title: username) { [weak self] _ in
                self?.searchController.searchBar.text = username
                self?.recentSearchSelected.accept(username)
            }
        }
        let clear = UIAction(title: L10n.Search.clearRecentSearches, attributes: .destructive) { [weak self] _ in
            self?.viewModel.clearRecentSearches()
        }
        let remove = UIMenu(title: L10n.Search.removeRecentSearch, children: usernames.map { username in
            UIAction(title: username, attributes: .destructive) { [weak self] _ in
                self?.viewModel.removeRecentSearch(username)
            }
        })
        recentSearchButton.menu = UIMenu(title: L10n.Search.recentSearches, children: searches + [remove, clear])
    }

    private func makeSortMenu(selectedSort: SearchSort) -> UIMenu {
        UIMenu(
            title: "",
            children: SearchSort.allCases.map { sort in
                UIAction(
                    title: sort.title,
                    state: sort == selectedSort ? .on : .off
                ) { [weak self] _ in
                    self?.sortChangedRelay.accept(sort)
                }
            }
        )
    }
}

// MARK: - Rx Bindings
private extension Reactive where Base: SearchViewController {

    var searchState: Binder<SearchViewModel.SearchState> {
        Binder(base) { viewController, state in
            viewController.view.bringSubviewToFront(viewController.activityIndicatorView)
            viewController.updateSortMenu(selectedSort: state.selectedSort)

            switch state.phase {
            case .loading:
                viewController.emptyStateLabel.isHidden = true
                viewController.userNotFoundPlaceholderView.isHidden = true
                viewController.resultsTableView.isHidden = true
                viewController.activityIndicatorView.startAnimating()

            case let .prompt(message), let .empty(message):
                viewController.activityIndicatorView.stopAnimating()
                viewController.userNotFoundPlaceholderView.isHidden = true
                viewController.emptyStateLabel.text = message
                viewController.emptyStateLabel.isHidden = false
                viewController.resultsTableView.isHidden = false

            case .userNotFound:
                viewController.activityIndicatorView.stopAnimating()
                viewController.emptyStateLabel.text = nil
                viewController.emptyStateLabel.isHidden = true
                viewController.resultsTableView.isHidden = true
                viewController.userNotFoundPlaceholderView.isHidden = false

            case .idle, .results, .failure:
                viewController.activityIndicatorView.stopAnimating()
                viewController.emptyStateLabel.text = nil
                viewController.emptyStateLabel.isHidden = true
                viewController.userNotFoundPlaceholderView.isHidden = true
                viewController.resultsTableView.isHidden = false
            }
        }
    }
}
