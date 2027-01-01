import SwiftUI
// Assuming CompressionViewModel and MediaItem are defined elsewhere and accessible

public struct CompressionSettingsMainView: View { // Made struct public
    @ObservedObject var viewModel: CompressionViewModel
    let selectedItems: [MediaItem]
    let startCompressionAction: () -> Void

    public var body: some View { // Made body public
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                CompressionSummaryCardView(selectedItems: selectedItems)
                CompressionQualitySettingsView(viewModel: viewModel, selectedItems: selectedItems)
                CompressionAdvancedSettingsView(viewModel: viewModel)
                startButton
                    .padding(.top, 16)
            }
            .padding()
        }
    }

    private var startButton: some View {
        Button(action: startCompressionAction) {
            HStack {
                Image(systemName: "arrow.down.doc")
                Text("Start Compression")
            }
            .frame(maxWidth: .infinity)
            .padding()
            .background(Color.blue)
            .foregroundColor(.white)
            .cornerRadius(12)
            .font(.headline)
        }
    }
}
