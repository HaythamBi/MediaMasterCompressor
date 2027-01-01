import Foundation
import SwiftUI
import Photos

/// View model for the home view
@MainActor
class HomeViewModel: ObservableObject {
    /// The list of media items
    @Published var mediaItems: [MediaItem] = []
    
    /// The current filter for media types
    @Published var mediaTypeFilter: MediaTypeFilter = .all {
        didSet {
            if oldValue != mediaTypeFilter {
                // Cancel any existing load task and start a new one
                cancelCurrentLoadTask()
                loadMediaForCurrentFilter()
            }
        }
    }
    
    /// The currently selected album (nil means all photos)
    @Published var selectedAlbum: PhotoAlbum? = nil {
        didSet {
            if oldValue?.identifier != selectedAlbum?.identifier {
                // Cancel any existing load task and start a new one
                cancelCurrentLoadTask()
                loadMediaForCurrentFilter()
            }
        }
    }
    
    /// Minimum file size filter in MB (0 = no filter)
    @Published var minimumSizeMB: Double = 0.0 {
        didSet {
            if oldValue != minimumSizeMB {
                // Use debounced filtering instead of immediate reload
                debounceSizeFilter()
            }
        }
    }
    
    /// All loaded media items (unfiltered by size)
    private var allLoadedMediaItems: [MediaItem] = []
    
    /// Debounce timer for size filter
    private var sizeFilterDebounceTimer: Timer?
    
    /// Whether media is currently loading
    @Published var isLoading = false
    
    /// Whether batch selection is in progress
    @Published var isBatchSelecting = false
    
    /// Progress of batch selection (0.0 to 1.0)
    @Published var batchSelectionProgress: Double = 0.0
    
    /// Status message for batch selection
    @Published var batchSelectionStatus: String = ""
    
    /// The photo library service
    private let photoLibraryService = PhotoLibraryService.shared
    private let imageManager = PHCachingImageManager()
    private var previousPreheatRect = CGRect.zero
    
    // Define a standard thumbnail size
    private let thumbnailSize = CGSize(width: 200, height: 200)
    private let thumbnailContentMode: PHImageContentMode = .aspectFill
    private var thumbnailRequestOptions: PHImageRequestOptions = {
        let options = PHImageRequestOptions()
        options.deliveryMode = .opportunistic
        options.resizeMode = .fast
        options.isNetworkAccessAllowed = true
        return options
    }()
    
    // Track if media has been loaded at least once
    private var initialLoadCompleted = false
    
    // Task for cancellation support
    private var currentLoadTask: Task<Void, Never>? = nil
    private var batchSelectionTask: Task<Void, Never>? = nil
    
    // Batch size for processing large selections
    private let batchSize = 100
    
    /// Whether the app has permission to access the photo library
    var hasPhotoLibraryPermission: Bool {
        return photoLibraryService.hasPhotoLibraryPermission
    }
    
    /// The selected media items
    @Published private(set) var selectedItems: [MediaItem] = []
    
    /// The number of selected photos
    var selectedPhotosCount: Int {
        return selectedItems.reduce(0) { count, item in
            return count + (item.isVideo ? 0 : 1)
        }
    }
    
    /// The number of selected videos
    var selectedVideosCount: Int {
        return selectedItems.reduce(0) { count, item in
            return count + (item.isVideo ? 1 : 0)
        }
    }
    
    /// Cancel the current loading task if one exists
    private func cancelCurrentLoadTask() {
        currentLoadTask?.cancel()
        currentLoadTask = nil
    }
    
    /// Cancel any active batch selection task
    func cancelBatchSelection() {
        batchSelectionTask?.cancel()
        batchSelectionTask = nil
        isBatchSelecting = false
        batchSelectionProgress = 0.0
        batchSelectionStatus = ""
    }
    
    /// Debounce size filter changes to prevent excessive reloading
    private func debounceSizeFilter() {
        sizeFilterDebounceTimer?.invalidate()
        sizeFilterDebounceTimer = Timer.scheduledTimer(withTimeInterval: 0.3, repeats: false) { [weak self] _ in
            Task { @MainActor in
                self?.applySizeFilter()
            }
        }
    }
    
    /// Apply size filter to already loaded media items
    private func applySizeFilter() {
        let filteredItems: [MediaItem]
        if minimumSizeMB > 0 {
            let minimumSizeBytes = Int64(minimumSizeMB * 1024 * 1024)
            filteredItems = allLoadedMediaItems.filter { $0.originalSize >= minimumSizeBytes }
        } else {
            filteredItems = allLoadedMediaItems
        }
        
        mediaItems = filteredItems
        updateSelectedItems([])
    }
    
    /// Start selecting all media items in batches to maintain UI responsiveness
    func startBatchSelection() {
        // Cancel any existing batch selection
        cancelBatchSelection()
        
        // Set initial state
        isBatchSelecting = true
        batchSelectionProgress = 0.0
        batchSelectionStatus = "Preparing to select all media..."
        
        let totalItems = mediaItems.count
        
        // Create a new background task for batch processing
        batchSelectionTask = Task { [weak self] in
            guard let self = self else { return }
            
            // Process items in batches
            var processedCount = 0
            
            for batchStart in stride(from: 0, to: totalItems, by: self.batchSize) {
                if Task.isCancelled {
                    await MainActor.run {
                        self.isBatchSelecting = false
                    }
                    return
                }
                
                let batchEnd = min(batchStart + self.batchSize, totalItems)
                let currentBatchSize = batchEnd - batchStart
                
                await MainActor.run {
                    self.batchSelectionStatus = "Selecting items \(processedCount+1) to \(batchEnd) of \(totalItems)..."
                    
                    for i in batchStart..<batchEnd {
                        if !self.mediaItems[i].isSelected {
                            let item = self.mediaItems[i]
                            let mutableItem = item
                            mutableItem.isSelected = true
                            self.mediaItems[i] = mutableItem
                        }
                    }
                    
                    processedCount += currentBatchSize
                    self.batchSelectionProgress = Double(processedCount) / Double(totalItems)
                }
                
                if batchEnd < totalItems {
                    try? await Task.sleep(nanoseconds: 10_000_000) // 10ms
                }
            }
            
            await MainActor.run {
                self.batchSelectionStatus = "Selection complete!"
                self.batchSelectionProgress = 1.0
                
                self.updateSelectedItems(self.mediaItems.filter { $0.isSelected })
                
                Task { 
                    try? await Task.sleep(nanoseconds: 500_000_000) // 0.5s
                    if !Task.isCancelled {
                        self.isBatchSelecting = false
                    }
                }
            }
        }
    }
    
    /// Reload media from the photo library only if it hasn't been loaded before
    func reloadMedia() {
        if !initialLoadCompleted {
            loadMediaForCurrentFilter()
        }
    }
    
    /// Force reload media regardless of previous loading state
    func forceReloadMedia() {
        cancelCurrentLoadTask()
        loadMediaForCurrentFilter()
    }
    
    /// Load media for the current filter with proper cancellation support
    private func loadMediaForCurrentFilter() {
        cancelCurrentLoadTask()
        isLoading = true
        
        currentLoadTask = Task {
            if let album = selectedAlbum {
                let albumItems = await photoLibraryService.fetchMediaFromAlbum(album)
                let items: [MediaItem]
                
                switch mediaTypeFilter {
                case .all:
                    items = albumItems
                case .photos:
                    items = albumItems.filter { !$0.isVideo }
                case .videos:
                    items = albumItems.filter { $0.isVideo }
                case .screenshots:
                    items = albumItems.filter { !$0.isVideo && $0.asset.mediaSubtypes.contains(.photoScreenshot) }
                case .favorites:
                    items = albumItems.filter { $0.asset.isFavorite }
                }
                
                if Task.isCancelled {
                    await MainActor.run { self.isLoading = false }
                    return
                }
                
                await MainActor.run {
                    self.allLoadedMediaItems = items
                    self.applySizeFilter()
                    self.isLoading = false
                    self.initialLoadCompleted = true
                    self.updateSelectedItems([])
                    self.fetchAndCacheThumbnails(for: self.mediaItems)
                }
            } else {
                var accumulatedItems: [MediaItem] = []
                
                var filterMediaType: PHAssetMediaType? = nil
                var filterSubtypes: PHAssetMediaSubtype? = nil
                var filterOptions: PHFetchOptions? = nil
                
                switch mediaTypeFilter {
                case .all:
                    break
                case .photos:
                    filterMediaType = .image
                case .videos:
                    filterMediaType = .video
                case .screenshots:
                    filterMediaType = .image
                    filterSubtypes = .photoScreenshot
                case .favorites:
                    let favoriteOptions = PHFetchOptions()
                    favoriteOptions.predicate = NSPredicate(format: "isFavorite == YES")
                    favoriteOptions.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
                    filterOptions = favoriteOptions
                }
                
                await photoLibraryService.fetchMediaPaginated(
                    for: filterMediaType,
                    subtypes: filterSubtypes,
                    options: filterOptions,
                    batchSize: 200
                ) { [weak self] batchItems, totalCount in
                    guard let self = self else { return }
                    accumulatedItems.append(contentsOf: batchItems)
                    
                    self.allLoadedMediaItems = accumulatedItems
                    self.applySizeFilter()
                    
                    if accumulatedItems.count >= totalCount {
                        self.isLoading = false
                        self.initialLoadCompleted = true
                    }
                    
                    self.updateSelectedItems([])
                    self.fetchAndCacheThumbnails(for: batchItems)
                }
                
                if Task.isCancelled {
                    await MainActor.run { self.isLoading = false }
                    return
                }
                
                await MainActor.run {
                    self.isLoading = false
                    self.initialLoadCompleted = true
                }
            }
        }
    }
    
    /// Fetches thumbnails for the given media items and starts caching them.
    private func fetchAndCacheThumbnails(for items: [MediaItem]) {
        guard !items.isEmpty else { return }
        
        let assetsToCache = items.map { $0.asset }
        imageManager.startCachingImages(for: assetsToCache,
                                        targetSize: thumbnailSize,
                                        contentMode: thumbnailContentMode,
                                        options: thumbnailRequestOptions)
        
        for item in items {
            imageManager.requestImage(for: item.asset,
                                      targetSize: thumbnailSize,
                                      contentMode: thumbnailContentMode,
                                      options: thumbnailRequestOptions) { [weak item] image, info in
                Task {
                    await MainActor.run {
                        guard let currentItem = item else { return }
                        currentItem.thumbnail = image
                    }
                }
            }
        }
    }

    /// Update the selected items list
    func updateSelectedItems(_ items: [MediaItem]) {
        selectedItems = items
    }
    
    deinit {
        imageManager.stopCachingImagesForAllAssets()
        sizeFilterDebounceTimer?.invalidate()
        _ = Task { [weak self] in
            if let strongSelf = self {
                await MainActor.run {
                    strongSelf.cancelCurrentLoadTask()
                    strongSelf.cancelBatchSelection()
                }
            }
        }
    }
    
    /// Updates the cached assets based on the current media items.
    func updateCachedAssets() {
        // Reserved for future use — fetchAndCacheThumbnails handles initial load caching.
    }
}
