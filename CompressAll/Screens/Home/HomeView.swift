import SwiftUI
import Photos
#if canImport(UIKit)
import UIKit
#endif

/// The main home view for browsing and selecting media
struct HomeView: View {
    /// The view model for the home view
    @StateObject private var viewModel = HomeViewModel()
    
    /// Whether to show the photo permission request alert
    @State private var showPermissionAlert = false
    
    /// Whether to show the compression view
    @State private var showCompressionView = false
    
    /// Whether to show the donation view
    @State private var showDonationView = false
    
    /// Whether all items are selected
    @State private var allItemsSelected = false
    
    /// The environment presentation mode
    @Environment(\.presentationMode) var presentationMode
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    
    var body: some View {
        content
    }

    @ViewBuilder
    private var content: some View {
        if horizontalSizeClass == .compact {
            NavigationView {
                mainVStackContent
            }
            #if !os(macOS)
            .navigationViewStyle(StackNavigationViewStyle()) // Recommended for iPhone
            #endif
        } else {
            // For iPad, NavigationSplitView in ContentView provides the context
            mainVStackContent
        }
    }
    
    private var mainVStackContent: some View {
        VStack {
            // Album and Media Type Filters
            AlbumFilterView(
                selectedAlbum: $viewModel.selectedAlbum,
                selectedMediaType: $viewModel.mediaTypeFilter,
                minimumSizeMB: $viewModel.minimumSizeMB
            )
                
                if viewModel.isLoading {
                    // Loading indicator
                    Spacer()
                    ProgressView("Loading media...")
                    Spacer()
                } else if viewModel.isBatchSelecting {
                    // Batch selection in progress
                    Spacer()
                    BatchSelectionProgressView(
                        progress: viewModel.batchSelectionProgress,
                        status: viewModel.batchSelectionStatus,
                        onCancel: {
                            viewModel.cancelBatchSelection()
                        }
                    )
                    Spacer()
                } else if viewModel.mediaItems.isEmpty {
                    // Empty state
                    Spacer()
                    EmptyStateView(
                        hasPermission: viewModel.hasPhotoLibraryPermission,
                        onRequestPermission: requestPhotoLibraryPermission,
                        onReload: viewModel.reloadMedia
                    )
                    Spacer()
                } else {
                    // Media grid
                    MediaGridView(
                        mediaItems: $viewModel.mediaItems,
                        onSelectionChange: { selectedItems in
                            viewModel.updateSelectedItems(selectedItems)
                            
                            // Update allItemsSelected state based on whether all items are selected
                            let allSelected = selectedItems.count == viewModel.mediaItems.count && !viewModel.mediaItems.isEmpty
                            let noneSelected = selectedItems.isEmpty
                            
                            // Only update if state actually changes to avoid infinite loop
                            if allSelected != allItemsSelected && allSelected {
                                allItemsSelected = true
                            } else if noneSelected && allItemsSelected {
                                allItemsSelected = false
                            }
                        }
                    )
                    .frame(maxWidth: .infinity, maxHeight: .infinity) // Ensure MediaGridView gets space to layout
                   
                    // Footer with selection info and button
                    selectionFooter
                }
            }
            .sheet(isPresented: $showCompressionView, onDismiss: {
                // This code runs when the sheet is dismissed
                allItemsSelected = false // Reset the select all state
                viewModel.forceReloadMedia() // Reloads data and clears selection in view model
            }) {
                CompressionView(
                    selectedItems: viewModel.selectedItems,
                    onDismiss: { // This is CompressionView's internal dismiss action
                        showCompressionView = false // Just hide the sheet
                    }
                )
            }
            .sheet(isPresented: $showDonationView) {
                DonationView()
            }
            .alert(isPresented: $showPermissionAlert) {
                createPermissionAlert()
            }
            .onAppear {
                checkPermissionAndLoadMedia()
            }
            // Apply navigation elements directly to the VStack.
            // These will be picked up by NavigationView on iPhone
            // or NavigationSplitView's detail context on iPad.
            .navigationTitle("CompressAll")
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button(action: {
                        toggleSelectAll()
                    }) {
                        HStack(spacing: 4) {
                            Image(systemName: getSelectButtonIcon())
                                .foregroundColor(getSelectButtonColor())
                            Text(getSelectButtonTitle())
                        }
                        .animation(.easeInOut(duration: 0.2), value: allItemsSelected)
                    }
                    .disabled(viewModel.mediaItems.isEmpty || viewModel.isLoading || viewModel.isBatchSelecting)
                }
                ToolbarItemGroup(placement: .navigationBarTrailing) {
                    Button(action: {
                        showDonationView = true
                    }) {
                        Image(systemName: "heart.fill")
                            .foregroundColor(.pink)
                    }
                    
                    Button(action: {
                        viewModel.forceReloadMedia()
                        // Reset selection state when reloading
                        allItemsSelected = false
                    }) {
                        Image(systemName: "arrow.clockwise")
                    }
                    .disabled(viewModel.isLoading || viewModel.isBatchSelecting)
                }
            }
    }
    
    /// Footer view with selection info and compression button
    private var selectionFooter: some View {
        VStack(spacing: 0) {
            Divider()
            
            HStack {
                // Selection count
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(viewModel.selectedItems.count) items selected")
                        .font(.headline)
                    
                    HStack(spacing: 4) {
                        Image(systemName: "photo.fill")
                        Text("\(viewModel.selectedPhotosCount) photos")
                        
                        Text("•")
                            .foregroundColor(.secondary)
                        
                        Image(systemName: "video.fill")
                        Text("\(viewModel.selectedVideosCount) videos")
                    }
                    .font(.caption)
                    .foregroundColor(.secondary)
                }
                
                Spacer()
                
                // Compress button
                Button(action: {
                    showCompressionView = true
                }) {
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
                .disabled(viewModel.selectedItems.isEmpty)
                .opacity(viewModel.selectedItems.isEmpty ? 0.5 : 1.0)
            }
            .padding()
            .background(Color.primary.opacity(0.05))
        }
    }
    
    /// Check photo library permission and load media if authorized
    private func checkPermissionAndLoadMedia() {
        let status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        
        switch status {
        case .authorized, .limited:
            viewModel.reloadMedia()
        case .notDetermined:
            requestPhotoLibraryPermission()
        case .denied, .restricted:
            showPermissionAlert = true
        @unknown default:
            break
        }
    }
    
    /// Request permission to access the photo library
    private func requestPhotoLibraryPermission() {
        PHPhotoLibrary.requestAuthorization(for: .readWrite) { status in
            DispatchQueue.main.async {
                if status == .authorized || status == .limited {
                    viewModel.reloadMedia()
                } else {
                    showPermissionAlert = true
                }
            }
        }
    }
    
    /// Open the app settings in iOS Settings
    private func openSettings() {
        #if canImport(UIKit)
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
        #endif
    }
    
    /// Create an alert for photo library permission issues
    private func createPermissionAlert() -> Alert {
        Alert(
            title: Text("Photo Library Access Required"),
            message: Text("CompressAll needs access to your photo library to compress photos and videos. Please grant access in Settings."),
            primaryButton: .default(Text("Open Settings")) {
                openSettings()
            },
            secondaryButton: .cancel()
        )
    }
    
    /// Toggle between selecting all media items and deselecting all items
    private func toggleSelectAll() {
        if allItemsSelected {
            // Deselect all items
            for i in 0..<viewModel.mediaItems.count {
                if viewModel.mediaItems[i].isSelected {
                    let item = viewModel.mediaItems[i]
                    let mutableItem = item
                    mutableItem.isSelected = false
                    viewModel.mediaItems[i] = mutableItem
                }
            }
            allItemsSelected = false
        } else {
            // Select all items without an arbitrary limit
            let totalItems = viewModel.mediaItems.count
            
            // Use batch selection for large numbers of items to prevent UI freezing
            if totalItems > 1000 {
                // Show a progress indicator for large selections
                viewModel.startBatchSelection()
            } else {
                // For smaller collections, select all at once
                for i in 0..<viewModel.mediaItems.count {
                    if !viewModel.mediaItems[i].isSelected {
                        let item = viewModel.mediaItems[i] 
                        let mutableItem = item
                        mutableItem.isSelected = true
                        viewModel.mediaItems[i] = mutableItem
                    }
                }
                allItemsSelected = true
            }
        }
        
        // Update selected items in viewModel
        viewModel.updateSelectedItems(viewModel.mediaItems.filter { $0.isSelected })
    }
    
    /// Get the appropriate icon for the select button based on current state
    private func getSelectButtonIcon() -> String {
        if viewModel.selectedItems.count == 0 {
            return "checkmark.square"
        } else if allItemsSelected {
            return "minus.square.fill"
        } else {
            return "checkmark.square.fill"
        }
    }
    
    /// Get the appropriate title for the select button based on current state
    private func getSelectButtonTitle() -> String {
        if viewModel.selectedItems.count == 0 {
            return "Select All"
        } else if allItemsSelected {
            return "Deselect All"
        } else {
            return "Select All (\(viewModel.selectedItems.count) selected)"
        }
    }
    
    /// Get the appropriate color for the select button based on current state
    private func getSelectButtonColor() -> Color {
        if viewModel.selectedItems.count == 0 {
            return .blue
        } else if allItemsSelected {
            return .red
        } else {
            return .green
        }
    }
}

struct HomeView_Previews: PreviewProvider {
    static var previews: some View {
        HomeView()
    }
}
