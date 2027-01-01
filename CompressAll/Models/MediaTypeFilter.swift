import Foundation

/// Filter for media types
enum MediaTypeFilter: CaseIterable {
    case all
    case photos
    case videos
    case screenshots
    case favorites
    
    var displayName: String {
        switch self {
        case .all: return "All"
        case .photos: return "Photos"
        case .videos: return "Videos"
        case .screenshots: return "Screenshots"
        case .favorites: return "Favorites"
        }
    }
}
