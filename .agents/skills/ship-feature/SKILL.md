---
name: ship-feature
description: Manually invoked GithubSearch workflow. Choose and implement one user-facing feature, open its pull request, and delegate review and merge to a second agent.
---

# Ship one feature

Start only when the user explicitly invokes this workflow. Each invocation covers one feature in `urszulawiertel/GithubSearch`. It ends with a merged PR or a precise blocker. A retry of an interrupted run resumes the same PR.

## Author

1. Verify the origin and GitHub write access. Fetch main, read AGENTS.md and the relevant project skills, and inspect current features, recent merged PRs and open work. Use an isolated worktree based on origin/main. Preserve the user's uncommitted changes.
2. Choose a small improvement to an actual user journey. Confirm it is missing in the code and does not duplicate an open PR. Write down the user benefit and an observable acceptance criterion. Implement immediately. Keep CI, agent instructions, permissions and deployment outside the scope of a self-selected feature.
3. Implement and test the behavior using the existing UIKit, RxSwift and XCTest conventions. Push a dedicated feature branch and open one PR against main. Include the acceptance criterion, the changes and the actual test results. Keep track of the PR number and head commit. On retry, find the existing branch and PR before creating either.
4. Delegate to a separate reviewer agent with the repository, PR number and acceptance criterion. Give it the reviewer instructions below. Let it examine the actual diff independently. If it finds a blocker or the feature breaks CI, fix it on the same branch and request review of the new commit. If independent review is unavailable, leave the PR open.

## Reviewer and merge

1. Work only on the PR opened by this invocation. Verify the base is main in this repository. Read the full diff at the current head SHA, relevant surrounding code, tests and acceptance criterion. Check regressions specific to the changed flow, including cancellation, pagination, PL/EN text and accessibility where applicable. Leave a review comment identifying the reviewed SHA and any actionable findings. Both agents may share one GitHub account, so use a comment to record the verdict.
2. Return blocking findings to the author. A new head invalidates the previous review. If main has advanced since the last integration test, ask the author to bring the branch up to date and repeat review and CI.
3. Wait for the GitHub Actions pull request run of .github/workflows/ios.yml for this PR and current head. Verify the test job completed with conclusion success. A missing, pending, skipped, cancelled or failed job is not a pass. Check other applicable required checks, branch rules and unresolved change requests. Do not waive checks or use administrator overrides.
4. Only after your independent review passes and CI succeeds, merge the reviewed revision with `gh pr merge <number> --repo urszulawiertel/GithubSearch --squash --match-head-commit <reviewed-sha>`. If the head changes or GitHub refuses, recheck the PR and address the cause. Verify GitHub reports MERGED. Report the feature, PR URL, reviewed commit, CI result and final merge state. Stop after this PR.
