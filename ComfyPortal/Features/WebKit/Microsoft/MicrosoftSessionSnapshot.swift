import Foundation

/// Only session cookies need help surviving process termination. WebKit owns
/// persistent cookies; their expiration dates must never be rewritten here.
struct MicrosoftSessionSnapshot: Codable {
    let savedAt: Date
    let cookies: [Data]

    init(cookies: [HTTPCookie], now: Date = .now) throws {
        savedAt = now
        self.cookies = try cookies.filter { Self.shouldRestore($0, now: now) }.map { cookie in
            var properties: [String: Any] = [:]
            for (key, value) in cookie.properties ?? [:] {
                properties[key.rawValue] = (value as? URL)?.absoluteString ?? value
            }
            return try PropertyListSerialization.data(fromPropertyList: properties, format: .binary, options: 0)
        }
    }

    func restoredCookies(now: Date = .now) throws -> [HTTPCookie] {
        // Resume recent browsing sessions, not indefinitely dormant logins.
        guard now >= savedAt, now.timeIntervalSince(savedAt) < 24 * 60 * 60 else { return [] }
        return try cookies.compactMap { data in
            guard let properties = try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
                  let cookie = HTTPCookie(properties: Dictionary(uniqueKeysWithValues: properties.map {
                      (HTTPCookiePropertyKey($0.key), $0.value)
                  })),
                  Self.shouldRestore(cookie, now: now) else { return nil }
            return cookie
        }
    }

    private static func shouldRestore(_ cookie: HTTPCookie, now: Date) -> Bool {
        guard cookie.isSessionOnly, cookie.isSecure,
              cookie.expiresDate.map({ $0 > now }) ?? true else { return false }
        let domain = cookie.domain.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: "."))
        return ["login.microsoftonline.com", "login.live.com", "outlook.office.com",
                "outlook.office365.com", "outlook.live.com"].contains { host in
            domain == host
        }
    }
}
