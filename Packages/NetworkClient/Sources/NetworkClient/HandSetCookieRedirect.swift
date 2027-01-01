import Foundation

public enum HandSetCookieRedirect {
    public static func allowed(_ request: URLRequest, after original: URLRequest?) -> URLRequest? {
        guard let target = request.url, let source = original?.url,
              target.host()?.lowercased() == source.host()?.lowercased(),
              [source.scheme?.lowercased(), "https"].contains(target.scheme?.lowercased())
        else { return nil }
        return request
    }
}
