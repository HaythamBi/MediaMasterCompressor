import SwiftUI
import StoreKit

/// Main donation view accessible from the app
struct DonationView: View {
    /// IAP service for handling donations
    @StateObject private var iapService = IAPService.shared
    
    /// Whether to show the thank you state
    @State private var showThankYou = false
    
    /// Environment for presentation mode
    @Environment(\.presentationMode) var presentationMode
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 24) {
                    if showThankYou {
                        thankYouSection
                    } else {
                        headerSection
                        featuresSection
                        donationSection
                    }
                }
                .padding()
                .frame(maxWidth: horizontalSizeClass == .compact ? .infinity : 600)
            }
            .navigationTitle("Support Developer")
            .navigationBarItems(
                leading: Button("Close") {
                    presentationMode.wrappedValue.dismiss()
                }
            )
        }
        .navigationViewStyle(.stack)
        .onReceive(iapService.$purchaseStatus) { status in
            if status == .purchased {
                withAnimation(.spring()) {
                    showThankYou = true
                }
                
                // Reset after a delay
                DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
                    withAnimation {
                        showThankYou = false
                    }
                    iapService.resetPurchaseStatus()
                }
            }
        }
    }
    
    /// Header section with app info
    private var headerSection: some View {
        VStack(spacing: 16) {
            // App icon placeholder or actual icon
            Image(systemName: "app.fill")
                .font(.system(size: 80))
                .foregroundColor(.blue)
            
            Text("CompressAll")
                .font(.largeTitle)
                .fontWeight(.bold)
            
            Text("Thank you for using CompressAll! Your support helps us continue developing and improving the app with new features and optimizations.")
                .font(.body)
                .multilineTextAlignment(.center)
                .foregroundColor(.secondary)
                .padding(.horizontal)
        }
    }
    
    /// Features section showing what donations support
    private var featuresSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "heart.fill")
                    .foregroundColor(.pink)
                Text("Your donations help support:")
                    .font(.headline)
                    .fontWeight(.semibold)
            }
            
            VStack(alignment: .leading, spacing: 8) {
                FeatureRow(icon: "gear", title: "Continued Development", description: "New features and improvements")
                FeatureRow(icon: "wrench.and.screwdriver", title: "Bug Fixes", description: "Keeping the app running smoothly")
                FeatureRow(icon: "speedometer", title: "Performance Optimizations", description: "Faster compression algorithms")
                FeatureRow(icon: "iphone", title: "Device Compatibility", description: "Support for new iOS versions")
            }
        }
        .padding()
        .background(Color(UIColor.secondarySystemBackground))
        .cornerRadius(12)
    }
    
    /// Donation options section
    private var donationSection: some View {
        VStack(spacing: 16) {
            HStack {
                Image(systemName: "gift.fill")
                    .foregroundColor(.green)
                Text("Choose Your Support Level")
                    .font(.headline)
                    .fontWeight(.semibold)
            }
            
            if iapService.isLoading {
                VStack(spacing: 12) {
                    ProgressView()
                    Text("Loading donation options...")
                        .foregroundColor(.secondary)
                }
                .padding()
            } else if iapService.products.isEmpty {
                VStack(spacing: 12) {
                    #if targetEnvironment(simulator)
                    Image(systemName: "iphone")
                        .font(.system(size: 40))
                        .foregroundColor(.blue)
                    
                    Text("Simulator Mode")
                        .font(.headline)
                    
                    Text("Donations are not available in iOS Simulator. This is normal Apple behavior - in-app purchases only work on real devices.")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                    
                    Text("To test donations, please run the app on a physical iPhone or iPad device.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.top, 4)
                    #else
                    Image(systemName: "exclamationmark.triangle")
                        .font(.system(size: 40))
                        .foregroundColor(.orange)
                    
                    Text("Unable to Load Donations")
                        .font(.headline)
                    
                    if let errorMessage = iapService.errorMessage {
                        Text(errorMessage)
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                    } else {
                        Text("Please check your internet connection and try again.")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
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
                    .padding(.top, 8)
                    #endif
                }
                .padding()
            } else {
                VStack(spacing: 12) {
                    ForEach(iapService.products, id: \.productIdentifier) { product in
                        DonationCard(
                            product: product,
                            isLoading: iapService.purchaseStatus == .purchasing,
                            action: {
                                iapService.purchase(product)
                            }
                        )
                    }
                }
            }
            
            // Error message
            if let errorMessage = iapService.errorMessage {
                Text(errorMessage)
                    .font(.caption)
                    .foregroundColor(.red)
                    .padding()
                    .background(Color.red.opacity(0.1))
                    .cornerRadius(8)
            }
            
            // Purchase status
            if iapService.purchaseStatus == .purchasing {
                HStack {
                    ProgressView()
                        .scaleEffect(0.8)
                    Text("Processing donation...")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                .padding()
            }
        }
    }
    
    /// Thank you section after successful donation
    private var thankYouSection: some View {
        VStack(spacing: 24) {
            Spacer()
            
            Image(systemName: "heart.fill")
                .font(.system(size: 100))
                .foregroundColor(.pink)
                .scaleEffect(showThankYou ? 1.2 : 1.0)
                .animation(.spring(response: 0.6, dampingFraction: 0.7), value: showThankYou)
            
            Text("Thank You! ❤️")
                .font(.largeTitle)
                .fontWeight(.bold)
            
            Text("Your generous support means everything to us and helps make CompressAll better for everyone!")
                .font(.title3)
                .multilineTextAlignment(.center)
                .foregroundColor(.secondary)
                .padding(.horizontal)
            
            Spacer()
        }
    }
}

/// Individual feature row
struct FeatureRow: View {
    let icon: String
    let title: String
    let description: String
    
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 16))
                .foregroundColor(.blue)
                .frame(width: 20)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline)
                    .fontWeight(.medium)
                
                Text(description)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
        }
    }
}

/// Enhanced donation card for the main donation view
struct DonationCard: View {
    let product: SKProduct
    let isLoading: Bool
    let action: () -> Void
    
    @StateObject private var iapService = IAPService.shared
    
    var body: some View {
        Button(action: action) {
            HStack {
                // Icon and title
                HStack(spacing: 12) {
                    Text(donationIcon)
                        .font(.system(size: 24))
                    
                    VStack(alignment: .leading, spacing: 4) {
                        Text(donationTitle)
                            .font(.headline)
                            .foregroundColor(.primary)
                        
                        Text(donationDescription)
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                }
                
                Spacer()
                
                // Price or loading indicator
                if isLoading {
                    ProgressView()
                        .scaleEffect(0.8)
                } else {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(iapService.formattedPrice(for: product))
                            .font(.title2)
                            .fontWeight(.bold)
                            .foregroundColor(.white)
                        
                        Text("One-time")
                            .font(.caption)
                            .foregroundColor(.white.opacity(0.8))
                    }
                }
            }
            .padding()
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(
                        LinearGradient(
                            gradient: Gradient(colors: [cardColor, cardColor.opacity(0.8)]),
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(cardColor.opacity(0.3), lineWidth: 1)
            )
        }
        .disabled(isLoading || !iapService.canMakePurchases)
        .opacity((isLoading || !iapService.canMakePurchases) ? 0.6 : 1.0)
    }
    
    /// Icon for the donation card
    private var donationIcon: String {
        switch product.productIdentifier {
        case "com.compressall.donation.small":
            return "☕"
        case "com.compressall.donation.medium":
            return "🥪"
        case "com.compressall.donation.large":
            return "🍕"
        default:
            return "💝"
        }
    }
    
    /// Title for the donation card
    private var donationTitle: String {
        switch product.productIdentifier {
        case "com.compressall.donation.small":
            return "Coffee Fund"
        case "com.compressall.donation.medium":
            return "Lunch Support"
        case "com.compressall.donation.large":
            return "Pizza Appreciation"
        default:
            return "Support Developer"
        }
    }
    
    /// Description for the donation card
    private var donationDescription: String {
        switch product.productIdentifier {
        case "com.compressall.donation.small":
            return "Fuel our late-night coding sessions"
        case "com.compressall.donation.medium":
            return "Support our daily development work"
        case "com.compressall.donation.large":
            return "Celebrate feature milestones with us"
        default:
            return "Help improve CompressAll"
        }
    }
    
    /// Card color based on product
    private var cardColor: Color {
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

struct DonationView_Previews: PreviewProvider {
    static var previews: some View {
        DonationView()
            .previewDisplayName("Donation View")
    }
}