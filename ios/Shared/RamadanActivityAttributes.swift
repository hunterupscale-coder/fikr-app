import ActivityKit
import Foundation

/// The Ramadan Live Activity: the next iftar or suhoor time, and today's juz.
@available(iOS 16.1, *)
struct RamadanActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        /// Day of Ramadan (nil when Ramadan mode is forced on outside Ramadan).
        var day: Int?
        /// "Iftar" or "Suhoor ends".
        var label: String
        var time: Date
        /// Juz of the Ramadan khatm (nil when the khatm is off).
        var juz: Int?
        var juzProgress: Double
    }
}
