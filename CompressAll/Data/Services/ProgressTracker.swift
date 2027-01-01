import Foundation

/// Thread-safe progress tracker for batch compression operations
final class ProgressTracker: @unchecked Sendable {
    private let totalItems: Int
    private let compressionWeight: Double = 0.95
    private let deletionWeight: Double = 0.05
    
    /// Callback fired on MainActor with progress updates
    let onProgress: @MainActor (Compression.Progress) -> Void
    
    init(totalItems: Int, onProgress: @escaping @MainActor (Compression.Progress) -> Void) {
        self.totalItems = totalItems
        self.onProgress = onProgress
    }
    
    /// Report progress for a specific item during compression
    func reportItemProgress(item: MediaItem, itemIndex: Int, itemProgress: Double) {
        let itemWeight = compressionWeight / Double(totalItems)
        let overallProgress = (Double(itemIndex) / Double(totalItems)) * compressionWeight + (itemProgress * itemWeight)
        let progress = Compression.Progress(item: item, phase: .compressing, itemProgress: itemProgress, overallProgress: overallProgress)
        Task { @MainActor in
            onProgress(progress)
        }
    }
    
    /// Report that deletion phase has started
    func reportDeletionStart() {
        let progress = Compression.Progress(item: nil, phase: .deletingOriginals, itemProgress: 0, overallProgress: compressionWeight)
        Task { @MainActor in
            onProgress(progress)
        }
    }
    
    /// Report that deletion phase has completed
    func reportDeletionComplete() {
        let progress = Compression.Progress(item: nil, phase: .deletingOriginals, itemProgress: 1, overallProgress: compressionWeight + deletionWeight)
        Task { @MainActor in
            onProgress(progress)
        }
    }
    
    /// Report preparing phase
    func reportPreparing(item: MediaItem?) {
        let progress = Compression.Progress(item: item, phase: .preparing, itemProgress: 0, overallProgress: 0)
        Task { @MainActor in
            onProgress(progress)
        }
    }
    
    /// Report finishing phase
    func reportFinishing() {
        let progress = Compression.Progress(item: nil, phase: .finishing, itemProgress: 1, overallProgress: 1.0)
        Task { @MainActor in
            onProgress(progress)
        }
    }
}
