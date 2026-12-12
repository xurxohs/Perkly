// Небольшие ответы API, которые в Perkly iOS лежат в других сервисах.
import Foundation

struct EmptyResponse: Decodable {}

struct UploadResponse: Codable {
    let url: String
    let thumbnailUrl: String?
}
