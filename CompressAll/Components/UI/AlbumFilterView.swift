import SwiftUI
import Photos

/// A filter view that allows users to select from photo albums, media types, and file size
struct AlbumFilterView: View {
    @Binding var selectedAlbum: PhotoAlbum?
    @Binding var selectedMediaType: MediaTypeFilter
    @Binding var minimumSizeMB: Double
    
    @State private var albums: [PhotoAlbum] = []
    @State private var isLoadingAlbums = false
    @State private var showingAlbumPicker = false
    
    private let photoLibraryService = PhotoLibraryService.shared
    
    var body: some View {
        VStack(spacing: 12) {
            // Album Filter
            albumFilterSection
            
            // Media Type Filter (smaller, secondary)
            mediaTypeFilterSection
            
            // Size Filter
            sizeFilterSection
        }
        .padding(.horizontal)
        .padding(.top, 8)
        .onAppear {
            loadAlbums()
        }
        .sheet(isPresented: $showingAlbumPicker) {
            albumPickerSheet
        }
    }
    
    // MARK: - Album Filter Section
    private var albumFilterSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Album")
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(.primary)
                
                Spacer()
                
                if isLoadingAlbums {
                    ProgressView()
                        .scaleEffect(0.8)
                }
            }
            
            // Album Picker Button
            Button(action: {
                showingAlbumPicker.toggle()
            }) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(selectedAlbum?.title ?? "All Photos")
                            .font(.system(size: 16, weight: .medium))
                            .foregroundColor(.primary)
                        
                        if let album = selectedAlbum {
                            Text("\(album.assetCount) items")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        } else if !albums.isEmpty {
                            let totalCount = albums.reduce(0) { $0 + $1.assetCount }
                            Text("\(totalCount) items")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                    
                    Spacer()
                    
                    Image(systemName: "chevron.down")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color.secondary.opacity(0.1))
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(Color.secondary.opacity(0.3), lineWidth: 0.5)
                        )
                )
            }
            .disabled(isLoadingAlbums)
        }
    }
    
    // MARK: - Media Type Filter Section
    private var mediaTypeFilterSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Media Type")
                .font(.caption)
                .fontWeight(.medium)
                .foregroundColor(.secondary)
            
            // Compact segmented control for media types
            Picker("Media Type", selection: $selectedMediaType) {
                Text("All").tag(MediaTypeFilter.all)
                Text("Photos").tag(MediaTypeFilter.photos)
                Text("Videos").tag(MediaTypeFilter.videos)
                Text("Screenshots").tag(MediaTypeFilter.screenshots)
                Text("Favorites").tag(MediaTypeFilter.favorites)
            }
            .pickerStyle(SegmentedPickerStyle())
            .scaleEffect(0.9) // Make it slightly smaller
        }
    }
    
    // MARK: - Size Filter Section
    private var sizeFilterSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Minimum Size")
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundColor(.secondary)
                
                Spacer()
                
                Text(sizeDisplayText)
                    .font(.caption)
                    .foregroundColor(.blue)
                    .fontWeight(.medium)
            }
            
            // Size slider
            HStack {
                Image(systemName: "doc.fill")
                    .foregroundColor(.secondary)
                    .font(.caption2)
                
                Slider(
                    value: $minimumSizeMB,
                    in: 0...50,
                    step: 0.5
                ) {
                    Text("Size Filter")
                } minimumValueLabel: {
                    Text("Any")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                } maximumValueLabel: {
                    Text("50MB")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
                .accentColor(.blue)
            }
        }
        .padding(.vertical, 4)
    }
    
    // MARK: - Computed Properties
    private var sizeDisplayText: String {
        if minimumSizeMB == 0 {
            return "Any Size"
        } else if minimumSizeMB < 1 {
            return String(format: "%.1f MB+", minimumSizeMB)
        } else {
            return String(format: "%.0f MB+", minimumSizeMB)
        }
    }
    
    // MARK: - Helper Methods
    private func loadAlbums() {
        isLoadingAlbums = true
        
        Task {
            let fetchedAlbums = await photoLibraryService.fetchPhotoAlbums()
            
            await MainActor.run {
                self.albums = fetchedAlbums
                self.isLoadingAlbums = false
            }
        }
    }
}

// MARK: - Album Picker Sheet
extension AlbumFilterView {
    private var albumPickerSheet: some View {
        NavigationView {
            AlbumPickerView(
                albums: albums,
                selectedAlbum: $selectedAlbum,
                isPresented: $showingAlbumPicker
            )
        }
    }
}

// MARK: - Album Picker View
struct AlbumPickerView: View {
    let albums: [PhotoAlbum]
    @Binding var selectedAlbum: PhotoAlbum?
    @Binding var isPresented: Bool
    
    @State private var searchText = ""
    
    private var filteredAlbums: [PhotoAlbum] {
        if searchText.isEmpty {
            return albums
        } else {
            return albums.filter { album in
                album.title.localizedCaseInsensitiveContains(searchText)
            }
        }
    }
    
    var body: some View {
        VStack(spacing: 0) {
            // Search bar
            searchBar
            
            // Albums list
            albumsList
        }
        .navigationTitle("Select Album")
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button("Done") {
                    isPresented = false
                }
            }
        }
    }
    
    private var searchBar: some View {
        VStack {
            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(.secondary)
                
                TextField("Search albums...", text: $searchText)
                    .textFieldStyle(PlainTextFieldStyle())
                
                if !searchText.isEmpty {
                    Button(action: {
                        searchText = ""
                    }) {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(.secondary)
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color.secondary.opacity(0.1))
            )
            .padding(.horizontal)
            .padding(.top, 8)
            
            Divider()
                .padding(.top, 8)
        }
    }
    
    private var albumsList: some View {
        List {
            // "All Photos" option
            AlbumRowView(
                title: "All Photos",
                assetCount: albums.reduce(0) { $0 + $1.assetCount },
                isSelected: selectedAlbum == nil,
                albumType: nil
            ) {
                selectedAlbum = nil
                isPresented = false
            }
            
            // Albums sections
            if !filteredAlbums.isEmpty {
                ForEach(groupedAlbums.keys.sorted(), id: \.self) { section in
                    Section(header: Text(section).font(.caption).fontWeight(.medium)) {
                        ForEach(groupedAlbums[section] ?? [], id: \.identifier) { album in
                            AlbumRowView(
                                title: album.title,
                                assetCount: album.assetCount,
                                isSelected: selectedAlbum?.identifier == album.identifier,
                                albumType: album.albumType
                            ) {
                                selectedAlbum = album
                                isPresented = false
                            }
                        }
                    }
                }
            }
        }
        .listStyle(PlainListStyle())
    }
    
    private var groupedAlbums: [String: [PhotoAlbum]] {
        var grouped: [String: [PhotoAlbum]] = [:]
        
        for album in filteredAlbums {
            let section: String
            switch album.albumType {
            case .smart(let subtype):
                section = smartAlbumSectionName(for: subtype)
            case .userCreated:
                section = "My Albums"
            case .shared:
                section = "Shared Albums"
            case .synced:
                section = "Synced Albums"
            case .imported:
                section = "Imported"
            }
            
            if grouped[section] == nil {
                grouped[section] = []
            }
            grouped[section]?.append(album)
        }
        
        return grouped
    }
    
    private func smartAlbumSectionName(for subtype: PHAssetCollectionSubtype) -> String {
        switch subtype {
        case .smartAlbumUserLibrary, .smartAlbumRecentlyAdded:
            return "Library"
        case .smartAlbumFavorites:
            return "Favorites"
        case .smartAlbumScreenshots, .smartAlbumSelfPortraits:
            return "Photos"
        case .smartAlbumVideos, .smartAlbumSlomoVideos, .smartAlbumTimelapses:
            return "Videos"
        case .smartAlbumPanoramas, .smartAlbumBursts, .smartAlbumLivePhotos:
            return "Special"
        default:
            return "Smart Albums"
        }
    }
}

// MARK: - Album Row View
struct AlbumRowView: View {
    let title: String
    let assetCount: Int
    let isSelected: Bool
    let albumType: PhotoAlbum.AlbumType?
    let onTap: () -> Void
    
    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                // Album type icon
                Image(systemName: albumIcon)
                    .font(.system(size: 20))
                    .foregroundColor(albumIconColor)
                    .frame(width: 28)
                
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 16, weight: .medium))
                        .foregroundColor(.primary)
                    
                    Text("\(assetCount) items")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                if isSelected {
                    Image(systemName: "checkmark")
                        .foregroundColor(.blue)
                        .font(.system(size: 16, weight: .semibold))
                }
            }
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(PlainButtonStyle())
    }
    
    private var albumIcon: String {
        guard let albumType = albumType else {
            return "photo.on.rectangle.angled" // "All Photos"
        }
        switch albumType {
        case .smart(let subtype):
            switch subtype {
            case .smartAlbumUserLibrary:     return "photo.on.rectangle.angled"
            case .smartAlbumFavorites:       return "heart.fill"
            case .smartAlbumRecentlyAdded:   return "clock.fill"
            case .smartAlbumScreenshots:     return "camera.viewfinder"
            case .smartAlbumSelfPortraits:   return "person.crop.circle"
            case .smartAlbumPanoramas:       return "pano.fill"
            case .smartAlbumVideos:          return "video.fill"
            case .smartAlbumSlomoVideos:     return "slowmo"
            case .smartAlbumTimelapses:      return "timelapse"
            case .smartAlbumBursts:          return "square.stack.3d.down.right.fill"
            case .smartAlbumLivePhotos:      return "livephoto"
            default:                         return "folder.fill"
            }
        case .userCreated:  return "folder.fill"
        case .shared:       return "person.2.fill"
        case .synced:       return "arrow.triangle.2.circlepath"
        case .imported:     return "square.and.arrow.down.fill"
        }
    }
    
    private var albumIconColor: Color {
        guard let albumType = albumType else {
            return .blue
        }
        switch albumType {
        case .smart(let subtype):
            switch subtype {
            case .smartAlbumFavorites:   return .pink
            case .smartAlbumVideos, .smartAlbumSlomoVideos, .smartAlbumTimelapses:
                return .purple
            default:                     return .blue
            }
        case .userCreated:  return .blue
        case .shared:       return .green
        case .synced:       return .orange
        case .imported:     return .teal
        }
    }
}
