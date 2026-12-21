---
name: ship-feature
description: Manually invoked GithubSearch workflow. Choose and implement one user-facing feature, open its pull request, and delegate review and merge to a second agent.
---

# Ship one feature

Start only when the user explicitly invokes this workflow. Each invocation covers one feature in `urszulawiertel/GithubSearch`. It ends with a merged PR or a precise blocker. A retry of an interrupted run resumes the same PR.

## Author

1. Verify the origin and GitHub write access. Fetch main, read AGENTS.md and the relevant project skills, and inspect current features, recent merged PRs and open work. Use an isolated worktree based on origin/main. Preserve the user's uncommitted changes.
2. Choose one improvement using the portfolio criteria below. Confirm it is missing or incomplete in the current code and does not duplicate open work. Write down the user benefit and an observable acceptance criterion. Implement it when there is a worthwhile candidate. Keep CI, permissions and deployment outside the scope of a self-selected feature.
3. Implement and test the behavior using the existing UIKit, RxSwift and XCTest conventions. Push a dedicated feature branch and open one PR against main. Include the acceptance criterion, the changes and the actual test results. Keep track of the PR number and head commit. On retry, find the existing branch and PR before creating either.
4. Delegate to a separate reviewer agent with the repository, PR number and acceptance criterion. Give it the reviewer instructions below. Let it examine the actual diff independently. If it finds a blocker or the feature breaks CI, fix it on the same branch and request review of the new commit. If independent review is unavailable, leave the PR open.

## Portfolio selection

- Start with a concrete user situation and inspect how the current screen handles it. Favor changes that can be demonstrated on a simulator in 30 seconds and reveal a product or technical decision worth discussing in an interview.
- Show UIKit and RxSwift design through coherent behavior. Refining an existing screen is a complete feature.
- Never restore copy actions removed at the user's request. Keep related improvements in one PR instead of splitting them by button, field or sort option.
- When adding a screen action, explain why the user needs it at that location. If no worthwhile candidate remains, end the series even if usage remains.
- For visual changes, capture comparable before and after simulator screenshots and attach them to the PR. Include the same representative states in both sets so the reviewer can assess the screen.
- For sparse repository details, compare a complete repository, one without topics, languages and README, and one with a failed section request. Keep empty responses distinct from failures and account for open changes to the screen.

## Reviewer and merge

1. Work only on the PR opened by this invocation. Verify the base is main in this repository. Read the full diff at the current head SHA, relevant surrounding code, tests and acceptance criterion. Check regressions specific to the changed flow, including cancellation, pagination, PL/EN text and accessibility where applicable. Leave a review comment identifying the reviewed SHA and any actionable findings. Both agents may share one GitHub account, so use a comment to record the verdict.
2. Return blocking findings to the author. A new head invalidates the previous review. If main has advanced since the last integration test, ask the author to bring the branch up to date and repeat review and CI.
3. Wait for the GitHub Actions pull request run of .github/workflows/ios.yml for this PR and current head. Verify the test job completed with conclusion success. A missing, pending, skipped, cancelled or failed job is not a pass. Check other applicable required checks, branch rules and unresolved change requests. Do not waive checks or use administrator overrides.
4. Only after your independent review passes and CI succeeds, merge the reviewed revision with `gh pr merge <number> --repo urszulawiertel/GithubSearch --squash --match-head-commit <reviewed-sha>`. If the head changes or GitHub refuses, recheck the PR and address the cause. Verify GitHub reports MERGED. Report the feature, PR URL, reviewed commit, CI result and final merge state. Stop after this PR.
