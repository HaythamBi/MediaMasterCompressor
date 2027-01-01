import SwiftUI

/// Component for advanced compression settings
struct AdvancedCompressionSettings: View {
    /// The current settings binding
    @Binding var settings: CompressionSettings
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Advanced Settings")
                .font(.headline)
            
            Toggle(isOn: $settings.useHEVC) {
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
            
            Toggle(isOn: $settings.preserveMetadata) {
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
            
            Toggle(isOn: $settings.deleteOriginals) {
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
    }
}