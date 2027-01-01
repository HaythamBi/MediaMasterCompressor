import Foundation
import SwiftUI

/// Stores user preferences for compression settings
class CompressionSettings: ObservableObject {
    /// Quality setting for compression
    @Published var quality: CompressionQuality = .medium
    
    /// Whether to use HEVC for video compression when available
    @Published var useHEVC: Bool = true
    
    /// Whether to preserve metadata during compression
    @Published var preserveMetadata: Bool = true
    
    /// Whether to delete original files after compression
    @Published var deleteOriginals: Bool = false
    
    /// Whether to keep file names the same as originals
    @Published var keepOriginalNames: Bool = true
    
    /// Whether to notify when compression is complete
    @Published var notifyOnCompletion: Bool = true
    
    /// Default initializer with standard settings
    init() {
        // Register defaults so loadSettings() doesn't overwrite init values
        // when keys don't exist yet (first launch)
        UserDefaults.standard.register(defaults: [
            Keys.quality: CompressionQuality.medium.rawValue,
            Keys.useHEVC: true,
            Keys.preserveMetadata: true,
            Keys.deleteOriginals: false,
            Keys.keepOriginalNames: true,
            Keys.notifyOnCompletion: true
        ])
    }
    
    /// Initializer with custom settings
    /// - Parameters:
    ///   - quality: The compression quality
    ///   - useHEVC: Whether to use HEVC for video
    ///   - preserveMetadata: Whether to preserve metadata
    ///   - deleteOriginals: Whether to delete original files
    init(quality: CompressionQuality, 
         useHEVC: Bool, 
         preserveMetadata: Bool, 
         deleteOriginals: Bool) {
        self.quality = quality
        self.useHEVC = useHEVC
        self.preserveMetadata = preserveMetadata
        self.deleteOriginals = deleteOriginals
    }
    
    /// Represents different quality levels for compression
    enum CompressionQuality: String, CaseIterable, Identifiable {
        case high = "High"
        case medium = "Medium"
        case low = "Low"
        
        var id: String { rawValue }
        
        /// Returns the image compression value for this quality level
        var imageCompressionValue: CGFloat {
            switch self {
            case .high:
                return 0.8
            case .medium:
                return 0.6
            case .low:
                return 0.4
            }
        }
        
        /// Returns the expected storage savings percentage for photos
        var photoSavingsPercentage: Int {
            switch self {
            case .high:
                return 30
            case .medium:
                return 50
            case .low:
                return 70
            }
        }
        
        /// Returns the expected storage savings percentage for videos
        var videoSavingsPercentage: Int {
            switch self {
            case .high:
                return 40
            case .medium:
                return 60
            case .low:
                return 80
            }
        }
        
        /// Returns an icon that represents this quality level
        var icon: String {
            switch self {
            case .high:
                return "star.fill"
            case .medium:
                return "star.leadinghalf.filled"
            case .low:
                return "star"
            }
        }
        
        /// Returns a description of this quality level
        var description: String {
            switch self {
            case .high:
                return "Minimal compression with better quality"
            case .medium:
                return "Balanced compression and quality"
            case .low:
                return "Maximum compression with smaller files"
            }
        }
        
        /// Returns the expected storage savings for this quality level
        var savingsDescription: String {
            switch self {
            case .high:
                return "Approximately 30-40% storage savings"
            case .medium:
                return "Approximately 50-60% storage savings"
            case .low:
                return "Approximately 70-80% storage savings"
            }
        }
    }
}

/// Extension to store settings in UserDefaults
extension CompressionSettings {
    /// Keys for UserDefaults storage
    private enum Keys {
        static let quality = "compressionQuality"
        static let useHEVC = "useHEVC"
        static let preserveMetadata = "preserveMetadata"
        static let deleteOriginals = "deleteOriginals"
        static let keepOriginalNames = "keepOriginalNames"
        static let notifyOnCompletion = "notifyOnCompletion"
    }
    
    /// Saves the current settings to UserDefaults
    func saveSettings() {
        UserDefaults.standard.set(quality.rawValue, forKey: Keys.quality)
        UserDefaults.standard.set(useHEVC, forKey: Keys.useHEVC)
        UserDefaults.standard.set(preserveMetadata, forKey: Keys.preserveMetadata)
        UserDefaults.standard.set(deleteOriginals, forKey: Keys.deleteOriginals)
        UserDefaults.standard.set(keepOriginalNames, forKey: Keys.keepOriginalNames)
        UserDefaults.standard.set(notifyOnCompletion, forKey: Keys.notifyOnCompletion)
    }
    
    /// Loads settings from UserDefaults
    func loadSettings() {
        if let qualityString = UserDefaults.standard.string(forKey: Keys.quality),
           let savedQuality = CompressionQuality(rawValue: qualityString) {
            quality = savedQuality
        }
        
        useHEVC = UserDefaults.standard.bool(forKey: Keys.useHEVC)
        preserveMetadata = UserDefaults.standard.bool(forKey: Keys.preserveMetadata)
        deleteOriginals = UserDefaults.standard.bool(forKey: Keys.deleteOriginals)
        keepOriginalNames = UserDefaults.standard.bool(forKey: Keys.keepOriginalNames)
        notifyOnCompletion = UserDefaults.standard.bool(forKey: Keys.notifyOnCompletion)
    }
    
    /// Resets settings to defaults
    func resetToDefaults() {
        quality = .medium
        useHEVC = true
        preserveMetadata = true
        deleteOriginals = false
        keepOriginalNames = true
        notifyOnCompletion = true
        saveSettings()
    }
}