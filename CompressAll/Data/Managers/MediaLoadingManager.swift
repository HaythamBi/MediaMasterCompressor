import Foundation
import Photos

/// Manages loading of media items from the photo library
@MainActor
class MediaLoadingManager {
    /// The photo library service
    private let photoLibraryService = PhotoLibraryService.shared
    
    /// The caching manager
    private let cachingManager = MediaCachingManager()
    
    /// Whether media is currently loading
    @Published var isLoading = false
    
    /// Track if media has been loaded at least once
    private var initialLoadCompleted = false
    
    /// Task for cancellation support
    private var currentLoadTask: Task<Void, Never>? = nil
    
    /// Initialize with default settings
    init() {
        // Any initialization if needed
    }
    
    /// Cancel the current loading task if one exists
    func cancelCurrentLoadTask() {
        currentLoadTask?.cancel()
        currentLoadTask = nil
    }
    
    /// Check if the app has permission to access the photo library
    var hasPhotoLibraryPermission: Bool {
        return photoLibraryService.hasPhotoLibraryPermission
    }
    
    /// Reload media from the photo library only if it hasn't been loaded before
    func reloadMedia(filter: MediaTypeFilter, onComplete: @escaping ([MediaItem]) -> Void) {
        if !initialLoadCompleted {
            loadMediaForFilter(filter, onComplete: onComplete)
        }
    }
    
    /// Force reload media regardless of previous loading state
    func forceReloadMedia(filter: MediaTypeFilter, onComplete: @escaping ([MediaItem]) -> Void) {
        cancelCurrentLoadTask()
        loadMediaForFilter(filter, onComplete: onComplete)
    }
    
    /// Clean up resources
    func cleanup() {
        cancelCurrentLoadTask()
        cachingManager.stopCaching()
    }
    
    /// Load media for the specified filter with proper cancellation support
    private func loadMediaForFilter(_ filter: MediaTypeFilter, onComplete: @escaping ([MediaItem]) -> Void) {
        guard !isLoading else { return }
        
        isLoading = true
        // Reset previously cached assets
        cachingManager.stopCaching()
        
        // Create a new task for loading media
        currentLoadTask = Task { [weak self] in
            guard let self = self, !Task.isCancelled else { return }
            
            // Create a continuation to get the result asynchronously
            let items = await withCheckedContinuation { (continuation: CheckedContinuation<[MediaItem], Never>) in
                // Check for cancellation before starting the fetch
                if Task.isCancelled {
                    continuation.resume(returning: [])
                    return
                }
                
                let completion: ([MediaItem]) -> Void = { fetchedItems in
                    continuation.resume(returning: fetchedItems)
                }
                
                switch filter {
                case .all:
                    self.photoLibraryService.fetchAllMedia(completion: completion)
                case .photos:
                    self.photoLibraryService.fetchPhotos(completion: completion)
                case .videos:
                    self.photoLibraryService.fetchVideos(completion: completion)
                }
            }
            
            // Check for cancellation after the fetch
            guard !Task.isCancelled else { return }
            
            // Update the UI on the main actor
            await MainActor.run {
                self.isLoading = false
                self.initialLoadCompleted = true
                self.cachingManager.updateCachedAssets(for: items)
                
                // Trigger thumbnail loading for each item
                items.forEach { item in
                    if item.thumbnail == nil {
                        item.loadThumbnail { _ in }
                    }
                }
                
                // Return the loaded items
                onComplete(items)
            }
        }
    }
}