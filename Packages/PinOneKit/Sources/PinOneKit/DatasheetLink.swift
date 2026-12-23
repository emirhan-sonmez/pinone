import Foundation

public enum DatasheetLink {
    public static func url(from rawURL: String, page: Int?) -> URL? {
        guard let baseURL = URL(string: rawURL),
              let scheme = baseURL.scheme?.lowercased(),
              scheme == "https" || scheme == "http" else {
            return nil
        }
        return url(from: baseURL, page: page)
    }

    public static func url(from baseURL: URL, page: Int?) -> URL {
        guard let page, page >= 1 else {
            return baseURL
        }
        guard var components = URLComponents(url: baseURL, resolvingAgainstBaseURL: false) else {
            return baseURL
        }
        if let existingFragment = components.fragment, !existingFragment.isEmpty {
            return baseURL
        }
        components.fragment = "page=\(page)"
        return components.url ?? baseURL
    }
}
