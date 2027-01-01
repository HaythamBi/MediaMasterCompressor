import SwiftUI

/// View displayed when no media items are available
struct EmptyStateView: View {
    /// Whether the app has permission to access the photo library
    let hasPermission: Bool
    
    /// Action to request photo library permission
    let onRequestPermission: () -> Void
    
    /// Action to reload media
    let onReload: () -> Void
    
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "photo.on.rectangle")
                .font(.system(size: 48))
                .foregroundColor(.secondary)
            
            if hasPermission {
                // Has permission but no photos
                Text("No media found")
                    .font(.headline)
                
                Text("There are no photos or videos in your library. Add some photos or videos to get started with compression.")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 40)
                
                Button("Reload") {
                    onReload()
                }
                .padding(.top, 16)
            } else {
                // No permission yet
                Text("No media access")
                    .font(.headline)
                
                Text("Grant access to your photo library to start compressing photos and videos.")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 40)
                
                Button("Grant Access") {
                    onRequestPermission()
                }
                .padding(.top, 16)
            }
        }
    }
}