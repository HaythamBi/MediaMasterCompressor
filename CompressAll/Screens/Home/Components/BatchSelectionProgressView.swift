import SwiftUI

/// View that shows batch selection progress
struct BatchSelectionProgressView: View {
    /// Progress value (0.0 to 1.0)
    let progress: Double
    
    /// Status message to display
    let status: String
    
    /// Action to cancel the batch selection process
    let onCancel: () -> Void
    
    var body: some View {
        VStack(spacing: 16) {
            ProgressView(value: progress)
                .padding(.horizontal)
            
            Text(status)
                .font(.headline)
            
            Text("\(Int(progress * 100))% Complete")
                .font(.subheadline)
                .foregroundColor(.secondary)
            
            Button("Cancel") {
                onCancel()
            }
            .padding(.top, 8)
        }
        .padding()
    }
}