import Foundation

public struct GitHubReleases: Sendable {
    /// Owner and name, such as `apple/swift`.
    public let repository: String

    public init(repository: String) {
        self.repository = repository
    }

    public var projectPage: URL { URL(string: "https://github.com/\(repository)")! }
    public var latestPage: URL { projectPage.appending(path: "releases/latest") }

    /// Returns `nil` when nothing has been released.
    public func latestTag() async throws -> String? {
        let url = URL(string: "https://api.github.com/repos/\(repository)/releases/latest")!
        var request = URLRequest(url: url, timeoutInterval: 15)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        let (data, response) = try await URLSession(configuration: .ephemeral).data(for: request)
        switch (response as? HTTPURLResponse)?.statusCode {
        case 200: return try JSONDecoder().decode(Release.self, from: data).tagName
        case 404: return nil
        default: throw URLError(.badServerResponse)
        }
    }

    private struct Release: Decodable {
        let tagName: String

        enum CodingKeys: String, CodingKey {
            case tagName = "tag_name"
        }
    }
}
