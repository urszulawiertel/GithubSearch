//
//  RepoReleaseView.swift
//  GithubSearch
//
//  Created by Ula on 07/07/2026.
//

import UIKit
import SnapKit

final class RepoReleaseView: UIView {
    let openReleaseButton = UIButton(type: .system)

    private let contentStackView = UIStackView()
    private let titleLabel = UILabel()
    private let skeletonStackView = UIStackView()
    private let nameLabel = UILabel()
    private let publishedLabel = UILabel()
    private let notesLabel = UILabel()
    private let messageLabel = UILabel()
    private let expandButton = UIButton(type: .system)
    private var state: RepoDetailsViewModel.ReleaseSectionState?
    private var isExpanded = false

    override init(frame: CGRect) {
        super.init(frame: frame)

        setupHierarchy()
        setupLayout()
        setupStyles()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    func render(_ state: RepoDetailsViewModel.ReleaseSectionState) {
        self.state = state
        if state.fullNotesText == nil {
            isExpanded = false
        }
        isHidden = !state.isLoading && state.titleText == nil && state.message == L10n.RepoDetails.releaseEmptyMessage
        skeletonStackView.isHidden = !state.isLoading

        openReleaseButton.isHidden = state.isLoading || state.titleText == nil
        nameLabel.text = state.titleText
        nameLabel.isHidden = state.titleText == nil || state.isLoading

        if let publishedText = state.publishedText {
            publishedLabel.text = "\(L10n.RepoDetails.releasePublishedTitle): \(publishedText)"
            publishedLabel.isHidden = state.isLoading
        } else {
            publishedLabel.text = nil
            publishedLabel.isHidden = true
        }

        updateNotes()
        notesLabel.isHidden = state.notesPreviewText == nil || state.isLoading
        messageLabel.text = state.message
        messageLabel.textColor = state.isError ? .systemRed : .secondaryLabel
        messageLabel.isHidden = state.message == nil
    }

    private func updateNotes() {
        notesLabel.text = isExpanded ? state?.fullNotesText : state?.notesPreviewText
        expandButton.isHidden = state?.fullNotesText == nil
        expandButton.setTitle(
            isExpanded ? L10n.RepoDetails.collapseReleaseNotes : L10n.RepoDetails.expandReleaseNotes,
            for: .normal
        )
    }
}

private extension RepoReleaseView {
    func setupHierarchy() {
        addSubview(contentStackView)
        contentStackView.addArrangedSubview(titleLabel)
        contentStackView.addArrangedSubview(skeletonStackView)
        contentStackView.addArrangedSubview(nameLabel)
        contentStackView.addArrangedSubview(publishedLabel)
        contentStackView.addArrangedSubview(notesLabel)
        contentStackView.addArrangedSubview(expandButton)
        contentStackView.addArrangedSubview(openReleaseButton)
        contentStackView.addArrangedSubview(messageLabel)
    }

    func setupLayout() {
        contentStackView.snp.makeConstraints {
            $0.edges.equalToSuperview().inset(RepoDetailsSectionStyle.cardInset)
        }
    }

    func setupStyles() {
        RepoDetailsSectionStyle.configureCard(self)
        RepoDetailsSectionStyle.configureSectionTitle(titleLabel, text: L10n.RepoDetails.releaseSectionTitle)
        RepoDetailsSectionStyle.configureCardStack(contentStackView)
        RepoDetailsSectionStyle.configureSkeletonStack(skeletonStackView, lineCount: 3)

        nameLabel.font = .preferredFont(forTextStyle: .headline)
        nameLabel.numberOfLines = 0
        nameLabel.accessibilityIdentifier = "repoDetails.releaseNameLabel"

        publishedLabel.font = .preferredFont(forTextStyle: .subheadline)
        publishedLabel.textColor = .secondaryLabel
        publishedLabel.numberOfLines = 0
        publishedLabel.accessibilityIdentifier = "repoDetails.releasePublishedLabel"

        RepoDetailsSectionStyle.configureBodyLabel(notesLabel, identifier: "repoDetails.releaseNotesLabel")
        notesLabel.textColor = .secondaryLabel
        expandButton.isHidden = true
        expandButton.contentHorizontalAlignment = .leading
        expandButton.titleLabel?.font = .preferredFont(forTextStyle: .body)
        expandButton.titleLabel?.adjustsFontForContentSizeCategory = true
        expandButton.accessibilityIdentifier = "repoDetails.expandReleaseNotes"
        expandButton.snp.makeConstraints { $0.height.greaterThanOrEqualTo(44).priority(999) }
        expandButton.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            self.isExpanded.toggle()
            self.updateNotes()
        }, for: .touchUpInside)
        openReleaseButton.setTitle(L10n.RepoDetails.openLatestRelease, for: .normal)
        openReleaseButton.contentHorizontalAlignment = .leading
        openReleaseButton.titleLabel?.font = .preferredFont(forTextStyle: .body)
        openReleaseButton.titleLabel?.adjustsFontForContentSizeCategory = true
        openReleaseButton.titleLabel?.numberOfLines = 0
        openReleaseButton.titleLabel?.lineBreakMode = .byWordWrapping
        openReleaseButton.accessibilityIdentifier = "repoDetails.openLatestRelease"
        openReleaseButton.isHidden = true
        openReleaseButton.snp.makeConstraints { $0.height.greaterThanOrEqualTo(44).priority(999) }
        RepoDetailsSectionStyle.configureSectionMessage(messageLabel, identifier: "repoDetails.releaseMessageLabel")
    }
}
