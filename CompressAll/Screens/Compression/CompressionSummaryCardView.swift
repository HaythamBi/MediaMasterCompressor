import SwiftUI
// Assuming MediaItem is defined elsewhere and accessible
// import Photos // If MediaItem directly uses PHAsset properties here

struct CompressionSummaryCardView: View {
    let selectedItems: [MediaItem]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Selected Media")
                .font(.headline)

            HStack(spacing: 20) {
                VStack {
                    HStack(spacing: 4) {
                        Image(systemName: "photo.fill")
                            .foregroundColor(.blue)
                        Text("\(selectedItems.filter { !$0.isVideo }.count)")
                            .font(.headline)
                    }
                    Text("Photos")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }

                VStack {
                    HStack(spacing: 4) {
                        Image(systemName: "video.fill")
                            .foregroundColor(.blue)
                        Text("\(selectedItems.filter { $0.isVideo }.count)")
                            .font(.headline)
                    }
                    Text("Videos")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }

                Spacer()

                VStack {
                    Text(calculateTotalSize())
                        .font(.headline)
                    Text("Total Size")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
            }
            .padding()
            .background(Color(.secondarySystemBackground))
            .cornerRadius(12)
        }
    }

    private func calculateTotalSize() -> String {
        let totalSize = selectedItems.reduce(Int64(0)) { $0 + $1.originalSize }

        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useKB, .useMB, .useGB]
        formatter.countStyle = .file

        return formatter.string(fromByteCount: totalSize)
    }
}
