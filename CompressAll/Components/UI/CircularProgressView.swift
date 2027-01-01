import SwiftUI

/// A circular progress indicator that shows compression progress with percentage
struct CircularProgressView: View {
    /// Progress value from 0.0 to 1.0
    let progress: Double
    
    /// Size of the circular progress view
    let size: CGFloat
    
    /// Line width of the progress ring
    let lineWidth: CGFloat
    
    /// Whether to show the percentage text
    let showPercentage: Bool
    
    /// Color of the progress ring
    let progressColor: Color
    
    /// Color of the background ring
    let backgroundColor: Color
    
    init(
        progress: Double,
        size: CGFloat = 120,
        lineWidth: CGFloat = 12,
        showPercentage: Bool = true,
        progressColor: Color = .blue,
        backgroundColor: Color = Color.gray.opacity(0.3)
    ) {
        self.progress = progress
        self.size = size
        self.lineWidth = lineWidth
        self.showPercentage = showPercentage
        self.progressColor = progressColor
        self.backgroundColor = backgroundColor
    }
    
    var body: some View {
        ZStack {
            // Background circle
            Circle()
                .stroke(backgroundColor, lineWidth: lineWidth)
                .frame(width: size, height: size)
            
            // Progress circle
            Circle()
                .trim(from: 0, to: progress)
                .stroke(
                    progressColor,
                    style: StrokeStyle(
                        lineWidth: lineWidth,
                        lineCap: .round
                    )
                )
                .frame(width: size, height: size)
                .rotationEffect(.degrees(-90)) // Start from top
                .animation(.easeInOut(duration: 0.5), value: progress)
            
            // Add a subtle glow effect for active progress
            if progress > 0 && progress < 1.0 {
                Circle()
                    .trim(from: max(0, progress - 0.05), to: progress)
                    .stroke(
                        progressColor.opacity(0.3),
                        style: StrokeStyle(
                            lineWidth: lineWidth + 2,
                            lineCap: .round
                        )
                    )
                    .frame(width: size, height: size)
                    .rotationEffect(.degrees(-90))
                    .animation(.easeInOut(duration: 0.5), value: progress)
            }
            
            if showPercentage {
                // Enhanced percentage text with dynamic status
                VStack(spacing: 2) {
                    Text("\(Int(progress * 100))%")
                        .font(.system(size: size * 0.15, weight: .bold, design: .rounded))
                        .foregroundColor(.primary)
                        .animation(.easeInOut(duration: 0.3), value: Int(progress * 100))
                    
                    Text(statusText)
                        .font(.system(size: size * 0.08, weight: .medium))
                        .foregroundColor(.secondary)
                        .animation(.easeInOut(duration: 0.2), value: statusText)
                }
            }
        }
    }
    
    /// Dynamic status text based on progress
    private var statusText: String {
        if progress == 0 {
            return "Starting..."
        } else if progress >= 1.0 {
            return "Complete"
        } else if progress >= 0.75 {
            return "Finishing"
        } else if progress >= 0.25 {
            return "Processing"
        } else {
            return "Beginning"
        }
    }
}

struct CircularProgressView_Previews: PreviewProvider {
    static var previews: some View {
        VStack(spacing: 30) {
            CircularProgressView(progress: 0.0)
            CircularProgressView(progress: 0.35)
            CircularProgressView(progress: 0.75)
            CircularProgressView(progress: 1.0)
        }
        .padding()
        .previewDisplayName("Circular Progress Examples")
    }
}