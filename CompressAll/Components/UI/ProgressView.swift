import SwiftUI
import Photos

/// A view that displays compression progress
struct CompressionProgressView: View {
    /// The current compression progress (0-1)
    let progress: Double
    
    /// The media items being compressed
    let items: [MediaItem]
    
    /// The currently processing item
    let currentItem: MediaItem?
    
    /// Whether compression is complete
    let isComplete: Bool
    
    /// The compression summary after completion
    let summary: Compression.Summary?
    
    /// Whether the process is currently deleting original files
    let isDeletingOriginals: Bool
    
    /// The action to perform when the user taps the "Done" button
    let onDone: () -> Void
    
    /// The action to perform when the user taps the "See Results" button
    let onSeeResults: () -> Void
    
    @Environment(\.horizontalSizeClass) var horizontalSizeClass
    
    // Enhanced progress display for large batches
    @State private var displayProgress: Double = 0
    @State private var progressTimer: Timer?
    
    var body: some View {
        VStack(spacing: 24) {
            if isComplete {
                summaryText
            } else {
                statusText
            }
            
            // Show circular progress when compressing, linear when complete
            if isComplete {
                ProgressView(value: progress)
                    .progressViewStyle(LinearProgressViewStyle())
            } else {
                CircularProgressView(
                    progress: displayProgress,
                    size: horizontalSizeClass == .compact ? 120 : 160,
                    progressColor: isDeletingOriginals ? .orange : .blue
                )
            }
            
            if !isComplete {
                itemGrid
            }
            
            if isComplete {
                HStack {
                    ActionButton(title: "Done", icon: "checkmark.circle.fill", action: onDone, isPrimary: false)
                    ActionButton(title: "See Results", icon: "photo.on.rectangle.angled", action: onSeeResults, isPrimary: true)
                }
            }
        }
        .padding(horizontalSizeClass == .compact ? 16 : 32) // Dynamic padding
        .frame(maxWidth: horizontalSizeClass == .compact ? .infinity : 600) // Max width for iPad
        .onChange(of: progress) { newProgress in
            smoothProgressUpdate(to: newProgress)
        }
        .onAppear {
            displayProgress = progress
        }
        .onDisappear {
            progressTimer?.invalidate()
            progressTimer = nil
        }
    }
    
    /// Status text for when compression is in progress
    private var statusText: some View {
        VStack(spacing: 8) {
            if isComplete {
                // This part is handled by summaryText, but as a fallback:
                Text("Processing complete.")
                    .font(.headline)
            } else if isDeletingOriginals {
                Text("Finalizing (deleting originals)...")
                    .font(.headline)
                Text("Please wait, this may take a moment.")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            } else {
                let completedCount = items.count(where: { $0.status.isComplete })
                let progressPercentage = Int(displayProgress * 100)
                
                Text("\(completedCount) of \(items.count) items processed (\(progressPercentage)%)")
                    .font(.headline)
                    .animation(.easeInOut(duration: 0.3), value: completedCount)
                
                if let currentItem = currentItem, !isDeletingOriginals {
                    Text("Processing: \(currentItem.filename)")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .animation(.easeInOut(duration: 0.2), value: currentItem.id)
                } else if !isDeletingOriginals {
                    Text("Preparing to compress...")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                
                // Show extra detail for large batches
                if items.count >= 20 && !isDeletingOriginals {
                    let processingItems = items.count(where: { item in
                        if case .processing = item.status { return true }
                        return false
                    })
                    
                    if processingItems > 0 {
                        Text("Processing \(processingItems) item\(processingItems == 1 ? "" : "s") concurrently")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .animation(.easeInOut(duration: 0.3), value: processingItems)
                    } else if completedCount > 0 {
                        // Show processing rate for large batches
                        Text("Large batch processing in progress...")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
            }
        }
    }
    
    /// Summary text for when compression is complete
    private var summaryText: some View {
        VStack(spacing: 8) {
            Text("Compression Complete")
                .font(.title2)
                .fontWeight(.bold)
                .padding(.top)
            
            if let summary = summary {
                Text("\(summary.successfulItems) of \(summary.totalItems) items compressed successfully")
                    .font(.headline)

                if summary.skippedItems > 0 { // Display skipped items
                    Text("\(summary.skippedItems) items skipped (no benefit)")
                        .font(.subheadline)
                        .foregroundColor(.orange) // Or another distinct color
                }
                
                if summary.failedItems > 0 {
                    Text("\(summary.failedItems) items failed")
                        .font(.subheadline)
                        .foregroundColor(.red)
                    
                    // Display detailed error information for failed items
                    if !summary.failedItemDetails.isEmpty {
                        ScrollView {
                            VStack(alignment: .leading, spacing: 4) {
                                ForEach(summary.failedItemDetails) { detail in
                                    HStack {
                                        Text(detail.filename)
                                            .font(.caption)
                                            .fontWeight(.bold)
                                        Text(": \(detail.errorDescription)")
                                            .font(.caption)
                                            .foregroundColor(.secondary)
                                    }
                                }
                            }
                            .padding(.top, 4)
                        }
                        .frame(maxHeight: 100) // Limit height to make it scrollable if many errors
                        .padding(.horizontal)
                    }
                }
                
                HStack(spacing: 16) {
                    VStack {
                        Text(summary.formattedOriginalSize)
                            .font(.subheadline)
                            .fontWeight(.semibold)
                        Text("Original")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    
                    Image(systemName: "arrow.right")
                        .foregroundColor(.secondary)
                    
                    VStack {
                        Text(summary.formattedCompressedSize)
                            .font(.subheadline)
                            .fontWeight(.semibold)
                        Text("Compressed")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                .padding(.top, 4)
            }
        }
    }
    
    /// Grid of items showing compression status
    private var itemGrid: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            LazyHGrid(rows: [GridItem(.fixed(horizontalSizeClass == .compact ? 80 : 120))], spacing: 12) { // Larger items on iPad
                ForEach(items) { item in
                    itemThumbnail(for: item)
                }
            }
            .padding(.horizontal)
        }
        .frame(height: horizontalSizeClass == .compact ? 100 : 140) // Taller grid on iPad
    }
    
    /// Thumbnail view for a single item
    /// - Parameter item: The item to show
    /// - Returns: A thumbnail view
    private func itemThumbnail(for item: MediaItem) -> some View {
        ZStack(alignment: .bottomTrailing) {
            // Thumbnail
            if let thumbnail = item.thumbnail {
                Image(uiImage: thumbnail)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 80, height: 80)
                    .clipped()
                    .cornerRadius(8)
                    .opacity(item.status.isFailed ? 0.5 : 1.0)
            } else {
                // Placeholder
                Rectangle()
                    .fill(Color.gray.opacity(0.3))
                    .frame(width: 80, height: 80)
                    .cornerRadius(8)
            }
            
            // Status indicator
            switch item.status {
            case .completed:
                statusIcon(systemName: "checkmark", color: .green)
            case .failed:
                statusIcon(systemName: "xmark", color: .red)
            case .skipped: // Handle skipped status
                statusIcon(systemName: "arrow.uturn.right", color: .orange) // Example icon and color
            case .queued:
                statusIcon(systemName: "clock.fill", color: Color.gray.opacity(0.7))
            case .processing: // Potentially show a spinner or progress
                 ZStack {
                    Circle()
                        .fill(Color.blue.opacity(0.7))
                        .frame(width: 24, height: 24)
                    ProgressView() // Small spinner
                        .progressViewStyle(CircularProgressViewStyle(tint: .white))
                        .scaleEffect(0.7)
                }
                .padding(4)
            default: // .idle or other unhandled
                EmptyView()
            }
        }
    }

    // Helper for status icons
    private func statusIcon(systemName: String, color: Color) -> some View {
        ZStack {
            Circle()
                .fill(color)
                .frame(width: 24, height: 24)
            Image(systemName: systemName)
                .font(.system(size: 10, weight: .bold))
                .foregroundColor(.white)
        }
        .padding(4)
    }
    
    /// Smoothly animate progress updates for better large batch feedback
    private func smoothProgressUpdate(to targetProgress: Double) {
        // Cancel existing timer
        progressTimer?.invalidate()
        progressTimer = nil
        
        // For large batches (20+ items), provide smoother progress updates
        if items.count >= 20 && targetProgress > displayProgress {
            let progressDifference = targetProgress - displayProgress
            
            // Only smooth if the difference is significant (more than 0.5%)
            if progressDifference > 0.005 {
                // Use SwiftUI's animation system for smoother updates
                withAnimation(.easeInOut(duration: 2.0)) {
                    displayProgress = targetProgress
                }
                return
            }
        }
        
        // For smaller batches, small differences, or when progress goes backwards, update immediately
        withAnimation(.easeInOut(duration: 0.3)) {
            displayProgress = targetProgress
        }
    }
}

// Helper extension to count elements matching a condition
extension Array where Element == MediaItem {
    func count(where predicate: (Element) -> Bool) -> Int {
        return self.filter(predicate).count
    }
}

struct CompressionProgressView_Previews: PreviewProvider {

    // Helper struct to load async data for previews
    struct PreviewContainer: View {
        @State private var items: [MediaItem]? = nil
        @State private var summary: Compression.Summary? = nil

        enum PreviewScenario {
            case inProgress, deletingOriginals, completed, completedWithFailuresAndSkips
        }
        let scenario: PreviewScenario

        var body: some View {
            if let loadedItems = items {
                // The switch statement will now directly return the configured CompressionProgressView
                switch scenario {
                case .inProgress:
                    CompressionProgressView(
                        progress: 0.6,
                        items: loadedItems,
                        currentItem: loadedItems.first,
                        isComplete: false,
                        summary: nil,
                        isDeletingOriginals: false,
                        onDone: { print("Preview: Done tapped") },
                        onSeeResults: { print("Preview: See Results tapped") }
                    )
                case .deletingOriginals:
                    CompressionProgressView(
                        progress: 0.98,
                        items: loadedItems,
                        currentItem: loadedItems.last,
                        isComplete: false,
                        summary: nil,
                        isDeletingOriginals: true,
                        onDone: { print("Preview: Done tapped") },
                        onSeeResults: { print("Preview: See Results tapped") }
                    )
                case .completed:
                    CompressionProgressView(
                        progress: 1.0,
                        items: loadedItems,
                        currentItem: nil,
                        isComplete: true,
                        summary: summary ?? generateSummary(from: loadedItems, allSuccessful: true),
                        isDeletingOriginals: false,
                        onDone: { print("Preview: Done tapped") },
                        onSeeResults: { print("Preview: See Results tapped") }
                    )
                case .completedWithFailuresAndSkips:
                    CompressionProgressView(
                        progress: 1.0,
                        items: loadedItems,
                        currentItem: nil,
                        isComplete: true,
                        summary: summary ?? generateSummary(from: loadedItems, allSuccessful: false),
                        isDeletingOriginals: false,
                        onDone: { print("Preview: Done tapped") },
                        onSeeResults: { print("Preview: See Results tapped") }
                    )
                }
            } else {
                ProgressView("Loading Preview Data...")
                    .task {
                        await loadPreviewData()
                    }
            }
        }

        func generateSummary(from loadedItems: [MediaItem], allSuccessful: Bool) -> Compression.Summary {
            let total = loadedItems.count > 0 ? loadedItems.count : 4 // Fallback for summary structure
            var successful = 0
            var failed = 0
            var skipped = 0
            var failedDetails: [Compression.FailedItem] = []

            if allSuccessful {
                successful = total
            } else {
                // Simulate a mix for the more complex summary
                if total > 0 { successful = max(0, total - 2) }
                if total > 1 {
                    failed = 1
                    if let item = loadedItems.first { // Use a real item if available for filename
                         failedDetails.append(Compression.FailedItem(filename: item.filename, errorDescription: "Simulated preview error"))
                    } else {
                         failedDetails.append(Compression.FailedItem(filename: "failed_preview.jpg", errorDescription: "Simulated preview error"))
                    }
                }
                if total > 2 { skipped = 1 }
                successful = max(0, total - failed - skipped) // ensure successful is not negative
            }
            
            return Compression.Summary(
                totalItems: total,
                successfulItems: successful,
                failedItems: failed,
                skippedItems: skipped,
                totalSpaceSaved: Int64(successful) * 50_000_000, // Example calculation
                originalSize: Int64(total) * 100_000_000,      // Example calculation
                compressedSize: Int64(total) * 100_000_000 - (Int64(successful) * 50_000_000), // Example
                failedItemDetails: failedDetails
            )
        }

        func loadPreviewData() async {
            let fetchedAssets = await fetchPreviewPHAssets(count: 4)
            var tempItems: [MediaItem] = []

            if fetchedAssets.isEmpty {
                print("Preview: No PHAssets found. Previews might be limited.")
                // Create truly dummy MediaItems if no assets are available
                // This requires a PHAsset, which is the core issue.
                // For now, if no assets, items list will be empty.
                // The view should ideally handle an empty items list gracefully.
            } else {
                for (index, asset) in fetchedAssets.enumerated() {
                    let mediaItem = await MediaItem.create(from: asset, id: "preview_\(asset.localIdentifier)")
                    // Optionally set statuses for varied preview
                    if scenario == .completedWithFailuresAndSkips {
                        if index == 0 { await MainActor.run { mediaItem.status = .completed(spacesSaved: 12345) } }
                        else if index == 1 { await MainActor.run { mediaItem.status = .failed(error: NSError(domain: "Preview", code: 1, userInfo: [NSLocalizedDescriptionKey: "Failed in preview."])) } }
                        else if index == 2 { await MainActor.run { mediaItem.status = .skipped(message: "Skipped in preview.") } }
                        else { await MainActor.run { mediaItem.status = .queued } }
                    } else if scenario == .inProgress && index == 0 {
                         await MainActor.run { mediaItem.status = .processing(progress: 0.3) }
                    } else {
                        await MainActor.run { mediaItem.status = .queued } // Default for other scenarios
                    }
                    tempItems.append(mediaItem)
                }
            }
            
            self.items = tempItems
            if scenario == .completed || scenario == .completedWithFailuresAndSkips {
                self.summary = generateSummary(from: tempItems, allSuccessful: scenario == .completed)
            }
        }

        func fetchPreviewPHAssets(count: Int) async -> [PHAsset] {
            let authorizationStatus = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
            guard authorizationStatus == .authorized || authorizationStatus == .limited else {
                print("Preview: Photo Library access not granted. Cannot load preview assets.")
                return []
            }

            let fetchOptions = PHFetchOptions()
            fetchOptions.predicate = NSPredicate(format: "mediaType == %d || mediaType == %d", PHAssetMediaType.image.rawValue, PHAssetMediaType.video.rawValue)
            fetchOptions.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
            fetchOptions.fetchLimit = count
            
            let fetchResult = PHAsset.fetchAssets(with: fetchOptions)
            var assets: [PHAsset] = []
            fetchResult.enumerateObjects { asset, _, _ in
                assets.append(asset)
            }
            if assets.isEmpty {
                print("Preview: No suitable PHAssets found in the library for preview.")
            }
            return assets
        }
    }

    static var previews: some View {
        Group {
            PreviewContainer(scenario: .inProgress)
                .previewDisplayName("In Progress")

            PreviewContainer(scenario: .deletingOriginals)
                .previewDisplayName("Deleting Originals")

            PreviewContainer(scenario: .completed)
                .previewDisplayName("Completed (All Successful)")
            
            PreviewContainer(scenario: .completedWithFailuresAndSkips)
                .previewDisplayName("Completed (Mixed Results)")
        }
    }
}