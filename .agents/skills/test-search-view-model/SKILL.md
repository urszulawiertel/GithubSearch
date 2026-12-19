---
name: test-search-view-model
description: Write or review XCTest and RxTest regressions for search input, state, sorting, pagination, and stale responses in the GithubSearch SearchViewModel.
---

# Test SearchViewModel

Find the closest existing test in `GithubSearchTests/` and identify which observable behavior the requested change affects.

| Behavior | Test file |
| --- | --- |
| Debounced input, request timing, successful fetch, mapped alert text | `SearchViewModelTests.swift` |
| Visible state, missing user, connectivity failure, late response for a previous username | `SearchViewModelStateTests.swift` |
| Loading more pages, duplicate page requests, sort changes, late response for a previous sort | `SearchViewModelPaginationTests.swift` |

1. Reuse the suite's input builder and `GitHubServiceMock`. Use a stubbed page for a single response. Use `fetchReposHandler` and cold observables when two requests must finish in a specific order.
2. Subscribe to `output.state` before advancing the scheduler. Observe `output.alertMessage` as well when the scenario concerns a user-facing error. Check `fetchReposCallCount` or recorded request arguments when the number, page, or sort of service calls matters.
3. Drive input and responses with the suite's `TestScheduler`. The current fixtures use 1 ms ticks and inject a 400 ms debounce. Derive timing assertions from the interval injected by the test. For a debounce boundary, check the call count just before and just after the deadline.
4. Choose assertions that distinguish the regression. For a later-page failure, start with a successful first page whose `hasNextPage` is true, then fail page two and check both the retained repositories and the emitted alert. For a stale response, start the old request, change the username or sort, complete the new request first, then advance past the old response and check that the new results still hold.

For a coverage review, cite the existing test method and the assertion that proves the requested behavior. When asked to add a test, extend the closest suite only if the scenario is missing. Run the affected class from `GithubSearch.xcworkspace` using the shared `GithubSearch` scheme on an available iOS simulator. Report the test name and whether it ran.
