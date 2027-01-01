import Foundation
import Photos

/// All compression-related types in one place
enum Compression {
    /// Phases of a compression operation
    enum Phase: String {
        case idle
        case preparing
        case compressing
        case deletingOriginals
        case finishing
    }
    
    /// Result of compressing a single item
    struct ItemResult {
        let originalSize: Int64
        let compressedSize: Int64
        let spaceSaved: Int64
        let error: Error?
        let userCancelled: Bool
        let skippedMessage: String?
        
        var isSkipped: Bool { skippedMessage != nil }
        var isSuccess: Bool { error == nil && !userCancelled && !isSkipped }
    }
    
    /// Summary of a batch compression operation
    struct Summary {
        let totalItems: Int
        let successfulItems: Int
        let failedItems: Int
        let skippedItems: Int
        let totalSpaceSaved: Int64
        let originalSize: Int64
        let compressedSize: Int64
        var errors: [Error] = []
        var failedItemDetails: [FailedItem] = []
        
        var percentageSaved: Int {
            guard originalSize > 0 else { return 0 }
            return Int(Double(totalSpaceSaved) / Double(originalSize) * 100)
        }
        
        var formattedOriginalSize: String {
            ByteCountFormatter.string(fromByteCount: originalSize, countStyle: .file)
        }
        
        var formattedCompressedSize: String {
            ByteCountFormatter.string(fromByteCount: compressedSize, countStyle: .file)
        }
        
        var formattedSpaceSaved: String {
            ByteCountFormatter.string(fromByteCount: totalSpaceSaved, countStyle: .file)
        }
    }
    
    /// Details for a failed item
    struct FailedItem: Identifiable {
        let id = UUID()
        let filename: String
        let errorDescription: String
    }
    
    /// Detailed progress for UI updates
    struct Progress {
        let item: MediaItem?
        let phase: Phase
        let itemProgress: Double   // 0.0–1.0 for current item
        let overallProgress: Double // 0.0–1.0 for entire batch
    }
    
    /// Video characteristics for smart compression decisions
    struct VideoInfo {
        let width: Int
        let height: Int
        let duration: Double
        let bitrate: Double
        let codec: String
        
        var maxDimension: Int { max(width, height) }
        
        var description: String {
            "Resolution: \(width)x\(height), Duration: \(String(format: "%.1f", duration))s, Bitrate: \(Int(bitrate/1000))kbps, Codec: \(codec)"
        }
    }
}
