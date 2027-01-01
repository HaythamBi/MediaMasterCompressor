import SwiftUI

/// The main content view with tab navigation
struct ContentView: View {
    /// The currently selected tab
    @State private var selectedTab: Tab? = .home // Changed to optional
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    
    /// The app's tab navigation
    enum Tab: Hashable { // Added Hashable for NavigationSplitView
        case home
        case settings
    }
    
    var body: some View {
        if horizontalSizeClass == .compact {
            // Use TabView for iPhone (compact width)
            TabView(selection: $selectedTab) {
                homeTabContent
                settingsTabContent
            }
        } else { // iPad or larger screens
            if #available(iOS 16.0, *) {
                // Use NavigationSplitView for iPad (regular width) on iOS 16+
                NavigationSplitView {
                    List(selection: $selectedTab) {
                        Label("Compress", systemImage: "photo.on.rectangle")
                            .tag(Tab.home)
                        Label("Settings", systemImage: "gear")
                            .tag(Tab.settings)
                    }
                    .navigationTitle("MediaMaster")
                } detail: {
                    // Handle optional selectedTab for detail view
                    if let currentTab = selectedTab {
                        detailView(for: currentTab)
                    } else {
                        // Default to home if nil, or show a placeholder
                        detailView(for: .home)
                    }
                }
            } else {
                // Fallback to TabView for older iOS versions on iPad
                TabView(selection: $selectedTab) { // TabView handles Binding<Tab?>
                    homeTabContent
                    settingsTabContent
                }
            }
        }
    }

    // Extracted tab content for reusability
    @ViewBuilder
    private var homeTabContent: some View {
        HomeView()
            .tabItem {
                Image(systemName: "photo.on.rectangle")
                Text("Compress")
            }
            .tag(Tab.home)
    }

    @ViewBuilder
    private var settingsTabContent: some View {
        SettingsView()
            .tabItem {
                Image(systemName: "gear")
                Text("Settings")
            }
            .tag(Tab.settings)
    }

    // Helper to provide the detail view for NavigationSplitView
    @ViewBuilder
    private func detailView(for tab: Tab) -> some View {
        switch tab {
        case .home:
            HomeView()
        case .settings:
            SettingsView()
        }
    }
}

struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        ContentView()
            .previewDevice("iPhone 14 Pro") // Preview for iPhone
        ContentView()
            .previewDevice("iPad Pro (11-inch) (4th generation)") // Preview for iPad
            .previewInterfaceOrientation(.landscapeLeft)
    }
}