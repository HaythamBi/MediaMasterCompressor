import Foundation
import UIKit
import Combine

/// Manages background task lifecycle for long-running operations
class BackgroundTaskManager {
    /// Background task identifier
    private var backgroundTaskID: UIBackgroundTaskIdentifier = .invalid
    
    /// Timer for monitoring background time
    private var backgroundTimeMonitor: Timer?
    
    /// State saving callback
    private var saveStateCallback: (() -> Void)?
    
    /// Initialize with state saving callback
    /// - Parameter saveStateCallback: Function to call when state needs to be saved
    init(saveStateCallback: (() -> Void)? = nil) {
        self.saveStateCallback = saveStateCallback
        
        // Register for app lifecycle notifications
        registerForAppLifecycleNotifications()
    }
    
    /// Register for app lifecycle notifications
    private func registerForAppLifecycleNotifications() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(appWillResignActive),
            name: UIApplication.willResignActiveNotification,
            object: nil
        )
        
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(appDidEnterBackground),
            name: UIApplication.didEnterBackgroundNotification,
            object: nil
        )
        
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(appWillEnterForeground),
            name: UIApplication.willEnterForegroundNotification,
            object: nil
        )
    }
    
    deinit {
        NotificationCenter.default.removeObserver(self)
        endBackgroundTask()
    }
    
    /// App will resign active handler
    @objc private func appWillResignActive() {
        print("[BackgroundTaskManager] App will resign active")
        saveState()
    }
    
    /// App did enter background handler
    @objc private func appDidEnterBackground() {
        print("[BackgroundTaskManager] App did enter background")
        if backgroundTaskID == .invalid {
            beginBackgroundTask()
        }
    }
    
    /// App will enter foreground handler
    @objc private func appWillEnterForeground() {
        print("[BackgroundTaskManager] App will enter foreground")
    }
    
    /// Begin a background task
    func beginBackgroundTask() {
        // Check if there's an existing background task and end it properly
        if backgroundTaskID != .invalid {
            endBackgroundTask()
        }
        
        // Start a new background task
        backgroundTaskID = UIApplication.shared.beginBackgroundTask { [weak self] in
            // This closure executes when time is about to expire
            print("[BackgroundTaskManager] Background task running out of time, attempting to save state...")
            
            // Try to save progress state before expiration
            self?.saveState()
            
            // End the task properly
            self?.endBackgroundTask()
        }
        
        print("[BackgroundTaskManager] Background task started: \(backgroundTaskID)")
        
        // Monitor remaining background time periodically
        startBackgroundTimeMonitoring()
    }
    
    /// End the background task
    func endBackgroundTask() {
        if backgroundTaskID != .invalid {
            print("[BackgroundTaskManager] Ending background task: \(backgroundTaskID)")
            UIApplication.shared.endBackgroundTask(backgroundTaskID)
            backgroundTaskID = .invalid
            
            // Stop the timer if it's running
            backgroundTimeMonitor?.invalidate()
            backgroundTimeMonitor = nil
        }
    }
    
    /// Start monitoring background time
    private func startBackgroundTimeMonitoring() {
        // Stop existing timer if any
        backgroundTimeMonitor?.invalidate()
        
        // Create a new timer that checks remaining time every 10 seconds
        backgroundTimeMonitor = Timer.scheduledTimer(withTimeInterval: 10.0, repeats: true) { [weak self] _ in
            self?.checkRemainingBackgroundTime()
        }
    }
    
    /// Check remaining background time and take action if needed
    private func checkRemainingBackgroundTime() {
        // Get the time remaining for the background task
        let timeRemaining = UIApplication.shared.backgroundTimeRemaining
        
        // If not unlimited, log the remaining time
        if timeRemaining < Double.infinity {
            print("[BackgroundTaskManager] Background time remaining: \(Int(timeRemaining))s")
            
            // If less than 30 seconds remaining, attempt to save state and request more time
            if timeRemaining < 30.0 {
                print("[BackgroundTaskManager] Background time running low, attempting to save state and extend...")
                saveState()
                
                // Attempt to get more time by ending current and beginning new task
                let oldTaskID = backgroundTaskID
                
                // Try to get a new background task
                let newTaskID = UIApplication.shared.beginBackgroundTask { [weak self] in
                    self?.endBackgroundTask()
                }
                
                // If we got a valid new task, end the old one and set the new one
                if newTaskID != .invalid {
                    UIApplication.shared.endBackgroundTask(oldTaskID)
                    backgroundTaskID = newTaskID
                    print("[BackgroundTaskManager] Refreshed background task: \(backgroundTaskID)")
                }
            }
        }
    }
    
    /// Save state using the callback
    private func saveState() {
        saveStateCallback?()
    }
    
    /// Update the save state callback
    /// - Parameter callback: The new callback to use
    func updateSaveStateCallback(_ callback: @escaping () -> Void) {
        saveStateCallback = callback
    }
}