import SwiftUI
import StoreKit

/// A popup view that suggests donations to support the developer
struct DonationPopupView: View {
    /// Whether the popup is shown
    @Binding var isPresented: Bool
    
    /// IAP service for handling donations
    @StateObject private var iapService = IAPService.shared
    
    /// Whether to show the thank you message
    @State private var showThankYou = false
    
    /// Environment for horizontal size class
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    
    var body: some View {
        ZStack {
            // Background overlay
            Color.black.opacity(0.4)
                .ignoresSafeArea()
                .onTapGesture {
                    if !showThankYou {
                        dismissPopup()
                    }
                }
            
            // Main content
            VStack(spacing: 0) {
                if showThankYou {
                    thankYouContent
                } else {
                    donationContent
                }
            }
            .background(Color(UIColor.systemBackground))
            .cornerRadius(16)
            .shadow(radius: 20)
            .frame(maxWidth: horizontalSizeClass == .compact ? 320 : 400)
            .padding(.horizontal, 20)
            .scaleEffect(isPresented ? 1.0 : 0.8)
            .opacity(isPresented ? 1.0 : 0.0)
            .animation(.spring(response: 0.5, dampingFraction: 0.8), value: isPresented)
        }
        .onReceive(iapService.$purchaseStatus) { status in
            if status == .purchased {
                withAnimation {
                    showThankYou = true
                }
                
                // Auto-dismiss after showing thank you
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                    dismissPopup()
                }
            }
        }
    }
    
    /// Main donation content
    private var donationContent: some View {
        VStack(spacing: 20) {
            // Header
            VStack(spacing: 8) {
                Image(systemName: "heart.fill")
                    .font(.system(size: 40))
                    .foregroundColor(.pink)
                
                Text("Support the Developer")
                    .font(.title2)
                    .fontWeight(.bold)
                
                Text("Your compression is complete! If you find CompressAll helpful, consider supporting development with a small donation.")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .lineLimit(nil)
            }
            .padding(.top, 24)
            .padding(.horizontal, 20)
            
            // Donation options
            if iapService.isLoading {
                ProgressView("Loading donation options...")
                    .padding()
            } else if iapService.products.isEmpty {
                VStack(spacing: 12) {
                    #if targetEnvironment(simulator)
                    Image(systemName: "iphone")
                        .font(.system(size: 30))
                        .foregroundColor(.blue)
                    
                    Text("Simulator Mode")
                        .foregroundColor(.primary)
                        .font(.subheadline)
                        .fontWeight(.medium)
                    
                    Text("Donations are not available in simulator mode. Please test on a real device to see the full donation functionality.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)
                    
                    Button("Got it") {
                        dismissPopup()
                    }
                    .foregroundColor(.blue)
                    .font(.subheadline.weight(.medium))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(Color.blue.opacity(0.1))
                    .cornerRadius(8)
                    #else
                    Image(systemName: "exclamationmark.triangle")
                        .font(.system(size: 30))
                        .foregroundColor(.orange)
                    
                    Text("Donation features are currently unavailable")
                        .foregroundColor(.primary)
                        .font(.subheadline)
                        .fontWeight(.medium)
                    
                    if let errorMessage = iapService.errorMessage {
                        Text(errorMessage)
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal)
                    }
                    
                    Button("Retry") {
                        iapService.loadProducts()
                    }
                    .foregroundColor(.blue)
                    .font(.subheadline.weight(.medium))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(Color.blue.opacity(0.1))
                    .cornerRadius(8)
                    #endif
                }
                .padding()
            } else {
                VStack(spacing: 12) {
                    ForEach(iapService.products, id: \.productIdentifier) { product in
                        DonationButton(
                            product: product,
                            isLoading: iapService.purchaseStatus == .purchasing,
                            action: {
                                iapService.purchase(product)
                            }
                        )
                    }
                }
                .padding(.horizontal, 20)
            }
            
            // Error message
            if let errorMessage = iapService.errorMessage {
                Text(errorMessage)
                    .font(.caption)
                    .foregroundColor(.red)
                    .padding(.horizontal, 20)
            }
            
            // Skip button
            HStack {
                Button("Maybe Later") {
                    dismissPopup()
                }
                .foregroundColor(.secondary)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 20)
        }
    }
    
    /// Thank you content after successful donation
    private var thankYouContent: some View {
        VStack(spacing: 20) {
            Image(systemName: "heart.fill")
                .font(.system(size: 60))
                .foregroundColor(.pink)
                .scaleEffect(showThankYou ? 1.2 : 1.0)
                .animation(.spring(response: 0.6, dampingFraction: 0.7), value: showThankYou)
            
            Text("Thank You! ❤️")
                .font(.title)
                .fontWeight(.bold)
            
            Text("Your support means the world to us and helps improve CompressAll for everyone!")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 20)
        }
        .padding(.vertical, 40)
    }
    
    /// Dismiss the popup
    private func dismissPopup() {
        withAnimation(.easeInOut(duration: 0.3)) {
            isPresented = false
        }
        
        // Reset states after animation
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            showThankYou = false
            iapService.resetPurchaseStatus()
        }
    }
}

/// Individual donation button
struct DonationButton: View {
    let product: SKProduct
    let isLoading: Bool
    let action: () -> Void
    
    @StateObject private var iapService = IAPService.shared
    
    var body: some View {
        Button(action: action) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(donationTitle)
                        .font(.headline)
                        .foregroundColor(.primary)
                    
                    Text("One-time donation")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                if isLoading {
                    ProgressView()
                        .scaleEffect(0.8)
                } else {
                    Text(iapService.formattedPrice(for: product))
                        .font(.headline)
                        .fontWeight(.semibold)
                        .foregroundColor(.white)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .fill(buttonColor)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(Color.blue.opacity(0.3), lineWidth: 1)
            )
        }
        .disabled(isLoading || !iapService.canMakePurchases)
        .opacity((isLoading || !iapService.canMakePurchases) ? 0.6 : 1.0)
    }
    
    /// Title for the donation button based on product
    private var donationTitle: String {
        switch product.productIdentifier {
        case "com.compressall.donation.small":
            return "☕ Coffee Donation"
        case "com.compressall.donation.medium":
            return "🥪 Lunch Donation"
        case "com.compressall.donation.large":
            return "🍕 Pizza Donation"
        default:
            return "💝 Support Developer"
        }
    }
    
    /// Button color based on product
    private var buttonColor: Color {
        switch product.productIdentifier {
        case "com.compressall.donation.small":
            return Color.blue
        case "com.compressall.donation.medium":
            return Color.green
        case "com.compressall.donation.large":
            return Color.purple
        default:
            return Color.blue
        }
    }
}

struct DonationPopupView_Previews: PreviewProvider {
    static var previews: some View {
        DonationPopupView(isPresented: .constant(true))
            .previewDisplayName("Donation Popup")
    }
}