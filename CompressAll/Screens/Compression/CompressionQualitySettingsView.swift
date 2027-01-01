import SwiftUI
// Assuming CompressionViewModel, MediaItem, and CompressionSettings are defined elsewhere and accessible

struct CompressionQualitySettingsView: View {
    @ObservedObject var viewModel: CompressionViewModel
    let selectedItems: [MediaItem] // Needed for calculateExpectedSavings

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Compression Quality")
                .font(.headline)

            ForEach(CompressionSettings.CompressionQuality.allCases) { quality in
                HStack {
                    Image(systemName: quality.icon)
                        .foregroundColor(.blue)

                    VStack(alignment: .leading, spacing: 4) {
                        Text(quality.rawValue)
                            .font(.subheadline)
                            .fontWeight(.semibold)

                        Text(quality.description)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }

                    Spacer()

                    if viewModel.settings.quality == quality {
                        Image(systemName: "checkmark")
                            .foregroundColor(.blue)
                    }
                }
                .padding()
                .background(
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Color(.secondarySystemBackground))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(viewModel.settings.quality == quality ? Color.blue : Color.clear, lineWidth: 2)
                )
                .contentShape(Rectangle())
                .onTapGesture {
                    viewModel.settings.quality = quality
                }
            }

            HStack {
                Text("Expected Savings:")
                    .foregroundColor(.secondary)
                Text(calculateExpectedSavings())
                    .fontWeight(.semibold)
            }
            .font(.subheadline)
            .padding(.top, 8)
        }
        .onChange(of: viewModel.settings.quality) { _ in
            // This replicates the original behavior in CompressionView
            // where changing quality triggered a save of settings.
            viewModel.saveSettings()
        }
    }

    private func calculateExpectedSavings() -> String {
        let quality = viewModel.settings.quality

        let photoSavings = selectedItems.filter { !$0.isVideo }
            .reduce(Int64(0)) { $0 + Int64(Double($1.originalSize) * Double(quality.photoSavingsPercentage) / 100.0) }

        let videoSavings = selectedItems.filter { $0.isVideo }
            .reduce(Int64(0)) { $0 + Int64(Double($1.originalSize) * Double(quality.videoSavingsPercentage) / 100.0) }

        let totalSavings = photoSavings + videoSavings

        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useKB, .useMB, .useGB]
        formatter.countStyle = .file

        return formatter.string(fromByteCount: totalSavings)
    }
}
