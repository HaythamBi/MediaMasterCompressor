import SwiftUI
// Assuming CompressionViewModel is defined elsewhere and accessible

struct CompressionAdvancedSettingsView: View {
    @ObservedObject var viewModel: CompressionViewModel
    @Environment(\.horizontalSizeClass) var horizontalSizeClass

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Advanced Settings")
                .font(.headline)

            Toggle(isOn: $viewModel.settings.useHEVC) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Use HEVC for videos")
                        .font(.subheadline)
                    Text("Better compression but requires newer devices")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .padding()
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color(.secondarySystemBackground))
            )

            Toggle(isOn: $viewModel.settings.preserveMetadata) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Preserve metadata")
                        .font(.subheadline)
                    Text("Keep date, location, and camera info")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .padding()
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color(.secondarySystemBackground))
            )

            Toggle(isOn: $viewModel.settings.deleteOriginals) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Replace originals")
                        .font(.subheadline)
                    Text("Delete original files after compression")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .padding()
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color(.secondarySystemBackground))
            )
        }
        .padding(horizontalSizeClass == .compact ? 0 : 16) // Add padding for iPad
        .frame(maxWidth: horizontalSizeClass == .compact ? .infinity : 600) // Max width for iPad
    }
}
