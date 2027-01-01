import SwiftUI

/// Component displaying summary information about selected media
struct MediaSummaryCard: View {
    /// The selected media items
    let items: [MediaItem]
    
    /// The total size formatted string
    let totalSizeFormatted: String
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Selected Media")
                .font(.headline)
            
            HStack(spacing: 20) {
                VStack {
                    HStack(spacing: 4) {
                        Image(systemName: "photo.fill")
                            .foregroundColor(.blue)
                        Text("\(items.filter { !$0.isVideo }.count)")
                            .font(.headline)
                    }
                    Text("Photos")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                
                VStack {
                    HStack(spacing: 4) {
                        Image(systemName: "video.fill")
                            .foregroundColor(.blue)
                        Text("\(items.filter { $0.isVideo }.count)")
                            .font(.headline)
                    }
                    Text("Videos")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                VStack {
                    Text(totalSizeFormatted)
                        .font(.headline)
                    Text("Total Size")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
            }
            .padding()
            .background(Color(.secondarySystemBackground))
            .cornerRadius(12)
        }
    }
}