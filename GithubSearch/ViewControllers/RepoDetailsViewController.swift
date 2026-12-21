//
//  RepoDetailsViewController.swift
//  GithubSearch
//
//  Created by Ula on 19/02/2026.
//

import UIKit
import RxSwift
import RxCocoa
import SafariServices

final class RepoDetailsViewController: UIViewController {

    private let detailsView = RepoDetailsView()
    private let disposeBag = DisposeBag()
    private let viewModel: RepoDetailsViewModel
    private let imageLoader: ImageLoading
    private var avatarTask: ImageLoadingTask?
    private var currentAvatarURL: URL?
    private let loadDetailsRelay = PublishRelay<Bool>()
    private let topicSelectedRelay = PublishRelay<String>()
    private let viewClosedRelay = PublishRelay<Void>()
    var onFinish: (() -> Void)?
    var onTopicSelected: ((String) -> Void)?
    var onOwnerProfileSelected: ((URL) -> Void)?

    // MARK: - Init

    init(viewModel: RepoDetailsViewModel, imageLoader: ImageLoading = ImageLoader.shared) {
        self.viewModel = viewModel
        self.imageLoader = imageLoader
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    // MARK: - Lifecycle

    override func loadView() {
        view = detailsView
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        setupSaveButton()
        setupShareButton()
        setAvatarPlaceholder()
        setupBindings()
        loadDetails(forceRefresh: false)
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)

        if isMovingFromParent || isBeingDismissed {
            onFinish?()
        }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)

        if isMovingFromParent || isBeingDismissed {
            viewClosedRelay.accept(())
        }
    }

    deinit {
        avatarTask?.cancel()
    }

    // MARK: - Setup

    private func setupShareButton() {
        let button = UIBarButtonItem(barButtonSystemItem: .action, target: nil, action: nil)
        button.accessibilityLabel = L10n.RepoDetails.shareButtonTitle
        button.accessibilityIdentifier = "repoDetails.share"
        navigationItem.rightBarButtonItems = [navigationItem.rightBarButtonItem, button].compactMap { $0 }

        button.rx.tap
            .subscribe(onNext: { [weak self, weak button] in
                guard let self, let button else { return }
                let activity = UIActivityViewController(
                    activityItems: [self.viewModel.repositoryURL],
                    applicationActivities: nil
                )
                activity.popoverPresentationController?.barButtonItem = button
                self.present(activity, animated: true)
            })
            .disposed(by: disposeBag)
    }

    private func setupSaveButton() {
        let button = UIBarButtonItem()
        button.accessibilityIdentifier = "repoDetails.toggleSaved"
        navigationItem.rightBarButtonItem = button
        button.rx.tap
            .subscribe(onNext: { [weak self] in
                self?.viewModel.toggleSaved()
            })
            .disposed(by: disposeBag)

        viewModel.isSaved
            .drive(onNext: { [weak button] saved in
                button?.image = UIImage(systemName: saved ? "bookmark.fill" : "bookmark")
                button?.accessibilityLabel = saved ? L10n.Saved.remove : L10n.Saved.save
            })
            .disposed(by: disposeBag)
    }

    private func setupBindings() {
        let input = RepoDetailsViewModel.Input(
            openOnGitHubTapped: detailsView.openOnGitHubButton.rx.tap.asSignal(),
            loadDetails: loadDetailsRelay.asSignal(),
            topicSelected: topicSelectedRelay.asSignal(),
            generateInsightsTapped: detailsView.repositoryInsightsView.generateButton.rx.tap.asSignal(),
            viewClosed: viewClosedRelay.asSignal()
        )

        let output = viewModel.transform(input: input)

        detailsView.refreshControl.rx.controlEvent(.valueChanged)
            .subscribe(onNext: { [weak self] in
                self?.loadDetails(forceRefresh: true)
            })
            .disposed(by: disposeBag)

        detailsView.openReleaseButton.rx.tap
            .subscribe(onNext: { [weak self] in
                guard let self else { return }
                self.present(SFSafariViewController(url: self.viewModel.latestReleaseURL), animated: true)
            })
            .disposed(by: disposeBag)

        detailsView.ownerProfileButton.isHidden = viewModel.ownerProfileURL == nil
        detailsView.ownerProfileButton.rx.tap
            .subscribe(onNext: { [weak self] in
                guard let self, let url = self.viewModel.ownerProfileURL else { return }
                self.onOwnerProfileSelected?(url)
            })
            .disposed(by: disposeBag)

        detailsView.copyFullNameButton.isHidden = viewModel.fullName == nil
        detailsView.copyFullNameButton.rx.tap
            .subscribe(onNext: { [weak self] in
                guard let self, let name = self.viewModel.fullName else { return }
                UIPasteboard.general.string = name
                self.detailsView.copyFullNameButton.setTitle(L10n.RepoDetails.fullNameCopied, for: .normal)
                UIAccessibility.post(notification: .announcement, argument: L10n.RepoDetails.fullNameCopied)
            })
            .disposed(by: disposeBag)

        detailsView.copyDefaultBranchButton.isHidden = viewModel.defaultBranch == nil
        detailsView.copyDefaultBranchButton.rx.tap
            .subscribe(onNext: { [weak self] in
                guard let self, let branch = self.viewModel.defaultBranch else { return }
                UIPasteboard.general.string = branch
                self.detailsView.copyDefaultBranchButton.setTitle(L10n.RepoDetails.defaultBranchCopied, for: .normal)
                UIAccessibility.post(notification: .announcement, argument: L10n.RepoDetails.defaultBranchCopied)
            })
            .disposed(by: disposeBag)

        detailsView.copyCloneURLButton.rx.tap
            .subscribe(onNext: { [weak self] in
                guard let self else { return }
                UIPasteboard.general.url = self.viewModel.cloneURL
                self.detailsView.copyCloneURLButton.setTitle(L10n.RepoDetails.cloneURLCopied, for: .normal)
                UIAccessibility.post(notification: .announcement, argument: L10n.RepoDetails.cloneURLCopied)
            })
            .disposed(by: disposeBag)

        detailsView.onTopicSelected = { [weak self] topic in
            self?.topicSelectedRelay.accept(topic)
        }

        output.state
            .drive(onNext: { [weak self] state in
                guard let self else { return }
                self.detailsView.render(state)
                self.updateAvatarImage(
                    with: state.avatarURL,
                    accessibilityLabel: state.avatarAccessibilityLabel
                )

                if !state.languagesSection.isLoading,
                   !state.readmeSection.isLoading,
                   !state.releaseSection.isLoading {
                    self.detailsView.endRefreshing()
                }
            })
            .disposed(by: disposeBag)

        output.openRepoURL
            .emit(onNext: { [weak self] url in
                guard let self else { return }
                let safariViewController = SFSafariViewController(url: url)
                self.present(safariViewController, animated: true)
            })
            .disposed(by: disposeBag)

        output.topicSelected
            .emit(onNext: { [weak self] topic in
                self?.onTopicSelected?(topic)
            })
            .disposed(by: disposeBag)
    }

    private func loadDetails(forceRefresh: Bool) {
        loadDetailsRelay.accept(forceRefresh)
    }

    private func updateAvatarImage(with url: URL?, accessibilityLabel: String) {
        detailsView.avatarImageView.accessibilityLabel = accessibilityLabel

        guard currentAvatarURL != url else { return }

        avatarTask?.cancel()
        avatarTask = nil
        currentAvatarURL = url
        setAvatarPlaceholder()

        guard let url else { return }

        avatarTask = imageLoader.loadImage(from: url) { [weak self] image in
            guard let self, self.currentAvatarURL == url else { return }

            defer { self.avatarTask = nil }

            guard let image else {
                self.setAvatarPlaceholder()
                return
            }

            AvatarImagePresenter.applyLoadedImage(image, to: self.detailsView.avatarImageView)
        }
    }

    private func setAvatarPlaceholder() {
        AvatarImagePresenter.applyPlaceholder(
            to: detailsView.avatarImageView,
            symbolName: "person.crop.square",
            pointSize: 28,
            weight: .regular
        )
    }
}
