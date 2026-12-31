import CoreGraphics
import Foundation

public enum NoteAppearance: String, Codable, CaseIterable, Sendable {
    case clear
    case mistBlue
    case lavender
    case warmYellow
    case graphite
}

public struct NoteWindowPreferences: Codable, Equatable, Sendable {
    public var frame: CGRect
    public var appearance: NoteAppearance
    public var opacity: Double
    public var isPinned: Bool
    public var autoHide: Bool
    public var bookmarkTop: CGFloat?

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        self.init(frame: try values.decode(CGRect.self, forKey: .frame),
                  appearance: try values.decode(NoteAppearance.self, forKey: .appearance),
                  opacity: try values.decode(Double.self, forKey: .opacity),
                  isPinned: try values.decode(Bool.self, forKey: .isPinned),
                  autoHide: try values.decodeIfPresent(Bool.self, forKey: .autoHide) ?? false,
                  bookmarkTop: try values.decodeIfPresent(CGFloat.self, forKey: .bookmarkTop))
    }

    public init(
        frame: CGRect,
        appearance: NoteAppearance,
        opacity: Double,
        isPinned: Bool,
        autoHide: Bool = false,
        bookmarkTop: CGFloat? = nil
    ) {
        self.frame = frame
        self.appearance = appearance
        self.opacity = opacity.isFinite ? min(max(opacity, 0), 1.0) : 1
        self.isPinned = isPinned
        self.autoHide = autoHide
        self.bookmarkTop = bookmarkTop
    }
}

public final class NotePreferencesStore: @unchecked Sendable {
    private let defaults: UserDefaults
    private let storageKey: String

    public init(
        defaults: UserDefaults = .standard,
        storageKey: String = "noteWindowPreferences"
    ) {
        self.defaults = defaults
        self.storageKey = storageKey
    }

    public static func key(documentID: UUID, fileURL: URL?) -> String {
        if let fileURL {
            return "file:\(fileURL.standardizedFileURL.path)"
        }
        return "document:\(documentID.uuidString)"
    }

    public func save(_ preferences: NoteWindowPreferences, for key: String) {
        var values = loadValues()
        values[key] = preferences
        guard let data = try? JSONEncoder().encode(values) else {
            return
        }
        defaults.set(data, forKey: storageKey)
    }

    public func load(for key: String) -> NoteWindowPreferences? {
        loadValues()[key]
    }

    public func remove(for key: String) {
        var values = loadValues()
        values.removeValue(forKey: key)
        guard let data = try? JSONEncoder().encode(values) else {
            return
        }
        defaults.set(data, forKey: storageKey)
    }

    private func loadValues() -> [String: NoteWindowPreferences] {
        guard let data = defaults.data(forKey: storageKey) else {
            return [:]
        }
        return (try? JSONDecoder().decode([String: NoteWindowPreferences].self, from: data)) ?? [:]
    }
}
