import SwiftUI

/// A reusable button component with a standardized style
struct ActionButton: View {
    /// The text to display on the button
    let title: String
    
    /// The icon to display next to the text
    let icon: String
    
    /// The action to perform when the button is tapped
    let action: () -> Void
    
    /// Whether the button is in a loading state
    var isLoading: Bool = false
    
    /// Whether the button is disabled
    var isDisabled: Bool = false
    
    /// The primary color of the button
    var color: Color = .blue
    
    /// Whether this is a prominent button
    var isPrimary: Bool = false
    
    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                if isLoading {
                    ProgressView()
                        .progressViewStyle(CircularProgressViewStyle(tint: isPrimary ? .white : color))
                } else {
                    Image(systemName: icon)
                        .font(.system(size: 16, weight: .semibold))
                }
                
                Text(title)
                    .font(.system(size: 16, weight: .semibold))
            }
            .frame(minWidth: 150, maxWidth: .infinity)
            .padding()
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(isPrimary ? color : Color(.systemBackground))
            )
            .foregroundColor(isPrimary ? .white : color)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(color, lineWidth: isPrimary ? 0 : 2)
            )
            .opacity(isDisabled ? 0.6 : 1.0)
        }
        .disabled(isDisabled || isLoading)
    }
}

struct ActionButton_Previews: PreviewProvider {
    static var previews: some View {
        VStack(spacing: 20) {
            ActionButton(
                title: "Compress",
                icon: "arrow.down.doc",
                action: {}
            )
            
            ActionButton(
                title: "Compressing...",
                icon: "arrow.down.doc",
                action: {},
                isLoading: true
            )
            
            ActionButton(
                title: "Select Photos",
                icon: "photo.on.rectangle",
                action: {},
                isDisabled: true
            )
            
            ActionButton(
                title: "Start Compression",
                icon: "arrow.down.doc",
                action: {},
                isPrimary: true
            )
        }
        .padding()
        .previewLayout(.sizeThatFits)
    }
}