import SwiftUI
import Photos
import UserNotifications
import UIKit
import Combine

/// View model for compression configuration and processing
@MainActor
class CompressionViewModel: ObservableObject {
    // MARK: - Published Properties
    @Published var settings = CompressionSettings()
    @Published var isCompressing = false
    @Published var isComplete = false
    @Published var progress: Double = 0
    @Published var currentItem: MediaItem? = nil
    @Published var compressionSummary: Compression.Summary? = nil
    @Published var showPhotoLibraryErrorAlert: Bool = false
    @Published var photoErrorForAlert: PhotoLibraryError? = nil
    @Published var genericErrorForAlert: Error? = nil
    @Published var isDeletingOriginals: Bool = false
    @Published var currentPhase: Compression.Phase = .idle
    
    // MARK: - Private Properties
    private let orchestrator = CompressionOrchestrator.shared
    private var backgroundTaskID: UIBackgroundTaskIdentifier = .invalid
    private var compressionTask: Task<Void, Never>?
    private var cancellables = Set<AnyCancellable>()
    
    // MARK: - Init
    init() {
        settings.objectWillChange
            .sink { [weak self] _ in self?.objectWillChange.send() }
            .store(in: &cancellables)
    }
    
    deinit {
        NotificationCenter.default.removeObserver(self)
    }
    
    // MARK: - Settings
    func loadSettings() { settings.loadSettings() }
    func saveSettings() { settings.saveSettings() }
    
    // MARK: - Compression Control
    
    func startCompressionProcess(items: [MediaItem]) {
        isCompressing = true
        isComplete = false
        progress = 0
        currentItem = nil
        compressionSummary = nil
        isDeletingOriginals = false
        photoErrorForAlert = nil
        genericErrorForAlert = nil
        showPhotoLibraryErrorAlert = false
        currentPhase = .preparing
        
        // Set all items to queued
        for item in items { item.status = .queued }
        saveSettings()
        
        compressionTask = Task {
            beginBackgroundTask()
            defer {
                Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 500_000_000)
                    self.endBackgroundTask()
                }
            }
            
            let summary = await performCompression(items: items)
            
            if isCompressing {
                compressionSummary = summary
                isComplete = true
                isCompressing = false
                progress = 1.0
                currentPhase = .idle
                
                if settings.notifyOnCompletion && summary.successfulItems > 0 {
                    scheduleCompletionNotification(summary: summary)
                }
            }
        }
    }
    
    func cancelCompression() {
        compressionTask?.cancel()
        compressionTask = nil
        isCompressing = false
        currentPhase = .idle
        endBackgroundTask()
    }
    
    // MARK: - Compression Execution
    
    private func performCompression(items: [MediaItem]) async -> Compression.Summary {
        // Check photo library permission for deletion
        if settings.deleteOriginals {
            let status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
            if status == .denied || status == .restricted {
                self.photoErrorForAlert = .accessDeniedOrRestricted
                self.showPhotoLibraryErrorAlert = true
                self.isCompressing = false
                return Compression.Summary(
                    totalItems: items.count, successfulItems: 0, failedItems: items.count,
                    skippedItems: 0, totalSpaceSaved: 0, originalSize: 0, compressedSize: 0,
                    errors: [PhotoLibraryError.accessDeniedOrRestricted]
                )
            }
        }
        
        let summary = await orchestrator.compressMediaItems(
            items,
            settings: settings,
            progressCallback: { [weak self] progressData in
                guard let self = self else { return }
                self.progress = progressData.overallProgress
                self.currentItem = progressData.item
                self.currentPhase = progressData.phase
                
                // Update isDeletingOriginals flag for UI
                self.isDeletingOriginals = progressData.phase == .deletingOriginals
                
                // Update item status during compression — only if not already terminal
                if let item = progressData.item, progressData.phase == .compressing {
                    if !item.status.isComplete && !item.status.isFailed && !item.status.isSkipped {
                        item.status = .processing(progress: progressData.itemProgress)
                    }
                }
                
                self.objectWillChange.send()
            },
            itemCompletionCallback: { [weak self] item, success, errorMessage in
                guard let self = self else { return }
                // CompressionOrchestrator already sets item.status — only fix up if needed
                if success && !item.status.isComplete {
                    item.status = .completed(spacesSaved: 0)
                } else if !success, let msg = errorMessage {
                    if msg.contains("Skipped") && !item.status.isSkipped {
                        item.status = .skipped(message: msg)
                    } else if !item.status.isFailed && !item.status.isSkipped {
                        item.status = .failed(error: NSError(domain: "Compression", code: 1, userInfo: [NSLocalizedDescriptionKey: msg]))
                    }
                }
                self.objectWillChange.send()
            },
            errorHandler: { [weak self] error in
                guard let self = self else { return }
                Task { @MainActor in
                    if let photoError = error as? PhotoLibraryError {
                        self.photoErrorForAlert = photoError
                    } else {
                        self.genericErrorForAlert = error
                    }
                    self.showPhotoLibraryErrorAlert = true
                    self.isCompressing = false
                }
            }
        )
        return summary
    }
    
    // MARK: - Alert Handling
    func handleAlertDismissal() {
        photoErrorForAlert = nil
        genericErrorForAlert = nil
    }
    
    // MARK: - Notifications
    func scheduleCompletionNotification(summary: Compression.Summary) {
        let content = UNMutableNotificationContent()
        content.title = "Compression Complete"
        content.body = "Finished compressing \(summary.successfulItems) of \(summary.totalItems). Space saved: \(summary.formattedSpaceSaved)."
        content.sound = .default
        
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request) { error in
            if let error = error { print("Notification error: \(error.localizedDescription)") }
        }
    }
    
    // MARK: - Background Task Management
    private func beginBackgroundTask() {
        backgroundTaskID = UIApplication.shared.beginBackgroundTask(withName: "MediaCompression") { [weak self] in
            self?.endBackgroundTask()
        }
        print("[CompressionViewModel] Background task started: \(backgroundTaskID)")
    }
    
    private func endBackgroundTask() {
        guard backgroundTaskID != .invalid else { return }
        print("[CompressionViewModel] Background task ended: \(backgroundTaskID)")
        UIApplication.shared.endBackgroundTask(backgroundTaskID)
        backgroundTaskID = .invalid
    }
}
