import SwiftUI

/// Picker for selecting media type filters
struct MediaTypeFilterPicker: View {
    /// The selected filter (bound to parent view)
    @Binding var selectedFilter: MediaTypeFilter
    
    var body: some View {
        Picker("Media Type", selection: $selectedFilter) {
            Text(MediaTypeFilter.all.displayName).tag(MediaTypeFilter.all)
            Text(MediaTypeFilter.photos.displayName).tag(MediaTypeFilter.photos)
            Text(MediaTypeFilter.videos.displayName).tag(MediaTypeFilter.videos)
        }
        .pickerStyle(SegmentedPickerStyle())
        .padding(.horizontal)
        .padding(.top, 8)
    }
}