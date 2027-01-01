import SwiftUI
import Photos
import PhotosUI
import UserNotifications
import UIKit
import Combine

/// The view for compressing selected media items
struct CompressionView: View {
    /// The selected media items to compress
    let selectedItems: [MediaItem]
    
    /// The callback to call when the view is dismissed
    let onDismiss: () -> Void
    
    /// View model for compression configuration and processing
    @StateObject var viewModel = CompressionViewModel()
    
    /// Whether to show the donation popup
    @State private var showDonationPopup = false
    
    /// Whether to show the pre-compression warning
    @State private var showPreCompressionWarning = false
    
    /// Size analysis for selected items
    @State private var sizeAnalysis: FileSizeAnalyzer.SizeAnalysis?
    
    /// The environment presentation mode
    @Environment(\.presentationMode) var presentationMode
    @Environment(\.scenePhase) var scenePhase
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    
    var body: some View {
        content
    }

    @ViewBuilder
    private var content: some View {
        if horizontalSizeClass == .compact {
            NavigationView {
                compressionContent
            }
            .navigationViewStyle(.stack) // Use stack style for modal presentation on iPhone
        } else {
            // For iPad, this view is typically presented modally or within a NavigationSplitView detail.
            // If presented modally, it should manage its own navigation context if needed.
            // If part of a split view, it might not need its own NavigationView.
            // For simplicity and consistency with modal presentation, we'll provide a NavigationView.
            // However, if this view is *always* a detail in a NavigationSplitView,
            // the NavigationView might be redundant. Assuming modal presentation for now.
            NavigationView { // Or remove if it's always a detail view on iPad
                compressionContent
            }
            .navigationViewStyle(.stack) // Or .automatic for iPad modal
        }
    }
    
    private var compressionContent: some View {
        Group { // Use Group to avoid repeating navigation modifiers
            if viewModel.isCompressing || viewModel.isComplete {
                // Compression progress or results
                CompressionProgressView(
                    progress: viewModel.progress,
                    items: selectedItems,
                    currentItem: viewModel.currentItem,
                    isComplete: viewModel.isComplete,
                    summary: viewModel.compressionSummary,
                    isDeletingOriginals: viewModel.isDeletingOriginals,
                    onDone: {
                        dismiss()
                    },
                    onSeeResults: {
                        dismiss()
                    }
                )
                .navigationTitle(viewModel.isComplete ? "Compression Complete" : "Compressing")
                .toolbar {
                    ToolbarItem(placement: .navigationBarLeading) {
                        if viewModel.isCompressing && !viewModel.isComplete {
                            Button(role: .destructive) {
                                viewModel.cancelCompression()
                            } label: {
                                Text("Cancel")
                                    .foregroundColor(.red)
                            }
                        }
                    }
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button("Close") {
                            dismiss()
                        }
                    }
                }
            } else {
                // Compression settings
                // Replaced settingsView with the new extracted view
                CompressionSettingsMainView(
                    viewModel: viewModel,
                    selectedItems: selectedItems,
                    startCompressionAction: startCompression
                )
                .navigationTitle("Compression Settings") // Added a title for clarity
                .navigationBarItems(
                    leading: Button("Cancel") {
                        dismiss()
                    },
                    trailing: Button("Start") {
                        startCompression()
                    }
                    .disabled(viewModel.isCompressing) // Disable start if already compressing
                )
            }
        }
        .onAppear {
            viewModel.loadSettings()
        }
        // Navigation modifiers are now handled within the conditional content (CompressionProgressView or CompressionSettingsMainView)
        // .navigationTitle(viewModel.isComplete ? "Compression Complete" : (viewModel.isCompressing ? "Compressing" : "Compression Settings"))
        // .navigationBarItems(
        //     leading: (viewModel.isCompressing || viewModel.isComplete) ? nil : Button("Cancel") { // Show Cancel only for settings
        //         dismiss()
        //     },
        //     trailing: (viewModel.isCompressing || viewModel.isComplete) ? Button("Close") { // Show Close for progress/complete
        //         dismiss()
        //     } : Button("Start") { // Show Start for settings
        //         startCompression()
        //     }
        //     .disabled(viewModel.isCompressing && !viewModel.isComplete) // Disable Start if compressing, enable Close if complete
        // )
        .alert(isPresented: $viewModel.showPhotoLibraryErrorAlert) {
            createAlert()
        }
        .onChange(of: scenePhase) { newPhase in
            if newPhase == .active {
                print("App became active. Consider re-checking permissions if needed.")
            }
        }
        .onChange(of: viewModel.isComplete) { isComplete in
            if isComplete && viewModel.compressionSummary?.successfulItems ?? 0 > 0 {
                // Show donation popup after successful compression
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                    showDonationPopup = true
                }
            }
        }
        .overlay {
            if showDonationPopup {
                DonationPopupView(isPresented: $showDonationPopup)
            }
        }
        .sheet(isPresented: $showPreCompressionWarning) {
            if let analysis = sizeAnalysis {
                PreCompressionWarningView(
                    analysis: analysis,
                    onProceed: {
                        print("🎯 [Sheet] User pressed Proceed")
                        showPreCompressionWarning = false
                        viewModel.startCompressionProcess(items: selectedItems)
                    },
                    onCancel: {
                        print("🎯 [Sheet] User pressed Cancel")
                        showPreCompressionWarning = false
                    },
                    onShowSettings: {
                        print("🎯 [Sheet] User pressed Show Settings")
                        showPreCompressionWarning = false
                        // Could navigate to compression settings if needed
                    }
                )
                .onAppear {
                    print("🎯 [Sheet] Analysis available, showing PreCompressionWarningView")
                    print("🎯 [Sheet] Analysis details: totalSize=\(analysis.totalSize), warningLevel=\(analysis.warningLevel)")
                }
            } else {
                // Fallback view in case analysis is nil
                VStack {
                    Text("Loading analysis...")
                    ProgressView()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(.systemBackground))
                .onAppear {
                    print("❌ [Sheet] Analysis is NIL, showing fallback loading view")
                }
            }
        }
        .onChange(of: showPreCompressionWarning) { newValue in
            print("🔄 [State] showPreCompressionWarning changed to: \(newValue)")
            if newValue {
                print("🔄 [State] Sheet is being presented, sizeAnalysis is nil: \(sizeAnalysis == nil)")
            }
        }
    }
    
    /// Start the compression process
    private func startCompression() {
        print("🔧 [CompressionView] startCompression() called")
        print("🔧 [CompressionView] selectedItems count: \(selectedItems.count)")
        
        // Check if we should show warning for large files
        if shouldShowLargeFileWarning() {
            print("🔧 [CompressionView] shouldShowLargeFileWarning = true")
            
            // First, compute the analysis synchronously to avoid race conditions
            print("🔧 [CompressionView] Starting file analysis...")
            let analysis = FileSizeAnalyzer.shared.analyzeFiles(selectedItems)
            print("🔧 [CompressionView] Analysis completed: totalSize=\(analysis.totalSize), warningLevel=\(analysis.warningLevel)")
            
            // Reset state and set analysis atomically
            print("🔧 [CompressionView] Setting showPreCompressionWarning = false")
            showPreCompressionWarning = false
            print("🔧 [CompressionView] Setting sizeAnalysis = analysis")
            sizeAnalysis = analysis
            print("🔧 [CompressionView] Current sizeAnalysis is nil: \(sizeAnalysis == nil)")
            
            // Use a longer delay to ensure SwiftUI has time to process the state change
            print("🔧 [CompressionView] Scheduling sheet presentation in 0.1 seconds...")
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                print("🔧 [CompressionView] Setting showPreCompressionWarning = true")
                print("🔧 [CompressionView] At presentation time, sizeAnalysis is nil: \(self.sizeAnalysis == nil)")
                showPreCompressionWarning = true
                print("🔧 [CompressionView] Sheet presentation triggered")
            }
            return
        }
        
        print("🔧 [CompressionView] shouldShowLargeFileWarning = false, proceeding with compression")
        // Proceed with compression
        viewModel.startCompressionProcess(items: selectedItems)
    }
    
    /// Check if large file warning should be shown
    private func shouldShowLargeFileWarning() -> Bool {
        // Show warning by default if not set, or if explicitly set to true
        let showWarning = UserDefaults.standard.object(forKey: "CompressAll.showLargeFileWarning") as? Bool ?? true
        return showWarning
    }
    
    /// Dismiss the view
    private func dismiss() {
        presentationMode.wrappedValue.dismiss()
        onDismiss()
    }

    /// Present the limited library picker
    func presentLimitedLibraryPicker() {
        guard let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let rootViewController = windowScene.windows.first?.rootViewController else {
            print("Could not find root view controller to present limited library picker.")
            return
        }
        
        PHPhotoLibrary.shared().presentLimitedLibraryPicker(from: rootViewController) { identifiers in
            print("Limited library picker dismissed. Selected identifiers: \(identifiers)")
        }
    }

    /// Open the app's settings in the Settings app
    func openAppSettings() {
        guard let settingsUrl = URL(string: UIApplication.openSettingsURLString) else { return }
        UIApplication.shared.open(settingsUrl)
    }
}

struct CompressionView_Previews: PreviewProvider {

    // Helper struct to load async data for previews
    struct PreviewContainer: View {
        @State private var items: [MediaItem]? = nil
        let onDismissAction: () -> Void = { print("Preview: Dismiss called") }

        var body: some View {
            if let loadedItems = items {
                CompressionView(
                    selectedItems: loadedItems,
                    onDismiss: onDismissAction
                )
            } else {
                ProgressView("Loading Preview Data for CompressionView...")
                    .task {
                        await loadPreviewData()
                    }
            }
        }

        func loadPreviewData() async {
            let fetchedAssets = await fetchPreviewPHAssets(count: 3) // Fetch 3 items for this preview
            var tempItems: [MediaItem] = []

            if fetchedAssets.isEmpty {
                print("Preview (CompressionView): No PHAssets found. Previews might be limited or show empty state.")
                // If no assets, we'll pass an empty array to CompressionView,
                // which should ideally handle it (e.g., by disabling "Start" or showing a message).
            } else {
                for asset in fetchedAssets {
                    let mediaItem = await MediaItem.create(from: asset, id: "preview_comp_\(asset.localIdentifier)")
                    // For CompressionView, the initial status is typically .idle or .queued before selection
                    await MainActor.run { mediaItem.status = .idle }
                    tempItems.append(mediaItem)
                }
            }
            self.items = tempItems
        }

        // Re-using a similar fetch function, could be refactored into a shared utility for previews
        func fetchPreviewPHAssets(count: Int) async -> [PHAsset] {
            let authorizationStatus = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
            guard authorizationStatus == .authorized || authorizationStatus == .limited else {
                print("Preview (CompressionView): Photo Library access not granted. Cannot load preview assets.")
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
                print("Preview (CompressionView): No suitable PHAssets found in the library for preview.")
            }
            return assets
        }
    }

    static var previews: some View {
        // Preview with some items
        PreviewContainer()
            .previewDisplayName("With Items")

        // Preview with no items (to see how CompressionView handles it)
        CompressionView(selectedItems: [], onDismiss: { print("Preview: Dismiss (no items)") })
            .previewDisplayName("No Items")
    }
}
