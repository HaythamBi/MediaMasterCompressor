import Foundation
import Photos
import Dispatch

/// Orchestrates batch media compression, delegating to specialized compressors
final class CompressionOrchestrator {
    static let shared = CompressionOrchestrator()
    
    private let imageCompressor = ImageCompressor.shared
    private let videoCompressor = VideoCompressor.shared
    private let mediaSaver = MediaSaver.shared
    private let photoLibraryService = PhotoLibraryService.shared
    
    private init() {}
    
    // MARK: - Adaptive Concurrency
    
    private func adaptiveConcurrencyLimit() -> Int {
        let totalMemory = ProcessInfo.processInfo.physicalMemory
        let memoryBasedLimit = Int(totalMemory / (2 * 1024 * 1024 * 1024)) // 2GB per task
        let coreBasedLimit = max(1, ProcessInfo.processInfo.processorCount / 2)
        let limit = min(max(1, min(memoryBasedLimit, coreBasedLimit)), 3)
        print("[CompressionOrchestrator] Concurrency limit: \(limit) (memory: \(totalMemory / 1_073_741_824)GB, cores: \(ProcessInfo.processInfo.processorCount))")
        return limit
    }
    
    // MARK: - Batch Compression
    
    /// Compress a batch of media items
    func compressMediaItems(
        _ items: [MediaItem],
        settings: CompressionSettings,
        progressCallback: @escaping @MainActor (Compression.Progress) -> Void,
        itemCompletionCallback: @escaping @MainActor (MediaItem, Bool, String?) -> Void,
        errorHandler: @escaping (Error) -> Void
    ) async -> Compression.Summary {
        let deleteOriginals = settings.deleteOriginals
        var successfulItems = 0
        var failedItems = 0
        var skippedItems = 0
        var totalSpaceSaved: Int64 = 0
        var accumulatedOriginalSize: Int64 = 0
        var accumulatedCompressedSize: Int64 = 0
        var failedItemDetails: [Compression.FailedItem] = []
        var summaryErrors: [Error] = []
        var assetsToDelete: [PHAsset] = []
        
        let tracker = ProgressTracker(totalItems: items.count, onProgress: progressCallback)
        let concurrencyLimit = adaptiveConcurrencyLimit()
        let semaphore = DispatchSemaphore(value: concurrencyLimit)
        
        // Report preparing
        tracker.reportPreparing(item: items.first)
        
        // Clean up any leftover temp files from previous runs
        mediaSaver.cleanupAllTemporaryFiles()
        
        await withTaskGroup(of: (MediaItem, Compression.ItemResult)?.self) { group in
            for (index, item) in items.enumerated() {
                await semaphore.asyncWait()
                group.addTask { [self] in
                    defer { semaphore.signal() }
                    
                    // Set item to processing
                    await MainActor.run { item.status = .processing(progress: 0) }
                    
                    let result: Compression.ItemResult
                    
                    if item.asset.mediaType == .image {
                        result = await self.imageCompressor.compress(
                            item: item,
                            settings: settings,
                            progressCallback: { progress in
                                tracker.reportItemProgress(item: item, itemIndex: index, itemProgress: progress)
                                Task { @MainActor in
                                    item.status = .processing(progress: progress)
                                }
                            }
                        )
                    } else if item.asset.mediaType == .video {
                        result = await self.videoCompressor.compress(
                            item: item,
                            settings: settings,
                            progressCallback: { progress in
                                tracker.reportItemProgress(item: item, itemIndex: index, itemProgress: progress)
                                Task { @MainActor in
                                    item.status = .processing(progress: progress)
                                }
                            }
                        )
                    } else {
                        // Unknown media type — skip
                        result = Compression.ItemResult(
                            originalSize: 0, compressedSize: 0, spaceSaved: 0,
                            error: nil, userCancelled: false,
                            skippedMessage: "Unsupported media type"
                        )
                    }
                    
                    // Update item status based on result
                    await MainActor.run {
                        if result.isSkipped {
                            item.status = .skipped(message: result.skippedMessage ?? "Skipped")
                        } else if result.isSuccess {
                            item.status = .completed(spacesSaved: result.spaceSaved)
                        } else if result.userCancelled {
                            item.status = .queued
                        } else {
                            item.status = .failed(error: result.error)
                        }
                    }
                    
                    return (item, result)
                }
            }
            
            // Collect results
            for await resultTuple in group {
                guard let (item, result) = resultTuple else { continue }
                
                accumulatedOriginalSize += result.originalSize
                accumulatedCompressedSize += result.compressedSize
                
                if result.isSkipped {
                    skippedItems += 1
                    Task { @MainActor in itemCompletionCallback(item, false, "Skipped: \(result.skippedMessage ?? "")") }
                } else if result.isSuccess {
                    successfulItems += 1
                    totalSpaceSaved += result.spaceSaved
                    if deleteOriginals { assetsToDelete.append(item.asset) }
                    Task { @MainActor in itemCompletionCallback(item, true, nil) }
                } else {
                    failedItems += 1
                    let msg = result.userCancelled ? "Cancelled" : (result.error?.localizedDescription ?? "Unknown error")
                    if let error = result.error, !(error is CancellationError) {
                        failedItemDetails.append(Compression.FailedItem(filename: item.filename, errorDescription: error.localizedDescription))
                    }
                    Task { @MainActor in itemCompletionCallback(item, false, msg) }
                }
            }
        }
        
        // Deletion phase
        if deleteOriginals && !assetsToDelete.isEmpty {
            tracker.reportDeletionStart()
            do {
                try await mediaSaver.deleteOriginals(assetsToDelete)
                print("[CompressionOrchestrator] Deleted \(assetsToDelete.count) original(s)")
            } catch {
                summaryErrors.append(error)
                errorHandler(error)
            }
            tracker.reportDeletionComplete()
        }
        
        tracker.reportFinishing()
        
        return Compression.Summary(
            totalItems: items.count,
            successfulItems: successfulItems,
            failedItems: failedItems,
            skippedItems: skippedItems,
            totalSpaceSaved: totalSpaceSaved,
            originalSize: accumulatedOriginalSize,
            compressedSize: accumulatedCompressedSize,
            errors: summaryErrors,
            failedItemDetails: failedItemDetails
        )
    }
}
