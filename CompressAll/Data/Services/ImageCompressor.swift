import Foundation
import Photos
import UIKit

/// Compresses images from the photo library
final class ImageCompressor {
    static let shared = ImageCompressor()
    
    private let photoLibraryService = PhotoLibraryService.shared
    private let mediaSaver = MediaSaver.shared
    
    private init() {}
    
    /// Compress a single image item
    /// - Parameters:
    ///   - item: The media item to compress
    ///   - settings: Compression settings
    ///   - progressCallback: Progress updates (0.0 to 1.0)
    /// - Returns: Compression result
    func compress(
        item: MediaItem,
        settings: CompressionSettings,
        progressCallback: @escaping (Double) -> Void
    ) async -> Compression.ItemResult {
        // Stage 1: Fetch image data
        let imageDataResult = await photoLibraryService.fetchFullSizeImageData(for: item.asset)
        
        let imageData: Data
        switch imageDataResult {
        case .success(let data):
            imageData = data
        case .failure(let error):
            return Compression.ItemResult(originalSize: 0, compressedSize: 0, spaceSaved: 0, error: error, userCancelled: false, skippedMessage: nil)
        }
        
        let originalSize = Int64(imageData.count)
        progressCallback(0.1)
        
        // Check cancellation
        if Task.isCancelled {
            return Compression.ItemResult(originalSize: originalSize, compressedSize: originalSize, spaceSaved: 0, error: CancellationError(), userCancelled: true, skippedMessage: nil)
        }
        
        // Stage 2: Encode — wrap in autoreleasepool to drain ObjC buffers
        let encodeResult: (data: Data?, error: NSError?) = autoreleasepool {
            guard let uiImage = UIImage(data: imageData) else {
                return (nil, NSError(domain: "ImageCompressor", code: 1, userInfo: [NSLocalizedDescriptionKey: "Failed to decode image data"]))
            }
            let quality = settings.quality.imageCompressionValue
            guard let compressed = uiImage.jpegData(compressionQuality: quality) else {
                return (nil, NSError(domain: "ImageCompressor", code: 2, userInfo: [NSLocalizedDescriptionKey: "Failed to encode JPEG"]))
            }
            return (compressed, nil)
        }
        
        progressCallback(0.5)
        
        if let error = encodeResult.error {
            return Compression.ItemResult(originalSize: originalSize, compressedSize: originalSize, spaceSaved: 0, error: error, userCancelled: false, skippedMessage: nil)
        }
        
        guard let compressedData = encodeResult.data else {
            return Compression.ItemResult(originalSize: originalSize, compressedSize: originalSize, spaceSaved: 0, error: NSError(domain: "ImageCompressor", code: 3, userInfo: [NSLocalizedDescriptionKey: "No compressed data"]), userCancelled: false, skippedMessage: nil)
        }
        
        let compressedSize = Int64(compressedData.count)
        
        // Stage 3: Check if compression actually helped
        if compressedSize >= originalSize && originalSize > 0 {
            progressCallback(1.0)
            let msg = "No improvement. Image may already be optimized or selected quality is too high."
            return Compression.ItemResult(originalSize: originalSize, compressedSize: originalSize, spaceSaved: 0, error: nil, userCancelled: false, skippedMessage: msg)
        }
        
        // Stage 4: Save
        progressCallback(0.8)
        do {
            try await mediaSaver.saveImage(data: compressedData, originalAsset: item.asset)
            progressCallback(1.0)
            let spaceSaved = originalSize - compressedSize
            return Compression.ItemResult(originalSize: originalSize, compressedSize: compressedSize, spaceSaved: spaceSaved, error: nil, userCancelled: false, skippedMessage: nil)
        } catch {
            return Compression.ItemResult(originalSize: originalSize, compressedSize: originalSize, spaceSaved: 0, error: error, userCancelled: false, skippedMessage: nil)
        }
    }
}
