import SwiftUI

/// Footer view with selection info and compression button
struct SelectionFooterView: View {
    /// Number of selected items
    let selectedCount: Int
    
    /// Number of selected photos
    let photoCount: Int
    
    /// Number of selected videos
    let videoCount: Int
    
    /// Action when compress button is tapped
    let onCompressButtonTap: () -> Void
    
    var body: some View {
        VStack(spacing: 0) {
            Divider()
            
            HStack {
                // Selection count
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(selectedCount) items selected")
                        .font(.headline)
                    
                    HStack(spacing: 4) {
                        Image(systemName: "photo.fill")
                        Text("\(photoCount) photos")
                        
                        Text("•")
                            .foregroundColor(.secondary)
                        
                        Image(systemName: "video.fill")
                        Text("\(videoCount) videos")
                    }
                    .font(.caption)
                    .foregroundColor(.secondary)
                }
                
                Spacer()
                
                // Compress button
                Button(action: onCompressButtonTap) {
                    HStack {
                        Image(systemName: "arrow.down.doc")
                        Text("Compress")
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(Color.blue)
                    .foregroundColor(.white)
                    .cornerRadius(8)
                }
                .disabled(selectedCount == 0)
                .opacity(selectedCount == 0 ? 0.5 : 1.0)
            }
            .padding()
            .background(Color(UIColor.systemBackground))
        }
    }
}