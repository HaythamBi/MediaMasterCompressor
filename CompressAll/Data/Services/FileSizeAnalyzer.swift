import Foundation
import Photos

/// Utility class for analyzing file sizes and determining warning levels
class FileSizeAnalyzer {
    static let shared = FileSizeAnalyzer()
    
    private init() {}
    
    /// Warning levels based on file size analysis
    enum WarningLevel {
        case none
        case moderate
        case high
        case extreme
        
        var description: String {
            switch self {
            case .none: return "Normal processing time"
            case .moderate: return "May take a few minutes"
            case .high: return "May take 10+ minutes"
            case .extreme: return "May take 30+ minutes"
            }
        }
        
        var color: String {
            switch self {
            case .none: return "green"
            case .moderate: return "yellow"
            case .high: return "orange"
            case .extreme: return "red"
            }
        }
    }
    
    /// Analysis result containing size information and warning level
    struct SizeAnalysis {
        let totalFiles: Int
        let totalSize: Int64
        let largeFiles: Int
        let veryLargeFiles: Int
        let extremeFiles: Int
        let warningLevel: WarningLevel
        let estimatedTimeMinutes: Int
        let largestFileSize: Int64
        let averageFileSize: Int64
        
        var formattedTotalSize: String {
            ByteCountFormatter.string(fromByteCount: totalSize, countStyle: .file)
        }
        
        var formattedLargestFile: String {
            ByteCountFormatter.string(fromByteCount: largestFileSize, countStyle: .file)
        }
        
        var formattedAverageSize: String {
            ByteCountFormatter.string(fromByteCount: averageFileSize, countStyle: .file)
        }
    }
    
    /// Analyze a collection of media items and return size analysis
    func analyzeFiles(_ items: [MediaItem]) -> SizeAnalysis {
        print("📊 [FileSizeAnalyzer] analyzeFiles called with \(items.count) items")
        
        guard !items.isEmpty else {
            print("📊 [FileSizeAnalyzer] No items provided, returning empty analysis")
            return SizeAnalysis(
                totalFiles: 0,
                totalSize: 0,
                largeFiles: 0,
                veryLargeFiles: 0,
                extremeFiles: 0,
                warningLevel: .none,
                estimatedTimeMinutes: 0,
                largestFileSize: 0,
                averageFileSize: 0
            )
        }
        
        var totalSize: Int64 = 0
        var largeFiles = 0      // > 10MB
        var veryLargeFiles = 0  // > 50MB
        var extremeFiles = 0    // > 200MB
        var largestFileSize: Int64 = 0
        
        for item in items {
            let fileSize = item.originalSize // Use actual file size instead of estimate
            print("📊 [FileSizeAnalyzer] Processing item - size: \(fileSize) bytes")
            totalSize += fileSize
            largestFileSize = max(largestFileSize, fileSize)
            
            if fileSize > 200_000_000 { // 200MB
                extremeFiles += 1
            } else if fileSize > 50_000_000 { // 50MB
                veryLargeFiles += 1
            } else if fileSize > 10_000_000 { // 10MB
                largeFiles += 1
            }
        }
        
        let averageFileSize = totalSize / Int64(items.count)
        let warningLevel = determineWarningLevel(
            totalFiles: items.count,
            totalSize: totalSize,
            largeFiles: largeFiles,
            veryLargeFiles: veryLargeFiles,
            extremeFiles: extremeFiles
        )
        
        let estimatedTime = estimateProcessingTime(
            totalFiles: items.count,
            totalSize: totalSize,
            largeFiles: largeFiles,
            veryLargeFiles: veryLargeFiles,
            extremeFiles: extremeFiles
        )
        
        return SizeAnalysis(
            totalFiles: items.count,
            totalSize: totalSize,
            largeFiles: largeFiles,
            veryLargeFiles: veryLargeFiles,
            extremeFiles: extremeFiles,
            warningLevel: warningLevel,
            estimatedTimeMinutes: estimatedTime,
            largestFileSize: largestFileSize,
            averageFileSize: averageFileSize
        )
    }
    
    /// Estimate file size for a media item
    private func estimateFileSize(for item: MediaItem) -> Int64 {
        let asset = item.asset
        
        if asset.mediaType == .image {
            // Estimate based on pixel dimensions and typical compression
            let pixelCount = asset.pixelWidth * asset.pixelHeight
            let estimatedBytes = pixelCount * 3 // Rough estimate for JPEG
            return Int64(estimatedBytes)
        } else if asset.mediaType == .video {
            // Estimate based on duration and typical bitrate
            let duration = asset.duration
            let estimatedBytesPerSecond = 1_000_000 // 1MB/second rough estimate
            return Int64(duration * Double(estimatedBytesPerSecond))
        }
        
        return 5_000_000 // 5MB default estimate
    }
    
    /// Determine warning level based on analysis metrics
    private func determineWarningLevel(
        totalFiles: Int,
        totalSize: Int64,
        largeFiles: Int,
        veryLargeFiles: Int,
        extremeFiles: Int
    ) -> WarningLevel {
        // Extreme warning conditions
        if extremeFiles > 5 || totalSize > 5_000_000_000 || (veryLargeFiles > 20 && totalFiles > 100) {
            return .extreme
        }
        
        // High warning conditions
        if extremeFiles > 0 || veryLargeFiles > 10 || totalSize > 2_000_000_000 || totalFiles > 500 {
            return .high
        }
        
        // Moderate warning conditions
        if veryLargeFiles > 0 || largeFiles > 20 || totalSize > 500_000_000 || totalFiles > 200 {
            return .moderate
        }
        
        return .none
    }
    
    /// Estimate processing time in minutes
    private func estimateProcessingTime(
        totalFiles: Int,
        totalSize: Int64,
        largeFiles: Int,
        veryLargeFiles: Int,
        extremeFiles: Int
    ) -> Int {
        var timeMinutes = 0
        
        // Base time: ~0.1 minutes per file
        timeMinutes += totalFiles / 10
        
        // Additional time for large files
        timeMinutes += largeFiles * 1     // +1 minute per large file
        timeMinutes += veryLargeFiles * 3 // +3 minutes per very large file
        timeMinutes += extremeFiles * 10  // +10 minutes per extreme file
        
        // Size-based adjustment
        let sizeGigabytes = Double(totalSize) / 1_000_000_000
        timeMinutes += Int(sizeGigabytes * 2) // +2 minutes per GB
        
        return max(1, timeMinutes) // Minimum 1 minute
    }
}