import Foundation
import SwiftUI
import UIKit // Ensure UIKit is imported for UIImage
import Photos

/// Represents a media item (photo or video) that can be compressed
@MainActor // Ensure all properties and methods are accessed on the main actor
class MediaItem: ObservableObject, Identifiable, Equatable, Hashable {
    /// Unique identifier for the media item
    let id: String
    
    /// Reference to the PHAsset from Photos library
    let asset: PHAsset
    
    /// File name of the media item
    let filename: String
    
    /// Date when the media was created
    var creationDate: Date? {
        return asset.creationDate
    }
    
    /// Size of the original file in bytes
    let originalSize: Int64
    
    /// Size of the compressed file in bytes (if compressed)
    @Published var compressedSize: Int64 = 0
    
    /// Whether this media item is a video
    var isVideo: Bool {
        return asset.mediaType == .video
    }
    
    /// Thumbnail image for display in UI
    @Published var thumbnail: UIImage?
    
    /// Duration in seconds (for videos only)
    var duration: Double? {
        return isVideo ? asset.duration : nil
    }
    
    /// Whether this item is selected for compression
    @Published var isSelected: Bool = false
    
    /// Whether the thumbnail is currently being loaded
    @Published var isLoadingThumbnail: Bool = false
    
    /// Processing status of this media item
    @Published var status: ItemStatus = .idle
    
    /// Initializes a new MediaItem from a PHAsset
    /// - Parameter asset: The PHAsset to represent
    @MainActor
    internal init(id: String, asset: PHAsset, filename: String, originalSize: Int64) { // Changed to internal
        self.id = id
        self.asset = asset
        self.filename = filename
        self.originalSize = originalSize
    }
    
    /// Asynchronously creates a MediaItem, fetching necessary metadata beforehand.
    static func create(from asset: PHAsset, id: String = UUID().uuidString) async -> MediaItem {
        let metadata = await asset.fetchEssentialMetadata()
        return await MainActor.run {
            MediaItem(id: id, asset: asset, filename: metadata.filename, originalSize: metadata.size)
        }
    }

    #if DEBUG
    // No static placeholder here for now. Will address ProgressView directly.
    #endif
    
    // MARK: - Equatable
    
    nonisolated static func == (lhs: MediaItem, rhs: MediaItem) -> Bool {
        lhs.id == rhs.id
    }
    
    // MARK: - Hashable
    
    nonisolated func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }
    
    // MARK: - Helpers
    
    /// Loads a thumbnail image for this media item
    /// - Parameter completion: Closure called when thumbnail is loaded
    func loadThumbnail(completion: @escaping (UIImage?) -> Void) {
        // Prevent redundant loads if already loading
        guard !isLoadingThumbnail else {
            // Optionally call completion with the current thumbnail or nil
            // completion(self.thumbnail) 
            return
        }
        
        self.isLoadingThumbnail = true
        
        let options = PHImageRequestOptions()
        options.deliveryMode = .opportunistic  // Try high quality first, but return fast if needed
        options.isNetworkAccessAllowed = true
        options.isSynchronous = false
        options.version = .current
        options.resizeMode = .fast
        
        let size = CGSize(width: 200, height: 200)
        PHImageManager.default().requestImage(
            for: asset,
            targetSize: size,
            contentMode: .aspectFill,
            options: options
        ) { [weak self] image, info in
            Task { @MainActor in
                guard let self = self else {
                    self?.isLoadingThumbnail = false // Ensure flag is reset even if self is nil early
                    completion(nil)
                    return
                }
                
                self.isLoadingThumbnail = false // Reset loading flag
                
                if let error = info?[PHImageErrorKey] as? Error {
                    print("Error loading thumbnail for \(self.filename): \(error.localizedDescription)")
                    let placeholderImage = self.isVideo ? 
                        UIImage(systemName: "video.fill")?.withTintColor(.gray, renderingMode: .alwaysOriginal) :
                        UIImage(systemName: "photo.fill")?.withTintColor(.gray, renderingMode: .alwaysOriginal)
                    self.thumbnail = placeholderImage
                    completion(placeholderImage)
                } else if let image = image {
                    self.thumbnail = image
                    completion(image)
                } else {
                    print("No image and no error for thumbnail of \(self.filename)")
                    let placeholderImage = self.isVideo ? 
                        UIImage(systemName: "video.fill")?.withTintColor(.gray, renderingMode: .alwaysOriginal) :
                        UIImage(systemName: "photo.fill")?.withTintColor(.gray, renderingMode: .alwaysOriginal)
                    self.thumbnail = placeholderImage
                    completion(placeholderImage)
                }
            }
        }
    }
    
    /// Returns a formatted string of the file size
    /// - Parameter size: The size in bytes
    /// - Returns: A human-readable file size string
    func formattedSize(bytes: Int64) -> String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useKB, .useMB, .useGB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: bytes)
    }
    
    /// Returns a formatted string of the original file size
    var formattedOriginalSize: String {
        return formattedSize(bytes: originalSize)
    }
    
    /// Returns a formatted string of the compressed file size
    var formattedCompressedSize: String {
        return formattedSize(bytes: compressedSize)
    }
    
    /// Returns the space saved from compression as a formatted string
    var formattedSpaceSaved: String {
        let spaceSaved = originalSize - compressedSize
        return formattedSize(bytes: spaceSaved)
    }
    
    /// Returns the percentage of space saved from compression
    var percentageSaved: Int {
        guard originalSize > 0, compressedSize > 0 else { return 0 }
        let percentage = Double(originalSize - compressedSize) / Double(originalSize) * 100
        return Int(percentage)
    }
}

// MARK: - AssetID & MediaType Extension
extension MediaItem {
    /// Unique asset identifier for recovery tracking
    var assetID: String { asset.localIdentifier }

    /// Type of media
    var mediaType: MediaType {
        switch asset.mediaType {
        case .image: return .image
        case .video: return .video
        default: return .unknown
        }
    }
}

// MARK: - MediaType Enum
enum MediaType {
    case image
    case video
    case unknown
}

// MARK: - ItemStatus Enum

/// Represents the processing status of a media item
enum ItemStatus: Equatable {
    case idle
    case queued // Added case
    case processing(progress: Double)
    case completed(spacesSaved: Int64)
    case failed(error: Error?)
    case skipped(message: String) // New case for skipped items
    
    static func == (lhs: ItemStatus, rhs: ItemStatus) -> Bool {
        switch (lhs, rhs) {
        case (.idle, .idle): return true
        case (.queued, .queued): return true // Added for queued
        case (.processing(let p1), .processing(let p2)): return p1 == p2
        case (.completed(let s1), .completed(let s2)): return s1 == s2
        case (.failed, .failed): return true // Keep this for actual errors
        case (.skipped(let m1), .skipped(let m2)): return m1 == m2 // Compare skipped cases
        default: return false
        }
    }
    
    var isComplete: Bool {
        if case .completed = self { return true }
        return false
    }
    
    var isFailed: Bool {
        if case .failed = self { return true }
        return false
    }

    var isSkipped: Bool {
        if case .skipped = self { return true }
        return false
    }

    /// Helper to extract the message from the skipped status.
    /// Returns nil if the status is not .skipped.
    func skippedMessageValue() -> String? {
        if case .skipped(let message) = self {
            return message
        }
        return nil
    }
}

// MARK: - PHAsset Extensions

extension PHAsset {
    // Keep originalFilenameFromResources for other potential uses, but MediaItem will use the fetched one.
    // Renamed from originalFilename to avoid ambiguity if originalFilename is ever added as a direct PHAsset property by Apple.
    var originalFilenameFromResources: String? {
        return PHAssetResource.assetResources(for: self).first?.originalFilename
    }

    /// Asynchronously fetches essential metadata (filename and size) for a PHAsset.
    /// This helps avoid main thread stalls by ensuring these properties are loaded off-main-thread.
    func fetchEssentialMetadata() async -> (filename: String, size: Int64) {
        return await withCheckedContinuation { continuation in
            // Accessing PHAssetResource can trigger synchronous work if not careful.
            // By doing this inside a non-MainActor async function, we offload that risk.
            let resources = PHAssetResource.assetResources(for: self)
            guard let resource = resources.first else {
                // Fallback if no resources are found
                continuation.resume(returning: (filename: self.value(forKey: "filename") as? String ?? "Unknown", size: 0))
                return
            }

            var filename = resource.originalFilename // This is String, non-optional
            var fileSize: Int64 = 0

            if let sizeFromValue = resource.value(forKey: "fileSize") as? NSNumber {
                fileSize = sizeFromValue.int64Value
            }
            
            // If filename from resource is empty, try to get it from the asset's KVO "filename" property
            if filename.isEmpty {
                filename = self.value(forKey: "filename") as? String ?? ""
            }
            // If it's still empty after trying the KVO property, fallback to "Unknown"
            if filename.isEmpty {
                filename = "Unknown"
            }

            continuation.resume(returning: (filename: filename, size: fileSize))
        }
    }

    // The old getOriginalFileSize is no longer called by MediaItem's initialization.
    // It can be removed if not used elsewhere, or kept if it serves other purposes.
    // For this refactor, we are focusing on MediaItem's initialization path.
    // func getOriginalFileSize(completion: @escaping (Int64) -> Void) { ... }
}