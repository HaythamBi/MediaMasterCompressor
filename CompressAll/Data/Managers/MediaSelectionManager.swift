import Foundation
import SwiftUI

/// Manages selection operations for media items, handling both single and batch operations
@MainActor
class MediaSelectionManager {
    /// Observable properties for selection status
    @Published var isBatchSelecting = false
    @Published var batchSelectionProgress: Double = 0.0
    @Published var batchSelectionStatus: String = ""
    
    // Task for cancellation support
    private var batchSelectionTask: Task<Void, Never>? = nil
    
    // Batch size for processing large selections
    private let batchSize = 100
    
    /// Cancel any active batch selection task
    func cancelBatchSelection() {
        batchSelectionTask?.cancel()
        batchSelectionTask = nil
        isBatchSelecting = false
        batchSelectionProgress = 0.0
        batchSelectionStatus = ""
    }
    
    /// Start selecting all media items in batches to maintain UI responsiveness
    func startBatchSelection(
        items: [MediaItem], 
        updateMediaItem: @escaping (Int, MediaItem) -> Void,
        onComplete: @escaping ([MediaItem]) -> Void
    ) {
        // Cancel any existing batch selection
        cancelBatchSelection()
        
        // Set initial state
        isBatchSelecting = true
        batchSelectionProgress = 0.0
        batchSelectionStatus = "Preparing to select all media..."
        
        let totalItems = items.count
        
        // Create a new background task for batch processing
        batchSelectionTask = Task { [weak self] in
            guard let self = self else { return }
            
            // Process items in batches
            var processedCount = 0
            var updatedItems = items
            
            // Process in batches to keep UI responsive
            for batchStart in stride(from: 0, to: totalItems, by: self.batchSize) {
                // Check if task was cancelled
                if Task.isCancelled {
                    await MainActor.run {
                        self.isBatchSelecting = false
                    }
                    return
                }
                
                // Calculate end of this batch (don't exceed array bounds)
                let batchEnd = min(batchStart + self.batchSize, totalItems)
                let currentBatchSize = batchEnd - batchStart
                
                // Process this batch on the main actor since we're updating UI elements
                await MainActor.run {
                    // Update status
                    self.batchSelectionStatus = "Selecting items \(processedCount+1) to \(batchEnd) of \(totalItems)..."
                    
                    // Process this batch
                    for i in batchStart..<batchEnd {
                        if !updatedItems[i].isSelected {
                            var item = updatedItems[i]
                            item.isSelected = true
                            updatedItems[i] = item
                            updateMediaItem(i, item)
                        }
                    }
                    
                    // Update progress counter
                    processedCount += currentBatchSize
                    self.batchSelectionProgress = Double(processedCount) / Double(totalItems)
                }
                
                // Let the UI update between batches by delaying slightly
                if batchEnd < totalItems {
                    try? await Task.sleep(nanoseconds: 10_000_000) // 10ms
                }
            }
            
            // All batches processed
            await MainActor.run {
                // Update state
                self.batchSelectionStatus = "Selection complete!"
                self.batchSelectionProgress = 1.0
                
                // Update selected items
                onComplete(updatedItems.filter { $0.isSelected })
                
                // Delay hiding the progress indicator to give user feedback on completion
                Task { 
                    try? await Task.sleep(nanoseconds: 500_000_000) // 0.5s
                    if !Task.isCancelled {
                        self.isBatchSelecting = false
                    }
                }
            }
        }
    }
    
    /// Toggle selection status for all items
    func toggleSelectAll(
        items: [MediaItem],
        isAllSelected: Bool,
        updateMediaItemAt: @escaping (Int, MediaItem) -> Void,
        updateSelectedItems: @escaping ([MediaItem]) -> Void
    ) -> Bool {
        var updatedIsAllSelected = isAllSelected
        
        if isAllSelected {
            // Deselect all items
            for i in 0..<items.count {
                if items[i].isSelected {
                    var mutableItem = items[i]
                    mutableItem.isSelected = false
                    updateMediaItemAt(i, mutableItem)
                }
            }
            updatedIsAllSelected = false
        } else {
            // Select all items without an arbitrary limit
            let totalItems = items.count
            
            // For smaller collections, select all at once
            if totalItems <= 1000 {
                for i in 0..<items.count {
                    if !items[i].isSelected {
                        var mutableItem = items[i]
                        mutableItem.isSelected = true
                        updateMediaItemAt(i, mutableItem)
                    }
                }
                updatedIsAllSelected = true
            }
        }
        
        // Update selected items in viewModel
        updateSelectedItems(items.filter { $0.isSelected })
        return updatedIsAllSelected
    }
}