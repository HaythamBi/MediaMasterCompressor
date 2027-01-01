import SwiftUI

/// View that shows a warning for large media files before compression
struct PreCompressionWarningView: View {
    let analysis: FileSizeAnalyzer.SizeAnalysis
    let onProceed: () -> Void
    let onCancel: () -> Void
    let onShowSettings: () -> Void
    
    @Environment(\.presentationMode) var presentationMode
    @State private var dontShowAgain = false
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 24) {
                    // Warning header
                    VStack(spacing: 12) {
                        Image(systemName: warningIcon)
                            .font(.system(size: 48))
                            .foregroundColor(warningColor)
                        
                        Text(headerTitle)
                            .font(.title2)
                            .fontWeight(.bold)
                            .multilineTextAlignment(.center)
                        
                        Text(analysis.warningLevel.description)
                            .font(.headline)
                            .foregroundColor(.secondary)
                    }
                    
                    // Analysis details
                    VStack(spacing: 16) {
                        analysisCard
                        
                        if analysis.warningLevel != .none {
                            backgroundProcessingInfo
                        }
                        
                        estimatedTimeCard
                    }
                    
                    // Don't show again option
                    Toggle("Don't show this warning again", isOn: $dontShowAgain)
                        .padding(.horizontal)
                    
                    // Action buttons
                    VStack(spacing: 12) {
                        Button(action: {
                            handleProceed()
                        }) {
                            HStack {
                                Image(systemName: "play.fill")
                                Text("Proceed with Compression")
                            }
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color.blue)
                            .foregroundColor(.white)
                            .cornerRadius(12)
                            .font(.headline)
                        }
                        
                        HStack(spacing: 12) {
                            Button("Adjust Settings") {
                                onShowSettings()
                            }
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color.gray.opacity(0.2))
                            .foregroundColor(.primary)
                            .cornerRadius(12)
                            
                            Button("Cancel") {
                                onCancel()
                            }
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color.gray.opacity(0.2))
                            .foregroundColor(.primary)
                            .cornerRadius(12)
                        }
                    }
                    .padding(.horizontal)
                }
                .padding()
            }
            .navigationTitle("Compression Warning")
            .navigationBarItems(trailing: Button("Close") {
                onCancel()
            })
        }
    }
    
    private var analysisCard: some View {
        VStack(spacing: 12) {
            Text("File Analysis")
                .font(.headline)
                .frame(maxWidth: .infinity, alignment: .leading)
            
            VStack(spacing: 8) {
                analysisRow(label: "Total Files", value: "\(analysis.totalFiles)")
                analysisRow(label: "Total Size", value: analysis.formattedTotalSize)
                analysisRow(label: "Largest File", value: analysis.formattedLargestFile)
                analysisRow(label: "Average Size", value: analysis.formattedAverageSize)
                
                if analysis.largeFiles > 0 {
                    analysisRow(label: "Large Files (>10MB)", value: "\(analysis.largeFiles)")
                }
                if analysis.veryLargeFiles > 0 {
                    analysisRow(label: "Very Large Files (>50MB)", value: "\(analysis.veryLargeFiles)")
                }
                if analysis.extremeFiles > 0 {
                    analysisRow(label: "Extreme Files (>200MB)", value: "\(analysis.extremeFiles)")
                }
            }
        }
        .padding()
        .background(Color.gray.opacity(0.1))
        .cornerRadius(12)
    }
    
    private var backgroundProcessingInfo: some View {
        VStack(spacing: 12) {
            HStack {
                Image(systemName: "iphone")
                Text("Background Processing Available")
                    .font(.headline)
                Spacer()
            }
            
            VStack(alignment: .leading, spacing: 8) {
                Text("• Compression will continue even if you leave the app")
                Text("• You'll receive a notification when complete")
                Text("• Your device may slow down during processing")
                Text("• Ensure sufficient battery or keep plugged in")
            }
            .font(.subheadline)
            .foregroundColor(.secondary)
        }
        .padding()
        .background(Color.blue.opacity(0.1))
        .cornerRadius(12)
    }
    
    private var estimatedTimeCard: some View {
        VStack(spacing: 8) {
            HStack {
                Image(systemName: "clock")
                Text("Estimated Processing Time")
                    .font(.headline)
                Spacer()
            }
            
            HStack {
                Text("\(analysis.estimatedTimeMinutes) minutes")
                    .font(.title2)
                    .fontWeight(.bold)
                    .foregroundColor(warningColor)
                Spacer()
            }
        }
        .padding()
        .background(warningColor.opacity(0.1))
        .cornerRadius(12)
    }
    
    private func analysisRow(label: String, value: String) -> some View {
        HStack {
            Text(label)
                .foregroundColor(.secondary)
            Spacer()
            Text(value)
                .fontWeight(.medium)
        }
        .font(.subheadline)
    }
    
    private var warningIcon: String {
        switch analysis.warningLevel {
        case .none: return "checkmark.circle"
        case .moderate: return "exclamationmark.triangle"
        case .high: return "exclamationmark.triangle.fill"
        case .extreme: return "exclamationmark.octagon.fill"
        }
    }
    
    private var warningColor: Color {
        switch analysis.warningLevel {
        case .none: return .green
        case .moderate: return .yellow
        case .high: return .orange
        case .extreme: return .red
        }
    }
    
    private var headerTitle: String {
        switch analysis.warningLevel {
        case .none: return "Compression Analysis"
        case .moderate, .high, .extreme: return "Large Media Files Detected"
        }
    }
    
    private func handleProceed() {
        if dontShowAgain {
            UserDefaults.standard.set(false, forKey: "CompressAll.showLargeFileWarning")
        }
        onProceed()
    }
}

struct PreCompressionWarningView_Previews: PreviewProvider {
    static var previews: some View {
        let mockAnalysis = FileSizeAnalyzer.SizeAnalysis(
            totalFiles: 150,
            totalSize: 2_500_000_000, // 2.5GB
            largeFiles: 25,
            veryLargeFiles: 8,
            extremeFiles: 2,
            warningLevel: .high,
            estimatedTimeMinutes: 15,
            largestFileSize: 300_000_000, // 300MB
            averageFileSize: 16_666_667   // ~16MB
        )
        
        PreCompressionWarningView(
            analysis: mockAnalysis,
            onProceed: { print("Proceed tapped") },
            onCancel: { print("Cancel tapped") },
            onShowSettings: { print("Settings tapped") }
        )
        .previewDisplayName("High Warning Level")
    }
}