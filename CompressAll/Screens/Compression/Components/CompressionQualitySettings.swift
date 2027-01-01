import SwiftUI

/// Component for selecting compression quality settings
struct CompressionQualitySettings: View {
    /// The current settings binding
    @Binding var settings: CompressionSettings
    
    /// Expected savings text to display
    let expectedSavings: String
    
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
                    
                    if settings.quality == quality {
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
                        .stroke(settings.quality == quality ? Color.blue : Color.clear, lineWidth: 2)
                )
                .contentShape(Rectangle()) // Ensure the whole area is tappable
                .onTapGesture {
                    settings.quality = quality
                }
            }
            
            // Expected savings info
            HStack {
                Text("Expected Savings:")
                    .foregroundColor(.secondary)
                Text(expectedSavings)
                    .fontWeight(.semibold)
            }
            .font(.subheadline)
            .padding(.top, 8)
        }
    }
}