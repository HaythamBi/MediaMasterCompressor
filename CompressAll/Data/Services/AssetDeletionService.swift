import Foundation
import Photos

/// Error types specific to asset deletion operations
enum AssetDeletionError: Error {
    case batchDeletionFailed
    case singleAssetDeletionFailed
    
    var localizedDescription: String {
        switch self {
        case .batchDeletionFailed:
            return "Failed to delete some original assets"
        case .singleAssetDeletionFailed:
            return "Failed to delete original asset"
        }
    }
}

/// Service for handling deletion of original assets after compression
class AssetDeletionService {
    /// Shared instance for singleton access
    static let shared = AssetDeletionService()
    
    /// The photo library service
    private let photoLibraryService = PhotoLibraryService.shared
    
    /// Private initializer for singleton
    private init() {}
    
    /// Handle deletion of original assets after compression
    /// - Parameters:
    ///   - assets: The original assets to delete
    ///   - progressCallback: Closure to be called with progress updates
    ///   - errorHandler: Closure to be called when an error occurs
    func handleOriginalDeletion(
        assets: [PHAsset],
        progressCallback: @escaping (Double, CompressionModels.CompressionOperationPhase) -> Void,
        errorHandler: @escaping (Error) -> Void
    ) async {
        guard !assets.isEmpty else {
            // No assets to delete
            await MainActor.run {
                progressCallback(1.0, .finishing)
            }
            return
        }
        
        await MainActor.run {
            progressCallback(0.0, .deletingOriginals)
        }
        
        // Delete in batches for better UI responsiveness
        let batchSize = min(10, assets.count)
        var batches = 0
        var failedDeletions = 0
        
        for i in stride(from: 0, to: assets.count, by: batchSize) {
            let batchEnd = min(i + batchSize, assets.count)
            let batch = Array(assets[i..<batchEnd])
            
            // Calculate and report progress
            let progress = Double(i) / Double(assets.count)
            await MainActor.run {
                progressCallback(progress, .deletingOriginals)
            }
            
            // Delete the batch
            do {
                try await deleteBatch(batch)
            } catch {
                // Log the error but continue with other batches
                print("[AssetDeletionService] Batch deletion failed: \(error.localizedDescription)")
                errorHandler(error)
                failedDeletions += 1
            }
            
            batches += 1
        }
        
        if failedDeletions > 0 {
            // Report partial failure
            errorHandler(AssetDeletionError.batchDeletionFailed)
        }
        
        // Report completion
        await MainActor.run {
            progressCallback(1.0, .finishing)
        }
    }
    
    /// Delete a batch of assets
    /// - Parameter batch: The batch of assets to delete
    private func deleteBatch(_ batch: [PHAsset]) async throws {
        return try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.deleteAssets(batch as NSFastEnumeration)
            } completionHandler: { success, error in
                if success {
                    continuation.resume(returning: ())
                } else {
                    continuation.resume(throwing: error ?? AssetDeletionError.batchDeletionFailed)
                }
            }
        }
    }
    
    /// Delete a single asset
    /// - Parameter asset: The asset to delete
    func deleteSingleAsset(_ asset: PHAsset) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            photoLibraryService.deleteAsset(asset: asset) { success, error in
                if success {
                    continuation.resume(returning: ())
                } else {
                    continuation.resume(throwing: error ?? AssetDeletionError.singleAssetDeletionFailed)
                }
            }
        }
    }
}