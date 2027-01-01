import Foundation
// UIKit import is problematic, but UIColor is used. Assuming it's available in the broader project context.
// If 'No such module UIKit' errors persist, this needs to be addressed at the project level.
#if canImport(UIKit)
import UIKit
#endif

/// App-wide constants
struct AppConstants {
    /// The app name
    static let appName = "CompressAll"
    
    /// The app version
    static var appVersion: String {
        return Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
    }
    
    /// The app build number
    static var buildNumber: String {
        return Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
    }
    
    /// UI constants
    struct UI {
        /// The default corner radius
        static let cornerRadius: CGFloat = 12.0
        
        /// The default padding
        static let defaultPadding: CGFloat = 16.0
        
        /// The default animation duration
        static let animationDuration: Double = 0.3
        
        /// Colors
        struct Colors {
            /// The primary color
            static let primary = UIColor(red: 0.2, green: 0.5, blue: 0.9, alpha: 1.0)
            
            /// The secondary color
            static let secondary = UIColor(red: 0.9, green: 0.3, blue: 0.3, alpha: 1.0)
            
            /// The background color
            static let background = UIColor.systemBackground
            
            /// The text color
            static let text = UIColor.label
        }
    }
    
    /// File constants
    struct Files {
        /// The temporary directory for compressed files
        static let tempDirectoryName = "CompressAllTemp"
        
        /// The supported image file extensions
        static let supportedImageExtensions = ["jpg", "jpeg", "png", "heic"]
        
        /// The supported video file extensions
        static let supportedVideoExtensions = ["mov", "mp4", "m4v"]
    }
    
    /// Notification names
    struct Notifications {
        /// Posted when compression is complete
        static let compressionComplete = Notification.Name("compressionComplete")
        
        /// Posted when settings are changed
        static let settingsChanged = Notification.Name("settingsChanged")

        /// Posted when the system issues a memory warning
        static let didReceiveMemoryWarning = Notification.Name("didReceiveMemoryWarning")
    }
    
    /// User defaults keys
    struct UserDefaultsKeys {
        /// The compression quality key
        static let compressionQuality = "compressionQuality"
        
        /// The use HEVC key
        static let useHEVC = "useHEVC"
        
        /// The preserve metadata key
        static let preserveMetadata = "preserveMetadata"
        
        /// The delete originals key
        static let deleteOriginals = "deleteOriginals"
        
        /// The notify on completion key
        static let notifyOnCompletion = "notifyOnCompletion"
    }
}