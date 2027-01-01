import Foundation
import StoreKit

/// Service for handling In-App Purchase donations
@MainActor
class IAPService: NSObject, ObservableObject {
    /// Shared instance
    static let shared = IAPService()
    
    /// Available donation products
    @Published var products: [SKProduct] = []
    
    /// Whether products are loading
    @Published var isLoading = false
    
    /// Purchase status
    @Published var purchaseStatus: PurchaseStatus = .none
    
    /// Error message if any
    @Published var errorMessage: String?
    
    /// Product identifiers for donations
    private let productIdentifiers: Set<String> = [
        "com.compressall.donation.small",
        "com.compressall.donation.medium",
        "com.compressall.donation.large"
    ]
    
    /// Mock products for testing when real products are unavailable
    private var mockProducts: [SKProduct] {
        // In simulator, we'll create mock products for testing
        return []
    }
    
    /// Products request
    private var productsRequest: SKProductsRequest?
    
    /// Payment queue
    private let paymentQueue = SKPaymentQueue.default()
    
    /// Purchase status enum
    enum PurchaseStatus {
        case none
        case purchasing
        case purchased
        case failed
        case restored
    }
    
    override init() {
        super.init()
        paymentQueue.add(self)
        loadProducts()
    }
    
    deinit {
        paymentQueue.remove(self)
    }
    
    /// Load available products from App Store
    func loadProducts() {
        guard !isLoading else { return }
        
        isLoading = true
        productsRequest = SKProductsRequest(productIdentifiers: productIdentifiers)
        productsRequest?.delegate = self
        productsRequest?.start()
    }
    
    /// Purchase a donation product
    /// - Parameter product: The product to purchase
    func purchase(_ product: SKProduct) {
        guard SKPaymentQueue.canMakePayments() else {
            errorMessage = "Purchases are not allowed on this device"
            return
        }
        
        purchaseStatus = .purchasing
        errorMessage = nil
        
        let payment = SKPayment(product: product)
        paymentQueue.add(payment)
    }
    
    /// Restore previous purchases
    func restorePurchases() {
        purchaseStatus = .purchasing
        errorMessage = nil
        paymentQueue.restoreCompletedTransactions()
    }
    
    /// Check if purchases are allowed
    var canMakePurchases: Bool {
        return SKPaymentQueue.canMakePayments()
    }
    
    /// Get formatted price for a product
    /// - Parameter product: The product
    /// - Returns: Formatted price string
    func formattedPrice(for product: SKProduct) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.locale = product.priceLocale
        return formatter.string(from: product.price) ?? "$\(product.price)"
    }
    
    /// Get donation amount from product identifier
    /// - Parameter productIdentifier: The product identifier
    /// - Returns: Donation amount string
    func donationAmount(from productIdentifier: String) -> String {
        switch productIdentifier {
        case "com.compressall.donation.small":
            return "$0.99"
        case "com.compressall.donation.medium":
            return "$1.99"
        case "com.compressall.donation.large":
            return "$2.99"
        default:
            return "Unknown"
        }
    }
    
    /// Reset purchase status
    func resetPurchaseStatus() {
        purchaseStatus = .none
        errorMessage = nil
    }
}

// MARK: - SKProductsRequestDelegate
extension IAPService: @preconcurrency SKProductsRequestDelegate {
    func productsRequest(_ request: SKProductsRequest, didReceive response: SKProductsResponse) {
        DispatchQueue.main.async {
            self.products = response.products.sorted { product1, product2 in
                // Sort by price
                product1.price.compare(product2.price) == .orderedAscending
            }
            
            // Handle case where no products are available
            if self.products.isEmpty {
                if !response.invalidProductIdentifiers.isEmpty {
                    print("Invalid product identifiers: \(response.invalidProductIdentifiers)")
                    
                    #if targetEnvironment(simulator)
                    // Simulator-specific message
                    self.errorMessage = "Running in Simulator: Donations not available in simulator mode. Test on real device for full functionality."
                    #else
                    // Real device - check if products need configuration
                    let expectedIds = self.productIdentifiers
                    let invalidIds = Set(response.invalidProductIdentifiers)
                    
                    if expectedIds == invalidIds {
                        self.errorMessage = "Products need to be configured in App Store Connect. See APP_STORE_CONNECT_SETUP_GUIDE.md for instructions."
                    } else {
                        self.errorMessage = "Some donation products are not available. Please check your internet connection and try again."
                    }
                    #endif
                } else {
                    print("No products available from App Store")
                    #if targetEnvironment(simulator)
                    self.errorMessage = "Running in Simulator: Donations not available in simulator mode. Test on real device for full functionality."
                    #else
                    self.errorMessage = "Donation features are temporarily unavailable. Please try again later."
                    #endif
                }
            } else {
                // Clear any previous error messages when products load successfully
                self.errorMessage = nil
            }
            
            self.isLoading = false
        }
        
        // Log invalid product identifiers for debugging
        if !response.invalidProductIdentifiers.isEmpty {
            print("Invalid product identifiers: \(response.invalidProductIdentifiers)")
        }
    }
    
    func request(_ request: SKRequest, didFailWithError error: Error) {
        DispatchQueue.main.async {
            self.isLoading = false
            self.errorMessage = error.localizedDescription
        }
    }
}

// MARK: - SKPaymentTransactionObserver
extension IAPService: @preconcurrency SKPaymentTransactionObserver {
    func paymentQueue(_ queue: SKPaymentQueue, updatedTransactions transactions: [SKPaymentTransaction]) {
        for transaction in transactions {
            switch transaction.transactionState {
            case .purchasing:
                break // Keep showing purchasing state
                
            case .purchased:
                DispatchQueue.main.async {
                    self.purchaseStatus = .purchased
                    self.errorMessage = nil
                }
                // Validate receipt before finishing transaction
                self.validateReceipt(for: transaction)
                queue.finishTransaction(transaction)
                
            case .failed:
                DispatchQueue.main.async {
                    self.purchaseStatus = .failed
                    if let error = transaction.error as? SKError {
                        switch error.code {
                        case .paymentCancelled:
                            self.errorMessage = nil // Don't show error for user cancellation
                        default:
                            self.errorMessage = error.localizedDescription
                        }
                    } else {
                        self.errorMessage = transaction.error?.localizedDescription
                    }
                }
                queue.finishTransaction(transaction)
                
            case .restored:
                DispatchQueue.main.async {
                    self.purchaseStatus = .restored
                    self.errorMessage = nil
                }
                queue.finishTransaction(transaction)
                
            case .deferred:
                // Purchase is pending approval (e.g., parental controls)
                DispatchQueue.main.async {
                    self.errorMessage = "Purchase is pending approval"
                }
                
            @unknown default:
                break
            }
        }
    }
    
    func paymentQueue(_ queue: SKPaymentQueue, restoreCompletedTransactionsFailedWithError error: Error) {
        DispatchQueue.main.async {
            self.purchaseStatus = .failed
            self.errorMessage = error.localizedDescription
        }
    }
    
    func paymentQueueRestoreCompletedTransactionsFinished(_ queue: SKPaymentQueue) {
        DispatchQueue.main.async {
            if queue.transactions.isEmpty {
                self.errorMessage = "No previous purchases to restore"
            } else {
                self.purchaseStatus = .restored
            }
        }
    }
    
    /// Validate receipt for purchase (basic implementation)
    /// In production, this should be done on your server
    private func validateReceipt(for transaction: SKPaymentTransaction) {
        guard let receiptURL = Bundle.main.appStoreReceiptURL,
              let receiptData = try? Data(contentsOf: receiptURL) else {
            print("Receipt validation failed: No receipt data available")
            return
        }
        
        // In a production app, you should:
        // 1. Send receiptData to your server
        // 2. Validate against Apple's production servers first
        // 3. If validation fails with "Sandbox receipt used in production", validate against sandbox
        // 4. Handle the response accordingly
        
        // For now, we'll just log that we have receipt data
        print("Receipt data available for validation (length: \(receiptData.count) bytes)")
        
        // Basic receipt validation could be added here
        // This is a placeholder for proper server-side validation
        validateReceiptWithApple(receiptData: receiptData)
    }
    
    /// Basic receipt validation with Apple's servers
    /// In production, this should be done on your server, not in the app
    private func validateReceiptWithApple(receiptData: Data) {
        // Convert receipt data to base64
        let receiptString = receiptData.base64EncodedString()
        
        // Create request payload
        let requestPayload: [String: Any] = [
            "receipt-data": receiptString,
            "password": "", // Your app's shared secret (if using auto-renewable subscriptions)
            "exclude-old-transactions": true
        ]
        
        // Try production environment first
        validateReceipt(payload: requestPayload, isProduction: true) { [weak self] success in
            if !success {
                // If production fails, try sandbox
                self?.validateReceipt(payload: requestPayload, isProduction: false) { _ in
                    // Handle sandbox validation result
                }
            }
        }
    }
    
    /// Validate receipt with Apple's servers
    private func validateReceipt(payload: [String: Any], isProduction: Bool, completion: @escaping (Bool) -> Void) {
        let urlString = isProduction ?
            "https://buy.itunes.apple.com/verifyReceipt" :
            "https://sandbox.itunes.apple.com/verifyReceipt"
        
        guard let url = URL(string: urlString) else {
            completion(false)
            return
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        do {
            request.httpBody = try JSONSerialization.data(withJSONObject: payload)
        } catch {
            print("Receipt validation error: Failed to serialize request")
            completion(false)
            return
        }
        
        URLSession.shared.dataTask(with: request) { data, response, error in
            guard let data = data,
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let status = json["status"] as? Int else {
                print("Receipt validation error: Invalid response")
                completion(false)
                return
            }
            
            let success = status == 0
            if success {
                print("Receipt validation successful")
            } else {
                print("Receipt validation failed with status: \(status)")
            }
            completion(success)
        }.resume()
    }
}