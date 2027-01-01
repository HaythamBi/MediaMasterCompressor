import SwiftUI

/// View for displaying compression progress and results
struct CompressionProgressView: View {
    /// Current progress value (0.0 to 1.0)
    let progress: Double
    
    /// All selected items
    let items: [MediaItem]
    
    /// Currently processing item
    let currentItem: MediaItem?
    
    /// Whether compression is complete
    let isComplete: Bool
    
    /// Summary of compression results
    let summary: Compression.Summary?
    
    /// Whether currently deleting original files
    let isDeletingOriginals: Bool
    
    /// Action when done button is tapped
    let onDone: () -> Void
    
    /// Action when see results button is tapped
    let onSeeResults: () -> Void
    
    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                if isComplete {
                    // Results summary
                    completionResultsView
                } else {
                    // Progress indicators
                    progressIndicatorView
                }
                
                // Progress details
                progressDetailsView
                
                // Action buttons
                actionButtonsView
            }
            .padding()
        }
    }
    
    /// View showing completion results
    private var completionResultsView: some View {
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .stroke(Color(.systemGray5), lineWidth: 10)
                    .frame(width: 120, height: 120)
                
                Circle()
                    .trim(from: 0, to: CGFloat(progress))
                    .stroke(Color.green, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                    .frame(width: 120, height: 120)
                    .rotationEffect(.degrees(-90))
                
                Image(systemName: "checkmark")
                    .font(.system(size: 40, weight: .bold))
                    .foregroundColor(.green)
            }
            
            Text("Compression Complete!")
                .font(.title2)
                .fontWeight(.bold)
            
            if let summary = summary {
                HStack(spacing: 20) {
                    VStack {
                        Text("\(summary.successfulItems)")
                            .font(.title)
                            .fontWeight(.bold)
                            .foregroundColor(.green)
                        Text("Successful")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    
                    VStack {
                        Text("\(summary.failedItems)")
                            .font(.title)
                            .fontWeight(.bold)
                            .foregroundColor(summary.failedItems > 0 ? .red : .secondary)
                        Text("Failed")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    
                    VStack {
                        Text(summary.formattedSpaceSaved)
                            .font(.title3)
                            .fontWeight(.bold)
                        Text("Saved")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                .padding()
                .background(Color(.secondarySystemBackground))
                .cornerRadius(12)
            }
        }
    }
    
    /// View showing compression progress
    private var progressIndicatorView: some View {
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .stroke(Color(.systemGray5), lineWidth: 10)
                    .frame(width: 120, height: 120)
                
                Circle()
                    .trim(from: 0, to: CGFloat(progress))
                    .stroke(Color.blue, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                    .frame(width: 120, height: 120)
                    .rotationEffect(.degrees(-90))
                
                VStack {
                    Text("\(Int(progress * 100))%")
                        .font(.title)
                        .fontWeight(.bold)
                    
                    if isDeletingOriginals {
                        Text("Deleting Originals")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
            }
            
            if let item = currentItem, !isDeletingOriginals {
                VStack(spacing: 4) {
                    Text(item.filename)
                        .font(.headline)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    
                    Text(item.isVideo ? "Video" : "Photo")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            } else if isDeletingOriginals {
                Text("Deleting original files...")
                    .font(.headline)
            }
        }
    }
    
    /// View showing progress details like thumbnails and stats
    private var progressDetailsView: some View {
        VStack(alignment: .leading, spacing: 16) {
            if !items.isEmpty {
                Text("Media Items")
                    .font(.headline)
                
                // Grid of thumbnails with status indicators
                LazyVGrid(columns: [
                    GridItem(.adaptive(minimum: 60, maximum: 80), spacing: 12)
                ], spacing: 12) {
                    ForEach(items) { item in
                        itemThumbnail(for: item)
                    }
                }
                .padding(.vertical, 8)
            }
            
            if let summary = summary, isComplete {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Compression Statistics")
                        .font(.headline)
                    
                    HStack {
                        Text("Original Size:")
                        Spacer()
                        Text(summary.formattedOriginalSize)
                            .fontWeight(.medium)
                    }
                    
                    HStack {
                        Text("Compressed Size:")
                        Spacer()
                        Text(summary.formattedCompressedSize)
                            .fontWeight(.medium)
                    }
                    
                    HStack {
                        Text("Space Saved:")
                        Spacer()
                        Text(summary.formattedSpaceSaved)
                            .fontWeight(.bold)
                            .foregroundColor(.green)
                    }
                    
                    HStack {
                        Text("Savings Percentage:")
                        Spacer()
                        Text("\(summary.percentageSaved)%")
                            .fontWeight(.bold)
                            .foregroundColor(.green)
                    }
                }
                .padding()
                .background(Color(.secondarySystemBackground))
                .cornerRadius(12)
            }
        }
    }
    
    /// View for action buttons
    private var actionButtonsView: some View {
        HStack {
            if isComplete {
                Button(action: onDone) {
                    Text("Done")
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color.blue)
                        .foregroundColor(.white)
                        .cornerRadius(12)
                        .font(.headline)
                }
            }
        }
        .padding(.top, 16)
    }
    
    /// Create a thumbnail for an item with status indicator
    private func itemThumbnail(for item: MediaItem) -> some View {
        VStack(spacing: 4) {
            ZStack(alignment: .bottomTrailing) {
                if let thumbnail = item.thumbnail {
                    Image(uiImage: thumbnail)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: 60, height: 60)
                        .cornerRadius(8)
                        .clipped()
                } else {
                    Rectangle()
                        .fill(Color(.systemGray4))
                        .frame(width: 60, height: 60)
                        .cornerRadius(8)
                        .overlay(
                            Image(systemName: item.isVideo ? "video" : "photo")
                                .foregroundColor(.white)
                        )
                }
                
                statusIndicator(for: item)
            }
        }
    }
    
    /// Create a status indicator for an item
    private func statusIndicator(for item: MediaItem) -> some View {
        ZStack {
            Circle()
                .fill(statusColor(for: item.status))
                .frame(width: 18, height: 18)
            
            if case .processing(let progress) = item.status {
                if progress > 0 {
                    Circle()
                        .trim(from: 0, to: CGFloat(progress))
                        .stroke(Color.white, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                        .frame(width: 12, height: 12)
                        .rotationEffect(.degrees(-90))
                } else {
                    ProgressView()
                        .scaleEffect(0.5)
                }
            } else {
                statusIcon(for: item.status)
                    .font(.system(size: 10))
                    .foregroundColor(.white)
            }
        }
    }
    
    /// Get the status color for an item
    private func statusColor(for status: ItemStatus) -> Color {
        switch status {
        case .idle:
            return .gray
        case .queued:
            return .orange
        case .processing:
            return .blue
        case .completed:
            return .green
        case .failed:
            return .red
        case .skipped:
            return .yellow
        }
    }
    
    /// Get the status icon for an item
    private func statusIcon(for status: ItemStatus) -> Image {
        switch status {
        case .idle:
            return Image(systemName: "circle")
        case .queued:
            return Image(systemName: "clock")
        case .processing:
            return Image(systemName: "arrow.clockwise")
        case .completed:
            return Image(systemName: "checkmark")
        case .failed:
            return Image(systemName: "xmark")
        case .skipped:
            return Image(systemName: "forward.fill")
        }
    }
}