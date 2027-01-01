import SwiftUI
import UIKit // Add this import for UIScreen
import Photos

/// A grid view for displaying and selecting media items
struct MediaGridView: View {
    /// The media items to display
    @Binding var mediaItems: [MediaItem]
    
    /// The number of columns in the grid - will be determined dynamically
    var columns: Int { gridLayout.count } // Use gridLayout.count
    
    /// The spacing between items in the grid
    let spacing: CGFloat = 8
    
    /// The minimum number of items that can be selected
    var minimumSelection: Int = 1
    
    /// The maximum number of items that can be selected
    var maximumSelection: Int = Int.max
    
    /// The callback when selection changes
    var onSelectionChange: (([MediaItem]) -> Void)? = nil

    // State to track visible item indices
    @State private var visibleItemIndices: Set<Int> = []
    
    // Environment variable to detect horizontal size class
    @Environment(\.horizontalSizeClass) var horizontalSizeClass
    
    /// Computed property for selected items
    private var selectedItems: [MediaItem] {
        mediaItems.filter { $0.isSelected }
    }
    
    /// Helper to create the grid layout
    private var gridLayout: [GridItem] {
        let columnCount = horizontalSizeClass == .compact ? 3 : 5 // 3 columns for iPhone, 5 for iPad
        return Array(repeating: .init(.flexible(), spacing: spacing), count: columnCount)
    }
    
    var body: some View {
        ScrollView {
            ScrollViewReader { scrollViewProxy in // Added ScrollViewReader
                LazyVGrid(columns: gridLayout, spacing: spacing) {
                    // Use ForEach with identifiable items directly
                    ForEach(mediaItems.indices, id: \.self) { index in // Iterate over indices
                        let item = mediaItems[index]
                        mediaItemView(for: item)
                            .id(index) // Assign an ID for ScrollViewReader
                            .aspectRatio(1, contentMode: .fill) // Make the MediaItemView itself square
                            .clipped() // Restore clipped
                            .onAppear {
                                // print("DEBUG: Item \(index) appeared. ID: \(item.id)") // DEBUG REMOVED
                                visibleItemIndices.insert(index)
                                // loadThumbnailsForVisibleItems() is triggered by onChange(of: visibleItemIndices)
                            }
                            .onDisappear {
                                // print("DEBUG: Item \(index) disappeared. ID: \(item.id)") // DEBUG REMOVED
                                visibleItemIndices.remove(index)
                                // loadThumbnailsForVisibleItems() is triggered by onChange(of: visibleItemIndices)
                            }
                    }
                }
                .padding(.horizontal)
            }
        }
        .onChange(of: visibleItemIndices) { _ in // React to changes in visible items
            loadThumbnailsForVisibleItems()
        }
    }
    
    /// Creates a view for an individual media item
    /// - Parameter item: The media item
    /// - Returns: A view for the media item
    private func mediaItemView(for item: MediaItem) -> some View {
        MediaItemView(item: item)
            .onTapGesture {
                // Find the index of the item to modify its isSelected state
                // This ensures we are modifying the item within the @Binding mediaItems array
                if let index = mediaItems.firstIndex(where: { $0.id == item.id }) {
                    let isCurrentlySelected = mediaItems[index].isSelected
                    let newSelectedState = !isCurrentlySelected
                    let currentSelectionCount = selectedItems.count

                    if newSelectedState { // Trying to select
                        if currentSelectionCount < maximumSelection {
                            mediaItems[index].isSelected = true
                        }
                    } else { // Trying to deselect
                        // Allow deselection even if it goes below minimumSelection,
                        // as per typical UX where individual deselection is usually allowed.
                        // The minimumSelection might be more for "Select X items" type actions.
                        mediaItems[index].isSelected = false
                    }
                    // Call onSelectionChange after any modification
                    onSelectionChange?(mediaItems.filter { $0.isSelected })
                }
            }
    }
    
    /// Loads thumbnails for currently visible items and a few items before and after.
    private func loadThumbnailsForVisibleItems() {
        // print("DEBUG: loadThumbnailsForVisibleItems called. Visible indices: \(visibleItemIndices.sorted())") // DEBUG REMOVED
        let sortedVisibleIndices = visibleItemIndices.sorted()
        guard !sortedVisibleIndices.isEmpty else { return }

        // Determine the range of items to load/prefetch
        // For example, load visible items + 5 before and 5 after
        let prefetchBuffer = 5 
        let firstVisible = sortedVisibleIndices.first!
        let lastVisible = sortedVisibleIndices.last!

        let startIndex = max(0, firstVisible - prefetchBuffer)
        let endIndex = min(mediaItems.count - 1, lastVisible + prefetchBuffer)

        for i in startIndex...endIndex {
            if i >= 0 && i < mediaItems.count {
                let item = mediaItems[i]
                if item.thumbnail == nil && !item.isLoadingThumbnail { // Check isLoadingThumbnail
                    // It's important that MediaItem has an `isLoadingThumbnail` property
                    // to prevent multiple load attempts.
                    item.loadThumbnail { _ in }
                }
            }
        }
    }
    
    /// Load thumbnail for a media item at specific index
    /// - Parameter index: The index of the media item in the array
    private func loadThumbnailForItem(at index: Int) {
        guard index < mediaItems.count else { return }
        let item = mediaItems[index]
        
        // Skip if thumbnail already loaded
        if item.thumbnail != nil { return }

        // Create image options for faster loading
        let options = PHImageRequestOptions()
        options.deliveryMode = .fastFormat
        options.isNetworkAccessAllowed = true
        options.isSynchronous = false
        options.resizeMode = .fast
        
        // This tells Photos framework to prefetch all metadata, avoiding the "Missing prefetched properties" warning
        options.version = .current
        
        let size = CGSize(width: 200, height: 200)
        
        PHImageManager.default().requestImage(
            for: item.asset,
            targetSize: size,
            contentMode: .aspectFill,
            options: options
        ) { image, _ in
            // Fast thumbnail loaded
            if let image = image, item.thumbnail == nil { // Set if still nil
                DispatchQueue.main.async {
                    item.thumbnail = image // Update the @Published property
                }
            }
            // Then trigger high-quality load if needed (logic can be inside item.loadThumbnail or here)
            // For simplicity, assuming item.loadThumbnail handles both qualities or is called again for HQ.
            // If loadHighQualityThumbnail is still desired as a separate step:
            // self.loadHighQualityThumbnail(for: item) // Pass item
        }
    }
    
    /// Load high quality thumbnail after initial display
    /// - Parameter item: The media item
    private func loadHighQualityThumbnail(for item: MediaItem) {
        // This call will update item.thumbnail which is @Published
        item.loadThumbnail { _ in
            // The MediaItemView will observe the change directly.
            // No need to manually update mediaItems array here for the thumbnail.
        }
    }
    
    /// Toggles the selection of a media item
    /// - Parameter item: The media item to toggle
    private func toggleSelection(for itemToToggle: MediaItem) {
        // Find the item in the array if needed, or operate on itemToToggle directly
        // if its properties are correctly bound or observed.
        // Since itemToToggle is an ObservableObject, changing its isSelected property
        // will publish the change.
        
        if itemToToggle.isSelected {
            itemToToggle.isSelected = false
        } else {
            // Check if we've reached the maximum selection
            if selectedItems.count >= maximumSelection {
                // If so, don't allow more selection
                return
            }
            itemToToggle.isSelected = true
        }
        
        // Notify of selection change
        // The `selectedItems` computed property will reflect the changes
        // due to `itemToToggle.isSelected` being modified.
        onSelectionChange?(selectedItems)
    }
    
    /// Selects all media items up to the maximum selection limit
    /// - Returns: Whether all items were selected (true) or if selection was limited by the maximum (false)
    func selectAll() -> Bool {
        // Check if we need to limit selection due to maximum
        let canSelectAll = mediaItems.count <= maximumSelection
        let itemsToSelect = canSelectAll ? mediaItems.count : maximumSelection
        
        // Select items up to the limit
        for i in 0..<min(itemsToSelect, mediaItems.count) {
            if !mediaItems[i].isSelected {
                // mediaItems[i] is a struct or class instance.
                // If MediaItem is a struct, this creates a copy.
                // If MediaItem is a class, this is a reference.
                // The isSelected property is directly modified on the instance within the array.
                mediaItems[i].isSelected = true
            }
        }
        
        // Notify of selection change
        onSelectionChange?(selectedItems)
        
        // Return whether all items were selected
        return canSelectAll
    }
    
    /// Deselects all currently selected media items
    func deselectAll() {
        for i in 0..<mediaItems.count {
            if mediaItems[i].isSelected {
                mediaItems[i].isSelected = false
            }
        }
        
        // Notify of selection change
        onSelectionChange?(selectedItems)
    }
}

/// A view for a single media item in the grid
struct MediaItemView: View {
    /// The media item to display - now an ObservedObject
    @ObservedObject var item: MediaItem

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            // Thumbnail container with fixed aspect ratio and size constraints
            ZStack {
                if let thumbnail = item.thumbnail {
                    Image(uiImage: thumbnail)
                        .resizable()
                        .scaledToFill()
                        .clipped()
                } else {
                    // Placeholder while thumbnail loads
                    Rectangle()
                        .fill(Color.gray.opacity(0.2))
                        .overlay(
                            VStack {
                                ProgressView()
                                    .scaleEffect(0.7)
                                    .padding(.bottom, 2)
                                
                                // Show the appropriate icon based on media type
                                Image(systemName: item.isVideo ? "video.fill" : "photo.fill")
                                    .font(.system(size: 14))
                                    .foregroundColor(.gray)
                            }
                        )
                }
            }
            // .aspectRatio(1, contentMode: .fill) // Removed: Aspect ratio now handled by the caller in LazyVGrid
            .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity) // Fill available space provided by parent
            
            // Selected indicator
            if item.isSelected { // Use item.isSelected directly
                ZStack {
                    Circle()
                        .fill(Color.blue)
                        .frame(width: 24, height: 24)
                    
                    Image(systemName: "checkmark")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.white)
                }
                .padding(6)
            }
            
            // Video indicator
            if item.isVideo {
                HStack(spacing: 4) {
                    Image(systemName: "video.fill")
                        .font(.system(size: 12))
                    
                    if let duration = item.duration, duration > 0 {
                        Text(formatDuration(duration))
                            .font(.system(size: 10, weight: .medium))
                    }
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 4)
                .background(Color.black.opacity(0.7))
                .foregroundColor(.white)
                .cornerRadius(4)
                .padding(6)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            
            // Status Overlay
            statusOverlay()
                .padding(4) // Add some padding for the status overlay
            
        }
        .cornerRadius(8)
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(item.isSelected ? Color.blue : Color.clear, lineWidth: 3) // Use item.isSelected
                .allowsHitTesting(false) // Don't interfere with taps
        )
        // Set a fixed frame for consistency regardless of selection state
        .contentShape(Rectangle())
    }

    @ViewBuilder
    private func statusOverlay() -> some View {
        Group {
            switch item.status {
            case .processing(let progress):
                VStack {
                    ProgressView(value: progress)
                        .progressViewStyle(LinearProgressViewStyle(tint: .white))
                        .frame(height: 4)
                    Text("Compressing...")
                        .font(.caption2)
                        .foregroundColor(.white)
                }
                .padding(4)
                .background(Color.black.opacity(0.6))
                .cornerRadius(4)
            case .completed(_): // Changed 'let spaceSaved' to '_' to fix unused variable warning
                VStack {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(.green)
                    Text("Done")
                        .font(.caption2)
                        .foregroundColor(.white)
                    // Text("Saved: \(formattedSize(bytes: spaceSaved))") // Already in MediaItem
                    //     .font(.caption2)
                    //     .foregroundColor(.white)
                }
                .padding(4)
                .background(Color.black.opacity(0.6))
                .cornerRadius(4)
            case .failed(let error):
                VStack {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(.red)
                    Text(error?.localizedDescription ?? "Failed")
                        .font(.caption2)
                        .foregroundColor(.white)
                        .lineLimit(2)
                        .multilineTextAlignment(.center)
                }
                .padding(4)
                .background(Color.black.opacity(0.6))
                .cornerRadius(4)
            case .skipped(let message):
                VStack {
                    Image(systemName: "arrow.uturn.right.circle.fill") // Using an icon suggesting a skip or no-op
                        .foregroundColor(.yellow)
                    Text(message)
                        .font(.caption2)
                        .foregroundColor(.white)
                        .lineLimit(2)
                        .multilineTextAlignment(.center)
                }
                .padding(4)
                .background(Color.black.opacity(0.6))
                .cornerRadius(4)
            case .idle, .queued:
                EmptyView() // No overlay for idle or queued status
            }
        }
    }
    
    /// Format the duration to a reader friendly string
    /// - Parameter seconds: The duration in seconds
    /// - Returns: A formatted duration string
    private func formatDuration(_ seconds: Double) -> String {
        if seconds < 60 {
            return String(format: "0:%02d", Int(seconds))
        } else {
            let minutes = Int(seconds) / 60
            let remainingSeconds = Int(seconds) % 60
            return String(format: "%d:%02d", minutes, remainingSeconds)
        }
    }
}

struct MediaGridView_Previews: PreviewProvider {

    // Helper struct to load async data for previews
    struct PreviewContainer: View {
        @State private var mediaItemsState: [MediaItem]? = nil
        let onSelectionChangeAction: (([MediaItem]) -> Void)? = { selected in print("Preview: Selection changed to \(selected.count) items") }

        var body: some View {
            if let loadedItems = mediaItemsState {
                // Use a @State variable for the binding, initialized with loadedItems
                // This is a common pattern for previews needing a @Binding to @State
                StatefulMediaGridView(initialItems: loadedItems, onSelectionChange: onSelectionChangeAction)
            } else {
                ProgressView("Loading Preview Data for MediaGridView...")
                    .task {
                        await loadPreviewData()
                    }
            }
        }
        
        // Inner struct to manage the @State needed for the @Binding in MediaGridView
        struct StatefulMediaGridView: View {
            @State var itemsForBinding: [MediaItem]
            let onSelectionChange: (([MediaItem]) -> Void)?

            init(initialItems: [MediaItem], onSelectionChange: (([MediaItem]) -> Void)?) {
                _itemsForBinding = State(initialValue: initialItems)
                self.onSelectionChange = onSelectionChange
            }

            var body: some View {
                MediaGridView(
                    mediaItems: $itemsForBinding,
                    onSelectionChange: onSelectionChange
                )
            }
        }


        func loadPreviewData() async {
            let fetchedAssets = await fetchPreviewPHAssets(count: 10) // Fetch more items for grid view
            var tempItems: [MediaItem] = []

            if fetchedAssets.isEmpty {
                print("Preview (MediaGridView): No PHAssets found. Previews might be limited or show empty state.")
            } else {
                for (index, asset) in fetchedAssets.enumerated() {
                    let mediaItem = await MediaItem.create(from: asset, id: "preview_grid_\(asset.localIdentifier)")
                    // For MediaGridView, initial status is typically .idle
                    // Some items can be pre-selected for preview variety
                    if index < 2 { // Select first two items for preview
                         await MainActor.run { mediaItem.isSelected = true }
                    }
                    await MainActor.run { mediaItem.status = .idle }
                    tempItems.append(mediaItem)
                }
            }
            // Simulate some items having different statuses for preview
            if tempItems.count > 2 {
                await MainActor.run { tempItems[2].status = .processing(progress: 0.5) }
            }
            if tempItems.count > 3 {
                 await MainActor.run { tempItems[3].status = .completed(spacesSaved: 1024 * 500) } // 500KB saved
            }
             if tempItems.count > 4 {
                await MainActor.run { tempItems[4].status = .failed(error: NSError(domain: "PreviewError", code: 1, userInfo: [NSLocalizedDescriptionKey: "Simulated failure"])) }
            }
            if tempItems.count > 5 {
                await MainActor.run { tempItems[5].status = .skipped(message: "Too small") }
            }

            self.mediaItemsState = tempItems
        }

        func fetchPreviewPHAssets(count: Int) async -> [PHAsset] {
            let authorizationStatus = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
            guard authorizationStatus == .authorized || authorizationStatus == .limited else {
                print("Preview (MediaGridView): Photo Library access not granted. Cannot load preview assets.")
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
                print("Preview (MediaGridView): No suitable PHAssets found in the library for preview.")
            }
            return assets
        }
    }

    static var previews: some View {
        // Preview with items
        PreviewContainer()
            .previewDisplayName("With Items")
            .previewLayout(.sizeThatFits)
            .frame(height: 500) // Adjust height as needed for grid

        // Preview with no items
        MediaGridView(mediaItems: .constant([]), onSelectionChange: { _ in })
            .previewDisplayName("No Items")
            .previewLayout(.sizeThatFits)
            .frame(height: 100)
    }
}