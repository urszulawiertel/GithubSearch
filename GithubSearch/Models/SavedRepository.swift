import Foundation

struct SavedRepository: Codable, Equatable {
    let id: Int
    let fullName: String
    let description: String?
    let language: String?
    let stargazersCount: Int

    // Older bookmarks contain only the fields needed by the list.
    private let name: String?
    private let htmlUrl: URL?
    private let forksCount: Int?
    private let openIssuesCount: Int?
    private let watchersCount: Int?
    private let updatedAt: Date?
    private let topics: [String]?
    private let defaultBranch: String?
    private let license: RepoLicense?
    private let owner: RepoOwner?

    init(repo: Repo) {
        id = repo.id
        fullName = repo.fullName
        description = repo.description
        language = repo.language
        stargazersCount = repo.stargazersCount
        name = repo.name
        htmlUrl = repo.htmlUrl
        forksCount = repo.forksCount
        openIssuesCount = repo.openIssuesCount
        watchersCount = repo.watchersCount
        updatedAt = repo.updatedAt
        topics = repo.topics
        defaultBranch = repo.defaultBranch
        license = repo.license
        owner = repo.owner
    }

    var repository: Repo? {
        guard let url = htmlUrl ?? URL(string: "https://github.com")?.appendingPathComponent(fullName) else {
            return nil
        }
        return Repo(
            id: id,
            name: name ?? fullName.split(separator: "/").last.map(String.init) ?? fullName,
            fullName: fullName,
            description: description,
            stargazersCount: stargazersCount,
            forksCount: forksCount ?? 0,
            openIssuesCount: openIssuesCount ?? 0,
            watchersCount: watchersCount ?? 0,
            language: language,
            htmlUrl: url,
            updatedAt: updatedAt,
            topics: topics ?? [],
            defaultBranch: defaultBranch,
            license: license,
            owner: owner
        )
    }
}
