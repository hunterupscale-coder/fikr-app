import Foundation

struct Reciter: Codable, Identifiable, Hashable {
    let id: Int
    let name: String
    let style: String?
    var title: String { style.map { "\(name) · \($0)" } ?? name }
}

struct AyahAudio: Codable, Hashable {
    let verse: Int
    let url: URL
}

/// Talks to Fikr's own small server (backend/, a Cloudflare Worker), which holds the
/// Quran Foundation credentials. The app never sees the client secret.
/// The server address comes from the FIKR_API_URL build setting.
@MainActor
final class RecitationService: ObservableObject {
    static let shared = RecitationService()

    /// Mishari Rashid al-Afasy (murattal) on Quran Foundation.
    static let defaultReciterID = 7

    @Published private(set) var reciters: [Reciter] = []
    @Published private(set) var lastError: String?

    let baseURL: URL? = {
        guard let raw = Bundle.main.object(forInfoDictionaryKey: "FikrAPIURL") as? String,
              !raw.trimmingCharacters(in: .whitespaces).isEmpty else { return nil }
        return URL(string: raw.trimmingCharacters(in: .whitespaces))
    }()

    var isConfigured: Bool { baseURL != nil }

    private var chapterCache: [String: [AyahAudio]] = [:]
    private let session: URLSession = {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 20
        config.requestCachePolicy = .returnCacheDataElseLoad
        return URLSession(configuration: config)
    }()

    func loadReciters() async {
        guard reciters.isEmpty, let baseURL else { return }
        struct Response: Decodable { let reciters: [Reciter] }
        do {
            let (data, response) = try await session.data(from: baseURL.appendingPathComponent("reciters"))
            try Self.check(response)
            reciters = try JSONDecoder().decode(Response.self, from: data).reciters
            lastError = nil
        } catch {
            lastError = "Couldn't load reciters. Check your connection."
        }
    }

    /// Per-ayah audio URLs for one surah and reciter (cached for this app session).
    func audio(recitation: Int, surah: Int) async throws -> [AyahAudio] {
        let key = "\(recitation)-\(surah)"
        if let cached = chapterCache[key] { return cached }
        guard let baseURL else { throw AudioError.notConfigured }
        struct Response: Decodable { let audio: [AyahAudio] }
        let url = baseURL.appendingPathComponent("audio/\(recitation)/\(surah)")
        let (data, response) = try await session.data(from: url)
        try Self.check(response)
        let files = try JSONDecoder().decode(Response.self, from: data).audio
        chapterCache[key] = files
        return files
    }

    private static func check(_ response: URLResponse) throws {
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw AudioError.server
        }
    }

    enum AudioError: LocalizedError {
        case notConfigured, server, empty
        var errorDescription: String? {
            switch self {
            case .notConfigured: return "Audio isn't set up yet."
            case .server: return "Couldn't reach the audio server. Check your connection."
            case .empty: return "No audio found for this passage."
            }
        }
    }
}
