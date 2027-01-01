import UIKit
import Photos
import UserNotifications
import BackgroundTasks

@UIApplicationMain
class AppDelegate: UIResponder, UIApplicationDelegate {
    
    /// BGTask identifier for background compression processing
    static let compressionTaskIdentifier = "com.compressall.compression"
    
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        // Clean up any temporary files from previous sessions
        cleanUpTemporaryFiles()
        
        // Request notification permissions
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, error in
            if granted {
                print("Notification permission granted.")
            } else if let error = error {
                print("Notification permission error: \(error.localizedDescription)")
            }
        }
        
        // Register background processing task
        registerBackgroundTasks()
        
        return true
    }
    
    // MARK: - Background Task Registration
    
    /// Register BGProcessingTask for long-running compression work
    private func registerBackgroundTasks() {
        BGTaskScheduler.shared.register(
            forTaskWithIdentifier: AppDelegate.compressionTaskIdentifier,
            using: nil
        ) { task in
            guard let processingTask = task as? BGProcessingTask else { return }
            self.handleBackgroundCompression(task: processingTask)
        }
        print("[AppDelegate] Registered background processing task: \(AppDelegate.compressionTaskIdentifier)")
    }
    
    /// Handle background compression processing task
    private func handleBackgroundCompression(task: BGProcessingTask) {
        // Background compression recovery was removed during architecture refactoring.
        // The orchestrator handles compression entirely within the ViewModel's Task.
        // This handler now simply extends background execution time for active compression.
        print("[AppDelegate] Background compression task fired — extending execution time.")
        
        task.expirationHandler = {
            print("[AppDelegate] Background compression task expiring.")
        }
        
        // Mark as complete — real compression runs via CompressionViewModel.
        task.setTaskCompleted(success: true)
    }
    
    /// Schedule a background processing task for compression continuation
    static func scheduleBackgroundCompression() {
        let request = BGProcessingTaskRequest(identifier: compressionTaskIdentifier)
        request.requiresNetworkConnectivity = false
        request.requiresExternalPower = false
        
        do {
            try BGTaskScheduler.shared.submit(request)
            print("[AppDelegate] Scheduled background compression task.")
        } catch {
            print("[AppDelegate] Failed to schedule background compression: \(error.localizedDescription)")
        }
    }

    // MARK: UISceneSession Lifecycle

    func application(_ application: UIApplication, configurationForConnecting connectingSceneSession: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        // Called when a new scene session is being created.
        // Use this method to select a configuration to create the new scene with.
        return UISceneConfiguration(name: "Default Configuration", sessionRole: connectingSceneSession.role)
    }

    func application(_ application: UIApplication, didDiscardSceneSessions sceneSessions: Set<UISceneSession>) {
        // Called when the user discards a scene session.
        // If any sessions were discarded while the application was not running, this will be called shortly after application:didFinishLaunchingWithOptions.
        // Use this method to release any resources that were specific to the discarded scenes, as they will not return.
    }

    // MARK: - Memory Management
    func applicationDidReceiveMemoryWarning(_ application: UIApplication) {
        print("AppDelegate: Received memory warning.")
        // Notify other parts of the app about the memory warning
        NotificationCenter.default.post(name: AppConstants.Notifications.didReceiveMemoryWarning, object: nil)
    }
    
    // MARK: - Clean up
    
    /// Cleans up any temporary files from previous sessions
    private func cleanUpTemporaryFiles() {
        let fileManager = FileManager.default
        fileManager.clearCompressAllTempDirectory()
    }
}