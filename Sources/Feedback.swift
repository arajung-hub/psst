import Foundation

/// Sends what the user typed in "의견 보내기" to the Supabase `feedback` table.
/// This is an explicit action by the user, so it does not depend on the analytics consent.
/// Only the message, the optional contact, the app version and the macOS version are sent.
final class FeedbackSender {
    static let shared = FeedbackSender()

    private struct Payload: Encodable {
        let message: String
        let contact: String?
        let source: String
        let lang: String
        let appVersion: String
        let osVersion: String

        enum CodingKeys: String, CodingKey {
            case message, contact, source, lang
            case appVersion = "app_version"
            case osVersion = "os_version"
        }
    }

    private let session = URLSession(configuration: .ephemeral)
    private let endpoint: URL?
    private let publishableKey: String

    private init() {
        let baseURL = (Bundle.main.object(forInfoDictionaryKey: "OACSupabaseURL") as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        publishableKey = (Bundle.main.object(forInfoDictionaryKey: "OACSupabasePublishableKey") as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if let url = URL(string: baseURL), !baseURL.isEmpty {
            endpoint = url.appendingPathComponent("rest").appendingPathComponent("v1").appendingPathComponent("feedback")
        } else {
            endpoint = nil
        }
    }

    var isConfigured: Bool {
        endpoint != nil && publishableKey.hasPrefix("sb_publishable_")
    }

    static func isSendable(_ message: String) -> Bool {
        let trimmed = message.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.count >= 2 && trimmed.count <= 2000
    }

    func send(message: String, contact: String?, completion: @escaping (Bool) -> Void) {
        let trimmed = message.trimmingCharacters(in: .whitespacesAndNewlines)
        guard isConfigured, let endpoint, Self.isSendable(trimmed) else {
            DispatchQueue.main.async { completion(false) }
            return
        }
        let contactValue = contact?.trimmingCharacters(in: .whitespacesAndNewlines)
        let os = ProcessInfo.processInfo.operatingSystemVersion
        let language = Locale.preferredLanguages.first?.prefix(2).lowercased() ?? "ko"
        let payload = Payload(
            message: trimmed,
            contact: (contactValue?.isEmpty ?? true) ? nil : String(contactValue!.prefix(200)),
            source: "app",
            lang: ["ko", "en", "ja"].contains(language) ? language : "ko",
            appVersion: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "unknown",
            osVersion: "\(os.majorVersion).\(os.minorVersion).\(os.patchVersion)"
        )
        guard let body = try? JSONEncoder().encode(payload) else {
            DispatchQueue.main.async { completion(false) }
            return
        }
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.httpBody = body
        request.timeoutInterval = 10
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("return=minimal", forHTTPHeaderField: "Prefer")
        request.setValue(publishableKey, forHTTPHeaderField: "apikey")
        session.dataTask(with: request) { _, response, error in
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            let succeeded = error == nil && (200..<300).contains(status)
            DispatchQueue.main.async { completion(succeeded) }
        }.resume()
    }
}
