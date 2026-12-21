//
//  RepoReadmePreviewView.swift
//  GithubSearch
//
//  Created by Ula on 07/07/2026.
//

import UIKit
import SnapKit

final class RepoReadmePreviewView: UIView {
    private let contentStackView = UIStackView()
    private let titleLabel = UILabel()
    private let skeletonStackView = UIStackView()
    private let previewLabel = UILabel()
    private let messageLabel = UILabel()
    private let expandButton = UIButton(type: .system)
    private var state: RepoDetailsViewModel.ReadmeSectionState?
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

    func render(_ state: RepoDetailsViewModel.ReadmeSectionState) {
        isHidden = !state.isLoading && !state.isError && state.previewText == nil
        self.state = state
        if state.fullText == nil {
            isExpanded = false
        }
        skeletonStackView.isHidden = !state.isLoading
        updateText()

        previewLabel.isHidden = state.previewText == nil || state.isLoading
        messageLabel.text = state.message
        messageLabel.textColor = state.isError ? .systemRed : .secondaryLabel
        messageLabel.isHidden = state.message == nil
    }

    private func updateText() {
        previewLabel.text = isExpanded ? state?.fullText : state?.previewText
        expandButton.isHidden = state?.fullText == nil
        expandButton.setTitle(
            isExpanded ? L10n.RepoDetails.collapseReadme : L10n.RepoDetails.expandReadme,
            for: .normal
        )
    }
}

private extension RepoReadmePreviewView {
    func setupHierarchy() {
        addSubview(contentStackView)
        contentStackView.addArrangedSubview(titleLabel)
        contentStackView.addArrangedSubview(skeletonStackView)
        contentStackView.addArrangedSubview(previewLabel)
        contentStackView.addArrangedSubview(messageLabel)
        contentStackView.addArrangedSubview(expandButton)
    }

    func setupLayout() {
        contentStackView.snp.makeConstraints {
            $0.edges.equalToSuperview().inset(RepoDetailsSectionStyle.cardInset)
        }
    }

    func setupStyles() {
        RepoDetailsSectionStyle.configureCard(self)
        RepoDetailsSectionStyle.configureSectionTitle(titleLabel, text: L10n.RepoDetails.readmeSectionTitle)
        RepoDetailsSectionStyle.configureCardStack(contentStackView)
        RepoDetailsSectionStyle.configureSkeletonStack(skeletonStackView, lineCount: 4)
        RepoDetailsSectionStyle.configureBodyLabel(previewLabel, identifier: "repoDetails.readmePreviewLabel")
        previewLabel.textColor = .secondaryLabel
        expandButton.isHidden = true
        expandButton.snp.makeConstraints { $0.height.greaterThanOrEqualTo(44).priority(999) }
        expandButton.contentHorizontalAlignment = .leading
        expandButton.titleLabel?.font = .preferredFont(forTextStyle: .body)
        expandButton.titleLabel?.adjustsFontForContentSizeCategory = true
        expandButton.accessibilityIdentifier = "repoDetails.expandReadme"
        expandButton.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            self.isExpanded.toggle()
            self.updateText()
        }, for: .touchUpInside)
        RepoDetailsSectionStyle.configureSectionMessage(messageLabel, identifier: "repoDetails.readmeMessageLabel")
    }
}
