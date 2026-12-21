import UIKit
import SnapKit
import RxSwift
import RxCocoa

final class SavedRepositoriesViewController: UIViewController {
    var onRepoSelected: ((Repo) -> Void)?

    private let cellIdentifier = "SavedRepository"
    private let viewModel: SavedRepositoriesViewModel
    private let disposeBag = DisposeBag()
    private let tableView = UITableView()
    private let emptyLabel = UILabel()
    private let sortButton = UIBarButtonItem()
    private let shareButton = UIBarButtonItem(barButtonSystemItem: .action, target: nil, action: nil)
    private let searchController = UISearchController(searchResultsController: nil)

    init(viewModel: SavedRepositoriesViewModel) {
        self.viewModel = viewModel
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = L10n.Saved.title
        sortButton.title = L10n.Search.sortButtonTitle
        shareButton.accessibilityLabel = L10n.Saved.shareList
        shareButton.accessibilityIdentifier = "saved.shareList"
        shareButton.isEnabled = false
        navigationItem.rightBarButtonItems = [sortButton, shareButton]
        searchController.obscuresBackgroundDuringPresentation = false
        searchController.hidesNavigationBarDuringPresentation = false
        searchController.searchBar.placeholder = L10n.Saved.searchPlaceholder
        navigationItem.searchController = searchController
        navigationItem.hidesSearchBarWhenScrolling = false
        definesPresentationContext = true
        view.backgroundColor = .systemBackground
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: cellIdentifier)
        view.addSubview(tableView)
        tableView.snp.makeConstraints { $0.edges.equalToSuperview() }

        emptyLabel.text = L10n.Saved.empty
        emptyLabel.accessibilityIdentifier = "saved.empty"
        emptyLabel.font = .preferredFont(forTextStyle: .body)
        emptyLabel.adjustsFontForContentSizeCategory = true
        emptyLabel.textColor = .secondaryLabel
        emptyLabel.textAlignment = .center
        emptyLabel.numberOfLines = 0
        view.addSubview(emptyLabel)
        emptyLabel.snp.makeConstraints {
            $0.centerY.equalTo(view.safeAreaLayoutGuide)
            $0.horizontalEdges.equalTo(view.safeAreaLayoutGuide).inset(32)
        }

        setupBindings()
    }

    private func updateSortMenu(selected: SavedRepositoriesViewModel.Sort) {
        let options: [(SavedRepositoriesViewModel.Sort, String)] = [
            (.recentlySaved, L10n.Saved.sortRecent),
            (.name, L10n.Saved.sortName),
            (.language, L10n.Saved.sortLanguage),
            (.forks, L10n.Saved.sortForks),
            (.stars, L10n.Search.sortStars),
            (.updated, L10n.Search.sortUpdated)
        ]
        sortButton.menu = UIMenu(children: options.map { sort, title in
            UIAction(title: title, state: sort == selected ? .on : .off) { [weak self] _ in
                self?.viewModel.setSort(sort)
            }
        })
    }

    private func setupBindings() {
        viewModel.selectedSort
            .drive(onNext: { [weak self] sort in
                self?.updateSortMenu(selected: sort)
            })
            .disposed(by: disposeBag)

        searchController.searchBar.rx.text.orEmpty
            .distinctUntilChanged()
            .subscribe(onNext: { [weak self] text in
                self?.viewModel.setQuery(text)
            })
            .disposed(by: disposeBag)

        let rows = viewModel.rows
        Driver.combineLatest(rows, viewModel.searchQuery)
            .drive(onNext: { [weak self] rows, query in
                self?.navigationItem.prompt = self?.viewModel.matchDescription(count: rows.count, query: query)
                self?.shareButton.isEnabled = !rows.isEmpty
                self?.tableView.isHidden = rows.isEmpty
                self?.emptyLabel.text = query.isEmpty ? L10n.Saved.empty : L10n.Saved.noMatches
                self?.emptyLabel.isHidden = !rows.isEmpty
            })
            .disposed(by: disposeBag)

        shareButton.rx.tap
            .withLatestFrom(rows.asObservable())
            .compactMap { [viewModel] in viewModel.shareText(for: $0) }
            .subscribe(onNext: { [weak self] text in
                guard let self else { return }
                let activity = UIActivityViewController(activityItems: [text], applicationActivities: nil)
                activity.popoverPresentationController?.barButtonItem = self.shareButton
                let presenter: UIViewController = self.searchController.isActive ? self.searchController : self
                presenter.present(activity, animated: true)
            })
            .disposed(by: disposeBag)

        rows.drive(tableView.rx.items(cellIdentifier: cellIdentifier)) { _, row, cell in
            var content = cell.defaultContentConfiguration()
            content.text = row.title
            content.textProperties.font = .preferredFont(forTextStyle: .headline)
            content.textProperties.numberOfLines = 0
            content.secondaryText = row.subtitle
            content.secondaryTextProperties.numberOfLines = 0
            content.secondaryTextProperties.color = .secondaryLabel
            cell.contentConfiguration = content
            cell.accessoryType = .disclosureIndicator
            cell.accessibilityIdentifier = "saved.repository.\(row.id)"
        }
        .disposed(by: disposeBag)

        tableView.rx.modelSelected(SavedRepositoriesViewModel.Row.self)
            .compactMap { $0.saved.repository }
            .subscribe(onNext: { [weak self] repo in
                guard let self else { return }
                if let indexPath = self.tableView.indexPathForSelectedRow {
                    self.tableView.deselectRow(at: indexPath, animated: true)
                }
                self.onRepoSelected?(repo)
            })
            .disposed(by: disposeBag)

        tableView.rx.modelDeleted(SavedRepositoriesViewModel.Row.self)
            .subscribe(onNext: { [weak self] row in
                self?.viewModel.remove(id: row.id)
            })
            .disposed(by: disposeBag)
    }
}
