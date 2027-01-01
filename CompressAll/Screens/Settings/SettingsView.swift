import SwiftUI

/// The view for configuring app settings
struct SettingsView: View {
    /// The view model for settings
    @StateObject private var viewModel = SettingsViewModel()
    
    /// Whether to show the reset confirmation alert
    @State private var showResetConfirmation = false
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    
    /// Large file warning settings
    @AppStorage("CompressAll.showLargeFileWarning") private var showLargeFileWarning = true
    @AppStorage("CompressAll.largeFileThreshold") private var largeFileThreshold = 100
    
    var body: some View {
        content
    }

    @ViewBuilder
    private var content: some View {
        if horizontalSizeClass == .compact {
            NavigationView {
                settingsList
            }
            .navigationViewStyle(.stack) // Recommended for iPhone
        } else {
            // For iPad, NavigationSplitView in ContentView provides the context
            settingsList
        }
    }
    
    private var settingsList: some View {
        List {
            // Compression defaults section
            Section(header: Text("Compression Defaults")) {
                    // Quality picker
                    Picker("Default Quality", selection: $viewModel.settings.quality) {
                        ForEach(CompressionSettings.CompressionQuality.allCases) { quality in
                            HStack {
                                Image(systemName: quality.icon)
                                Text(quality.rawValue)
                            }
                            .tag(quality)
                        }
                    }
                    
                    // Format options
                    Toggle("Use HEVC for videos", isOn: $viewModel.settings.useHEVC)
                    
                    // Metadata option
                    Toggle("Preserve metadata", isOn: $viewModel.settings.preserveMetadata)
                    
                    // Original files option
                    Toggle("Replace originals", isOn: $viewModel.settings.deleteOriginals)
                    
                    // Keep original names option
                    Toggle("Keep original file names", isOn: $viewModel.settings.keepOriginalNames)
                }
                .onChange(of: viewModel.settings.quality) { _ in viewModel.saveSettings() }
                .onChange(of: viewModel.settings.useHEVC) { _ in viewModel.saveSettings() }
                .onChange(of: viewModel.settings.preserveMetadata) { _ in viewModel.saveSettings() }
                .onChange(of: viewModel.settings.deleteOriginals) { _ in viewModel.saveSettings() }
                .onChange(of: viewModel.settings.keepOriginalNames) { _ in viewModel.saveSettings() }
                
                // Notifications section
                Section(header: Text("Notifications")) {
                    Toggle("Notify on completion", isOn: $viewModel.settings.notifyOnCompletion)
                        .onChange(of: viewModel.settings.notifyOnCompletion) { _ in viewModel.saveSettings() }
                }
                
                // Compression Warnings section
                Section(header: Text("Compression Warnings")) {
                    Toggle("Warn about large files", isOn: $showLargeFileWarning)
                    
                    if showLargeFileWarning {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Large File Threshold")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                            
                            Picker("Threshold", selection: $largeFileThreshold) {
                                Text("50 MB").tag(50)
                                Text("100 MB").tag(100)
                                Text("200 MB").tag(200)
                                Text("500 MB").tag(500)
                            }
                            .pickerStyle(SegmentedPickerStyle())
                        }
                        .padding(.vertical, 4)
                        
                        Text("Show warning when individual files exceed this size or when total selection is large")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                
                // App info section
                Section(header: Text("App Info")) {
                    // Version info
                    HStack {
                        Text("Version")
                        Spacer()
                        Text(viewModel.appVersion)
                            .foregroundColor(.secondary)
                    }
                    
                    // Storage stat
                    HStack {
                        Text("Free Storage")
                        Spacer()
                        Text(viewModel.freeStorageFormatted)
                            .foregroundColor(.secondary)
                    }
                    
                    // Reset settings button
                    Button(action: {
                        showResetConfirmation = true
                    }) {
                        HStack {
                            Text("Reset All Settings")
                                .foregroundColor(.red)
                            Spacer()
                        }
                    }
                }
                
                // Links section
                Section(header: Text("Links")) {
                    // Privacy policy link
                    Button(action: {
                        viewModel.openPrivacyPolicy()
                    }) {
                        HStack {
                            Text("Privacy Policy")
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                    
                    // Help center link
                    Button(action: {
                        viewModel.openHelpCenter()
                    }) {
                        HStack {
                            Text("Help Center")
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                    
                    // Rate app link
                    Button(action: {
                        viewModel.rateApp()
                    }) {
                        HStack {
                            Text("Rate the App")
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                }
                
                // About footer
                Section(footer: Text("CompressAll helps you save storage space by compressing photos and videos while preserving metadata.")) {
                    EmptyView()
                }
            }
            .listStyle(InsetGroupedListStyle())
            .navigationTitle("Settings")
            .alert(isPresented: $showResetConfirmation) {
                Alert(
                    title: Text("Reset Settings"),
                    message: Text("Are you sure you want to reset all settings to their default values?"),
                    primaryButton: .destructive(Text("Reset")) {
                        viewModel.resetSettings()
                    },
                    secondaryButton: .cancel()
                )
            }
            // Apply navigation title directly to the List.
            // This will be picked up by NavigationView on iPhone
            // or NavigationSplitView's detail context on iPad.
            .navigationTitle("Settings")
            .onAppear {
                viewModel.loadSettings()
                viewModel.updateFreeStorage()
            }
    }
}

/// View model for the settings view
class SettingsViewModel: ObservableObject {
    /// The compression settings
    @Published var settings = CompressionSettings()
    
    /// The app version
    @Published var appVersion: String = "1.0.0"
    
    /// The formatted free storage space
    @Published var freeStorageFormatted: String = "Unknown"
    
    /// Load settings from user defaults
    func loadSettings() {
        settings.loadSettings()
        loadAppVersion()
    }
    
    /// Save settings to user defaults
    func saveSettings() {
        settings.saveSettings()
    }
    
    /// Reset settings to defaults
    func resetSettings() {
        settings.resetToDefaults()
    }
    
    /// Load the app version
    private func loadAppVersion() {
        if let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String {
            appVersion = version
        }
    }
    
    /// Update the free storage information
    func updateFreeStorage() {
        freeStorageFormatted = FileManager.default.formattedAvailableFreeSpace()
    }
    
    /// Open the privacy policy web page
    func openPrivacyPolicy() {
        if let url = URL(string: "https://www.example.com/privacy") {
            UIApplication.shared.open(url)
        }
    }
    
    /// Open the help center web page
    func openHelpCenter() {
        if let url = URL(string: "https://www.example.com/help") {
            UIApplication.shared.open(url)
        }
    }
    
    /// Open the app store rating page
    func rateApp() {
        if let url = URL(string: "itms-apps://itunes.apple.com/app/idXXXXXXXXXX?action=write-review") {
            UIApplication.shared.open(url)
        }
    }
}

struct SettingsView_Previews: PreviewProvider {
    static var previews: some View {
        SettingsView()
    }
}