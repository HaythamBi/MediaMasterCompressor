import Foundation
import Photos
import UIKit

/// Manages caching of media thumbnails for improved performance
@MainActor
class MediaCachingManager {
    /// The shared image manager instance
    private let imageManager = PHCachingImageManager()
    
    /// Tracking rectangle for visible content
    private var previousPreheatRect = CGRect.zero
    
    /// Initialize with default settings
    init() {
        // Any initialization if needed
    }
    
    /// Updates the cached assets based on the provided media items.
    /// - Parameter mediaItems: The items to cache thumbnails for
    func updateCachedAssets(for mediaItems: [MediaItem]) {
        guard !mediaItems.isEmpty else { return }
        
        let assets = mediaItems.map { $0.asset }
        
        // For simplicity, pre-warm the first 20-30 assets. 
        // A more sophisticated approach would be based on visible cells in a collection view.
        let assetsToPrewarm = Array(assets.prefix(30))
        
        let thumbnailSize = CGSize(width: 200, height: 200) // Example size, match with MediaItem.loadThumbnail
        
        imageManager.startCachingImages(for: assetsToPrewarm,
                                    targetSize: thumbnailSize,
                                    contentMode: .aspectFill,
                                    options: nil)
        print("Started caching images for \(assetsToPrewarm.count) assets.")
    }
    
    /// Updates the caching based on visible content
    /// - Parameter newRect: The currently visible rectangle
    func updateVisibleRectForCaching(_ newRect: CGRect) {
        // Only update if rect has changed significantly
        guard newRect.intersects(previousPreheatRect) == false || 
              abs(newRect.width - previousPreheatRect.width) > 100 || 
              abs(newRect.height - previousPreheatRect.height) > 100 else {
            return
        }
        
        previousPreheatRect = newRect
        print("Visible rect updated for caching.")
    }
    
    /// Stop caching all assets
    func stopCaching() {
        imageManager.stopCachingImagesForAllAssets()
        previousPreheatRect = .zero
    }
    
    /// Reset the caching rectangle
    func resetPreheatRect() {
        previousPreheatRect = .zero
    }
}