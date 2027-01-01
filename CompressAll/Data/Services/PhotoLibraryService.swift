// filepath: fixed_PhotoLibraryService.swift
import Foundation
import Photos
import UIKit

/// Extension to support concurrent array operations safely in Swift 6
extension Sequence {
    func asyncMap<T>(_ transform: @escaping (Element) async -> T) async -> [T] {
        var results = [T]()
        for element in self {
            results.append(await transform(element))
        }
        return results
    }
}

/// Custom errors related to Photo Library operations
enum PhotoLibraryError: Error, LocalizedError {
    case limitedAccessRequiresConfirmation
    case unknownDeletionError
    case accessDeniedOrRestricted

    var errorDescription: String? {
        switch self {
        case .limitedAccessRequiresConfirmation:
            return "The app has limited access to your Photo Library. To delete items, you might need to grant full access or adjust your selection."
        case .unknownDeletionError:
            return "An unknown error occurred while trying to delete the photo library asset."
        case .accessDeniedOrRestricted:
            return "Access to the Photo Library is denied or restricted."
        }
    }
}

/// Service for interacting with the iOS Photos Library
class PhotoLibraryService {
    /// Shared instance for singleton access
    static let shared = PhotoLibraryService()
    
    /// Whether the app has permission to access the photo library
    var hasPhotoLibraryPermission: Bool {
        let status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        return status == .authorized || status == .limited
    }
    
    /// Private initializer for singleton
    private init() {}
    
    /// Request permission to access the photo library
    /// - Parameter completion: Closure to be called when permission status is determined
    func requestPhotoLibraryPermission(completion: @escaping (Bool) -> Void) {
        let status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        
        switch status {
        case .authorized:
            completion(true)
        case .notDetermined:
            PHPhotoLibrary.requestAuthorization(for: .readWrite) { newStatus in
                DispatchQueue.main.async {
                    completion(newStatus == .authorized || newStatus == .limited)
                }
            }
        case .denied, .restricted:
            completion(false)
        case .limited:
            // Limited access is enough for basic functionality
            completion(true)
        @unknown default:
            completion(false)
        }
    }
    
    /// Fetch all media items from the photo library
    /// - Parameter completion: Closure to be called with the fetched media items
    func fetchAllMedia(completion: @escaping ([MediaItem]) -> Void) {
        // Create fetch options
        let options = PHFetchOptions()
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        
        // Request all metadata properties to be prefetched to avoid on-demand loading
        options.includeAllBurstAssets = true
        options.includeHiddenAssets = true
        
        // Request all asset source types to load more metadata
        options.includeAssetSourceTypes = [.typeUserLibrary, .typeCloudShared]
        
        // Fetch all assets (photos and videos)
        let fetchResult = PHAsset.fetchAssets(with: options)
        
        print("Found \(fetchResult.count) assets in photo library")
        
        if fetchResult.count == 0 {
            // No photos in library
            DispatchQueue.main.async {
                completion([])
            }
            return
        }
        
        // iOS Photos framework doesn't have a direct API for prefetching all resource properties
        // We'll optimize loading by requesting asset resource properties when needed
        
        // Use Task to safely create MediaItem objects that respect actor isolation
        Task {
            // Using asyncMap for safe concurrent operation in Swift 6
            let assets = (0..<fetchResult.count).map { fetchResult.object(at: $0) }
            let mediaItems = await assets.asyncMap { asset in
                // Use the async factory method instead of direct initialization
                return await MediaItem.create(from: asset)
            }
            
            await MainActor.run {
                completion(mediaItems)
            }
        }
    }
    
    /// Fetch only photos from the photo library
    /// - Parameter completion: Closure to be called with the fetched photos
    func fetchPhotos(completion: @escaping ([MediaItem]) -> Void) {
        // Create fetch options
        let options = PHFetchOptions()
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        options.predicate = NSPredicate(format: "mediaType == %d", PHAssetMediaType.image.rawValue)
        
        // Request all metadata properties to be prefetched to avoid on-demand loading
        options.includeAllBurstAssets = true
        options.includeHiddenAssets = true
        options.includeAssetSourceTypes = [.typeUserLibrary, .typeCloudShared]
        
        // Fetch only photos
        let fetchResult = PHAsset.fetchAssets(with: .image, options: options)
        
        if fetchResult.count == 0 {
            // No photos in library
            DispatchQueue.main.async {
                completion([])
            }
            return
        }
        
        // iOS Photos framework doesn't have a direct API for prefetching all resource properties
        // We'll optimize loading by requesting asset resource properties when needed
        
        // Use Task to safely create MediaItem objects that respect actor isolation
        Task {
            // Using asyncMap for safe concurrent operation in Swift 6
            let assets = (0..<fetchResult.count).map { fetchResult.object(at: $0) }
            let mediaItems = await assets.asyncMap { asset in
                // Use the async factory method instead of direct initialization
                return await MediaItem.create(from: asset)
            }
            
            await MainActor.run {
                completion(mediaItems)
            }
        }
    }
    
    /// Fetch only videos from the photo library
    /// - Parameter completion: Closure to be called with the fetched videos
    func fetchVideos(completion: @escaping ([MediaItem]) -> Void) {
        // Create fetch options
        let options = PHFetchOptions()
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        options.predicate = NSPredicate(format: "mediaType == %d", PHAssetMediaType.video.rawValue)
        
        // Request all metadata properties to be prefetched to avoid on-demand loading
        options.includeAllBurstAssets = true
        options.includeHiddenAssets = true
        options.includeAssetSourceTypes = [.typeUserLibrary, .typeCloudShared]
        
        // Fetch only videos
        let fetchResult = PHAsset.fetchAssets(with: .video, options: options)
        
        if fetchResult.count == 0 {
            // No videos in library
            DispatchQueue.main.async {
                completion([])
            }
            return
        }
        
        // iOS Photos framework doesn't have a direct API for prefetching all resource properties
        // We'll optimize loading by requesting asset resource properties when needed
        
        // Use Task to safely create MediaItem objects that respect actor isolation
        Task {
            // Using asyncMap for safe concurrent operation in Swift 6
            let assets = (0..<fetchResult.count).map { fetchResult.object(at: $0) }
            let mediaItems = await assets.asyncMap { asset in
                // Use the async factory method instead of direct initialization
                return await MediaItem.create(from: asset)
            }
            
            await MainActor.run {
                completion(mediaItems)
            }
        }
    }
    
    /// Asynchronously fetch media items from the photo library.
    /// - Parameters:
    ///   - mediaType: The type of media to fetch (optional, defaults to all).
    ///   - subtypes: Specific subtypes to filter by (e.g., screenshots, panoramas).
    ///   - fetchOptions: Optional `PHFetchOptions` to customize the fetch query (e.g., for predicates like isFavorite).
    func fetchAllMediaAsync(for mediaType: PHAssetMediaType? = nil, subtypes: PHAssetMediaSubtype? = nil, options fetchOptions: PHFetchOptions? = nil) async -> [MediaItem] {
        let options = fetchOptions ?? PHFetchOptions()
        // Apply default sort descriptor if not already set by passed-in options
        if options.sortDescriptors == nil || options.sortDescriptors?.isEmpty == true {
            options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        }
        
        // Only set default includeHiddenAssets if not already set
        if options.includeHiddenAssets == false && fetchOptions?.includeHiddenAssets == nil { // Check if it was explicitly set to false by caller
             // If the caller didn't specify includeHiddenAssets, use our default of false.
             // If the caller DID specify it (even as false), respect that.
        } else if fetchOptions?.includeHiddenAssets == nil {
            options.includeHiddenAssets = false // Default to not including hidden assets
        }

        // Default includeAssetSourceTypes, can be overridden by fetchOptions
        if options.includeAssetSourceTypes == .typeUserLibrary && fetchOptions?.includeAssetSourceTypes == nil {
            options.includeAssetSourceTypes = [.typeUserLibrary, .typeCloudShared, .typeiTunesSynced]
        }

        var predicates: [NSPredicate] = []
        if let existingPredicate = options.predicate {
            predicates.append(existingPredicate)
        }

        if let mediaType = mediaType {
            predicates.append(NSPredicate(format: "mediaType == %d", mediaType.rawValue))
        }

        if let subtypes = subtypes, !subtypes.isEmpty { // Changed from subtypes != .none
            // PHAssetMediaSubtype is an OptionSet, so we check for individual bits.
            // This example assumes you might pass a single subtype or want to handle multiple.
            // For simplicity, this example directly uses the subtype if provided.
            // A more complex scenario might iterate through multiple subtype flags.
            predicates.append(NSPredicate(format: "(mediaSubtypes & %d) != 0", subtypes.rawValue))
        }
        
        if !predicates.isEmpty {
            if predicates.count == 1 {
                options.predicate = predicates.first
            } else {
                options.predicate = NSCompoundPredicate(andPredicateWithSubpredicates: predicates)
            }
        }

        let fetchResult = PHAsset.fetchAssets(with: options)
        
        if fetchResult.count == 0 {
            return []
        }
        
        var assets: [PHAsset] = []
        fetchResult.enumerateObjects { (asset, _, _) in
            assets.append(asset)
        }
        
        // Using asyncMap for safe concurrent operation
        let mediaItems = await assets.asyncMap { asset in
            return await MediaItem.create(from: asset)
        }
        
        return mediaItems
    }
    
    /// Paginated version of fetchAllMediaAsync that loads items in batches to reduce memory pressure.
    /// Calls `onBatchLoaded` after each batch so the UI can render incrementally.
    /// - Parameters:
    ///   - mediaType: Optional media type filter
    ///   - subtypes: Optional subtype filter
    ///   - fetchOptions: Optional fetch options
    ///   - batchSize: Number of items per batch (default 200)
    ///   - onBatchLoaded: Callback invoked on MainActor with each batch of MediaItems and total count
    func fetchMediaPaginated(
        for mediaType: PHAssetMediaType? = nil,
        subtypes: PHAssetMediaSubtype? = nil,
        options fetchOptions: PHFetchOptions? = nil,
        batchSize: Int = 200,
        onBatchLoaded: @escaping @MainActor ([MediaItem], Int) -> Void
    ) async {
        let options = fetchOptions ?? PHFetchOptions()
        if options.sortDescriptors == nil || options.sortDescriptors?.isEmpty == true {
            options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        }
        if fetchOptions?.includeHiddenAssets == nil {
            options.includeHiddenAssets = false
        }
        if options.includeAssetSourceTypes == .typeUserLibrary && fetchOptions?.includeAssetSourceTypes == nil {
            options.includeAssetSourceTypes = [.typeUserLibrary, .typeCloudShared, .typeiTunesSynced]
        }

        var predicates: [NSPredicate] = []
        if let existingPredicate = options.predicate {
            predicates.append(existingPredicate)
        }
        if let mediaType = mediaType {
            predicates.append(NSPredicate(format: "mediaType == %d", mediaType.rawValue))
        }
        if let subtypes = subtypes, !subtypes.isEmpty {
            predicates.append(NSPredicate(format: "(mediaSubtypes & %d) != 0", subtypes.rawValue))
        }
        if !predicates.isEmpty {
            if predicates.count == 1 {
                options.predicate = predicates.first
            } else {
                options.predicate = NSCompoundPredicate(andPredicateWithSubpredicates: predicates)
            }
        }

        let fetchResult = PHAsset.fetchAssets(with: options)
        let totalCount = fetchResult.count
        
        guard totalCount > 0 else { return }
        
        // Process in batches to reduce peak memory and allow incremental UI updates
        for batchStart in stride(from: 0, to: totalCount, by: batchSize) {
            if Task.isCancelled { return }
            
            let batchEnd = min(batchStart + batchSize, totalCount)
            var batchAssets: [PHAsset] = []
            batchAssets.reserveCapacity(batchEnd - batchStart)
            
            for i in batchStart..<batchEnd {
                batchAssets.append(fetchResult.object(at: i))
            }
            
            let batchItems = await batchAssets.asyncMap { asset in
                return await MediaItem.create(from: asset)
            }
            
            if Task.isCancelled { return }
            
            await onBatchLoaded(batchItems, totalCount)
            
            // Yield to let the UI breathe between batches
            if batchEnd < totalCount {
                try? await Task.sleep(nanoseconds: 5_000_000) // 5ms
            }
        }
    }

    // MARK: - Album Membership Helpers
    
    /// Fetch all albums (user-created, shared, synced, imported) that contain the given asset.
    /// Must be called **before** `performChanges` because `PHFetchRequest` cannot run inside
    /// a change block.
    private func fetchContainingAlbums(for asset: PHAsset) -> [PHAssetCollection] {
        var albums: [PHAssetCollection] = []
        var seenIdentifiers = Set<String>()
        
        // User-created and shared albums (type .album covers regular, shared, synced, imported)
        let userAlbums = PHAssetCollection.fetchAssetCollectionsContaining(
            asset, with: .album, options: nil
        )
        userAlbums.enumerateObjects { collection, _, _ in
            if seenIdentifiers.insert(collection.localIdentifier).inserted {
                albums.append(collection)
            }
        }
        
        print("[PhotoLibraryService] Asset \(asset.localIdentifier) belongs to \(albums.count) album(s): \(albums.map { $0.localizedTitle ?? "?" })")
        
        return albums
    }
    
    /// Save a compressed image to the photo library, preserving album memberships,
    /// favorites status, and metadata from the original asset.
    /// - Parameters:
    ///   - imageData: The compressed image data
    ///   - originalAsset: The original PHAsset
    /// - Throws: An error if saving fails.
    func saveCompressedImage(
        imageData: Data,
        originalAsset: PHAsset
    ) async throws {
        // Pre-fetch album memberships and favorites BEFORE the change block
        let containingAlbums = fetchContainingAlbums(for: originalAsset)
        let isFavorite = originalAsset.isFavorite
        
        print("[PhotoLibraryService] Saving compressed image. Original is in \(containingAlbums.count) album(s), isFavorite=\(isFavorite)")
        
        try await PHPhotoLibrary.shared().performChanges {
            let creationRequest = PHAssetCreationRequest.forAsset()
            creationRequest.addResource(with: .photo, data: imageData, options: nil)
            
            // Preserve metadata from original
            if let creationDate = originalAsset.creationDate {
                creationRequest.creationDate = creationDate
            }
            if let location = originalAsset.location {
                creationRequest.location = location
            }
            creationRequest.isFavorite = isFavorite
            
            // Add the new asset to all the same albums as the original
            if let placeholder = creationRequest.placeholderForCreatedAsset {
                for album in containingAlbums {
                    guard let albumChangeRequest = PHAssetCollectionChangeRequest(for: album) else {
                        continue
                    }
                    albumChangeRequest.addAssets([placeholder] as NSArray)
                }
            }
        }
    }
    
    /// Save a compressed video to the photo library, preserving album memberships,
    /// favorites status, and metadata from the original asset.
    /// - Parameters:
    ///   - videoURL: URL to the compressed video file
    ///   - originalAsset: The original PHAsset
    /// - Throws: An error if saving fails.
    func saveCompressedVideo(
        videoURL: URL,
        originalAsset: PHAsset
    ) async throws {
        // Pre-fetch album memberships and favorites BEFORE the change block
        let containingAlbums = fetchContainingAlbums(for: originalAsset)
        let isFavorite = originalAsset.isFavorite
        
        print("[PhotoLibraryService] Saving compressed video. Original is in \(containingAlbums.count) album(s), isFavorite=\(isFavorite)")
        
        try await PHPhotoLibrary.shared().performChanges {
            let creationRequest = PHAssetCreationRequest.forAsset()
            creationRequest.addResource(with: .video, fileURL: videoURL, options: nil)
            
            // Preserve metadata from original
            if let creationDate = originalAsset.creationDate {
                creationRequest.creationDate = creationDate
            }
            if let location = originalAsset.location {
                creationRequest.location = location
            }
            creationRequest.isFavorite = isFavorite
            
            // Add the new asset to all the same albums as the original
            if let placeholder = creationRequest.placeholderForCreatedAsset {
                for album in containingAlbums {
                    guard let albumChangeRequest = PHAssetCollectionChangeRequest(for: album) else {
                        continue
                    }
                    albumChangeRequest.addAssets([placeholder] as NSArray)
                }
            }
        }
    }
    
    /// Delete an asset from the photo library
    /// - Parameters:
    ///   - asset: The PHAsset to delete
    ///   - completion: Closure to be called when deletion is complete
    func deleteAsset(
        asset: PHAsset,
        completion: @escaping (Bool, Error?) -> Void
    ) {
        // This method can also be converted to async throws if desired,
        // but for now, keeping it as is since it's not directly in the critical path of the current refactor.
        // If converting:
        // func deleteAsset(asset: PHAsset) async throws {
        //     try await PHPhotoLibrary.shared().performChanges { ... }
        //     // Handle specific errors like limited access by catching and rethrowing custom errors.
        // }
        PHPhotoLibrary.shared().performChanges {
            PHAssetChangeRequest.deleteAssets([asset] as NSArray)
        } completionHandler: { success, error in
            DispatchQueue.main.async {
                if !success {
                    let status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
                    if status == .limited {
                        print("[PhotoLibraryService] Deletion failed with limited access for asset: \(asset.localIdentifier).")
                        completion(false, PhotoLibraryError.limitedAccessRequiresConfirmation)
                    } else if status == .denied || status == .restricted {
                        print("[PhotoLibraryService] Deletion failed due to denied/restricted access for asset: \(asset.localIdentifier).")
                        completion(false, PhotoLibraryError.accessDeniedOrRestricted)
                    } else {
                        print("[PhotoLibraryService] Deletion failed for asset: \(asset.localIdentifier). Error: \(error?.localizedDescription ?? "Unknown error")")
                        completion(false, error ?? PhotoLibraryError.unknownDeletionError)
                    }
                } else {
                    completion(true, nil)
                }
            }
        }
    }
    
    /// Delete multiple assets from the photo library in one batch operation
    /// - Parameters:
    ///   - assets: Array of PHAssets to delete
    ///   - completion: Closure to be called when deletion is complete.
    ///                 The error parameter will contain `PhotoLibraryError.limitedAccessRequiresConfirmation`
    ///                 or `PhotoLibraryError.accessDeniedOrRestricted` if applicable.
    func deleteAssets(
        assets: [PHAsset],
        completion: @escaping (Bool, Error?) -> Void
    ) {
        guard !assets.isEmpty else {
            DispatchQueue.main.async { completion(true, nil) }
            return
        }
        
        PHPhotoLibrary.shared().performChanges {
            PHAssetChangeRequest.deleteAssets(assets as NSArray)
        } completionHandler: { success, error in
            DispatchQueue.main.async {
                if success {
                    completion(true, nil)
                } else {
                    let status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
                    var specificError: Error? = error
                    if status == .limited {
                        print("[PhotoLibraryService] Batch deletion failed with limited access.")
                        specificError = PhotoLibraryError.limitedAccessRequiresConfirmation
                    } else if status == .denied || status == .restricted {
                        print("[PhotoLibraryService] Batch deletion failed due to denied/restricted access.")
                        specificError = PhotoLibraryError.accessDeniedOrRestricted
                    } else if error == nil {
                         print("[PhotoLibraryService] Batch deletion failed with an unknown error.")
                        specificError = PhotoLibraryError.unknownDeletionError
                    }
                    completion(false, specificError)
                }
            }
        }
    }
    
    /// Async version: Delete multiple assets from the photo library in one batch operation.
    /// Properly awaits completion so callers can sequence deletion after compression.
    /// - Parameter assets: Array of PHAssets to delete
    /// - Throws: `PhotoLibraryError` on failure
    func deleteAssetsAsync(assets: [PHAsset]) async throws {
        guard !assets.isEmpty else { return }
        
        do {
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.deleteAssets(assets as NSArray)
            }
            print("[PhotoLibraryService] Successfully deleted \(assets.count) asset(s).")
        } catch {
            let status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
            if status == .limited {
                print("[PhotoLibraryService] Batch deletion failed with limited access.")
                throw PhotoLibraryError.limitedAccessRequiresConfirmation
            } else if status == .denied || status == .restricted {
                print("[PhotoLibraryService] Batch deletion failed due to denied/restricted access.")
                throw PhotoLibraryError.accessDeniedOrRestricted
            } else {
                print("[PhotoLibraryService] Batch deletion failed. Error: \(error.localizedDescription)")
                throw error
            }
        }
    }
    
    /// Get the file size of an asset
    /// - Parameters:
    ///   - asset: The PHAsset to check
    ///   - completion: Closure to be called with the file size
    func getAssetFileSize(
        asset: PHAsset,
        completion: @escaping (Int64?) -> Void
    ) {
        let resources = PHAssetResource.assetResources(for: asset)
        if let resource = resources.first,
           let fileSize = (resource.value(forKey: "fileSize") as? NSNumber)?.int64Value {
            completion(fileSize)
        } else {
            completion(nil)
        }
    }

    /// Fetches the full-size image data for a given PHAsset.
    /// - Parameter asset: The PHAsset for which to fetch image data.
    /// - Returns: A `Result` containing the `Data` of the image or an `Error`.
    func fetchFullSizeImageData(for asset: PHAsset) async -> Result<Data, Error> {
        // Ensure the asset is an image
        guard asset.mediaType == .image else {
            return .failure(PhotoLibraryError.notAnImage) // Define this error
        }

        let options = PHImageRequestOptions()
        options.version = .original // Request the original, unmodified image
        options.deliveryMode = .highQualityFormat // Request the best quality available
        options.isNetworkAccessAllowed = true // Allow downloading from iCloud if necessary
        // options.isSynchronous = false // Default, requestImageDataAndOrientation is async by nature of its callback
        options.progressHandler = { progress, error, stop, info in
            if let error = error {
                print("[PhotoLibraryService] iCloud download error for asset \(asset.localIdentifier): \(error.localizedDescription). Progress: \(progress)")
            } else {
                print("[PhotoLibraryService] iCloud download progress for asset \(asset.localIdentifier): \(progress * 100)%")
            }
            if let infoDict = info {
                let isInCloud = infoDict[PHImageResultIsInCloudKey] as? Bool ?? false
                let isDegraded = infoDict[PHImageResultIsDegradedKey] as? Bool ?? false
                print("[PhotoLibraryService] Progress Handler Info for asset \(asset.localIdentifier): IsInCloud=\(isInCloud), IsDegraded=\(isDegraded)")
            }
        }

        return await withCheckedContinuation { continuation in
            PHImageManager.default().requestImageDataAndOrientation(for: asset, options: options) { imageData, dataUTI, orientation, info in
                let infoDict = info ?? [:]
                let isInCloud = infoDict[PHImageResultIsInCloudKey] as? Bool ?? false
                let isDegraded = infoDict[PHImageResultIsDegradedKey] as? Bool ?? false
                let errorKey = infoDict[PHImageErrorKey] as? Error

                print("[PhotoLibraryService] Completion Handler Info for asset \(asset.localIdentifier): IsInCloud=\(isInCloud), IsDegraded=\(isDegraded), UTI: \(dataUTI ?? "nil")")

                if let error = errorKey {
                    print("[PhotoLibraryService] Error fetching image data for asset \(asset.localIdentifier): \(error.localizedDescription)")
                    continuation.resume(returning: .failure(error))
                } else if let imageData = imageData {
                    // Reject degraded (low-quality thumbnail) results — compressing these
                    // would produce a much worse image while appearing to succeed.
                    if isDegraded {
                        print("[PhotoLibraryService] REJECTED degraded image data for asset \(asset.localIdentifier). Size: \(imageData.count) bytes. Full-quality download may still be in progress.")
                        continuation.resume(returning: .failure(NSError(
                            domain: "PhotoLibraryService",
                            code: 1005,
                            userInfo: [NSLocalizedDescriptionKey: "Only a degraded (low-quality) version of the image is available. The original may be in iCloud. Please ensure the device has internet access and try again."]
                        )))
                    } else {
                        print("[PhotoLibraryService] Successfully fetched full-size image data for asset \(asset.localIdentifier). Size: \(imageData.count) bytes.")
                        continuation.resume(returning: .success(imageData))
                    }
                } else {
                    print("[PhotoLibraryService] Unknown error: Image data is nil but no error was reported for asset \(asset.localIdentifier). Info: \(infoDict)")
                    continuation.resume(returning: .failure(PhotoLibraryError.imageDataMissing))
                }
            }
        }
    }
    /// Fetch all photo albums available in the user's library
    /// - Returns: Array of PhotoAlbum objects
    func fetchPhotoAlbums() async -> [PhotoAlbum] {
        var albums: [PhotoAlbum] = []
        var seenIdentifiers = Set<String>()
        
        // Add default smart albums
        let smartAlbumTypes: [PHAssetCollectionSubtype] = [
            .smartAlbumUserLibrary,
            .smartAlbumFavorites,
            .smartAlbumRecentlyAdded,
            .smartAlbumScreenshots,
            .smartAlbumSelfPortraits,
            .smartAlbumPanoramas,
            .smartAlbumVideos,
            .smartAlbumSlomoVideos,
            .smartAlbumTimelapses,
            .smartAlbumBursts,
            .smartAlbumLivePhotos
        ]
        
        for subtype in smartAlbumTypes {
            let fetchResult = PHAssetCollection.fetchAssetCollections(
                with: .smartAlbum,
                subtype: subtype,
                options: nil
            )
            
            fetchResult.enumerateObjects { collection, _, _ in
                guard seenIdentifiers.insert(collection.localIdentifier).inserted else { return }
                let assetsFetchResult = PHAsset.fetchAssets(in: collection, options: nil)
                let count = assetsFetchResult.count
                
                if count > 0 {
                    let album = PhotoAlbum(
                        identifier: collection.localIdentifier,
                        title: collection.localizedTitle ?? "Unknown Album",
                        assetCount: count,
                        collection: collection,
                        albumType: .smart(subtype)
                    )
                    albums.append(album)
                }
            }
        }
        
        // Add user-created albums (regular, synced, imported, cloud-shared)
        let userAlbumSubtypes: [(PHAssetCollectionSubtype, PhotoAlbum.AlbumType)] = [
            (.albumRegular, .userCreated),
            (.albumSyncedAlbum, .synced),
            (.albumImported, .imported),
            (.albumCloudShared, .shared),
            (.albumMyPhotoStream, .shared),
        ]
        
        for (subtype, albumType) in userAlbumSubtypes {
            let fetchResult = PHAssetCollection.fetchAssetCollections(
                with: .album,
                subtype: subtype,
                options: nil
            )
            
            fetchResult.enumerateObjects { collection, _, _ in
                guard seenIdentifiers.insert(collection.localIdentifier).inserted else { return }
                let assetsFetchResult = PHAsset.fetchAssets(in: collection, options: nil)
                let count = assetsFetchResult.count
                
                if count > 0 {
                    let album = PhotoAlbum(
                        identifier: collection.localIdentifier,
                        title: collection.localizedTitle ?? "Unknown Album",
                        assetCount: count,
                        collection: collection,
                        albumType: albumType
                    )
                    albums.append(album)
                }
            }
        }
        
        print("[PhotoLibraryService] Fetched \(albums.count) album(s)")
        return albums.sorted { $0.title < $1.title }
    }
    
    /// Fetch media items from a specific album
    /// - Parameter album: The PhotoAlbum to fetch media from
    /// - Returns: Array of MediaItem objects
    func fetchMediaFromAlbum(_ album: PhotoAlbum) async -> [MediaItem] {
        let options = PHFetchOptions()
        options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        
        let fetchResult = PHAsset.fetchAssets(in: album.collection, options: options)
        
        if fetchResult.count == 0 {
            return []
        }
        
        var assets: [PHAsset] = []
        fetchResult.enumerateObjects { (asset, _, _) in
            assets.append(asset)
        }
        
        let mediaItems = await assets.asyncMap { asset in
            return await MediaItem.create(from: asset)
        }
        
        return mediaItems
    }
}

/// Represents a photo album in the user's library
struct PhotoAlbum: Identifiable, Hashable {
    let id = UUID()
    let identifier: String
    let title: String
    let assetCount: Int
    let collection: PHAssetCollection
    let albumType: AlbumType
    
    enum AlbumType: Hashable {
        case smart(PHAssetCollectionSubtype)
        case userCreated
        case shared
        case synced
        case imported
    }
    
    static func == (lhs: PhotoAlbum, rhs: PhotoAlbum) -> Bool {
        return lhs.identifier == rhs.identifier
    }
    
    func hash(into hasher: inout Hasher) {
        hasher.combine(identifier)
    }
}

// Extend PhotoLibraryError for new cases
extension PhotoLibraryError {
    static let notAnImage = NSError(domain: "PhotoLibraryService", code: 1003, userInfo: [NSLocalizedDescriptionKey: "The provided asset is not an image."])
    static let imageDataMissing = NSError(domain: "PhotoLibraryService", code: 1004, userInfo: [NSLocalizedDescriptionKey: "Image data could not be retrieved, and no specific error was provided."])
}
