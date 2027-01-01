import Foundation
import Photos
import AVFoundation
import CoreMedia

/// Compresses videos from the photo library using AVAssetWriter (primary) with AVAssetExportSession fallback
final class VideoCompressor {
    static let shared = VideoCompressor()
    
    private let mediaSaver = MediaSaver.shared
    private let writerCompressor = AVAssetWriterVideoCompressor()
    
    private init() {}
    
    // MARK: - Main Entry Point
    
    /// Compress a single video item
    /// - Parameters:
    ///   - item: The media item to compress
    ///   - settings: Compression settings
    ///   - progressCallback: Progress updates (0.0 to 1.0)
    /// - Returns: Compression result
    func compress(
        item: MediaItem,
        settings: CompressionSettings,
        progressCallback: @escaping (Double) -> Void
    ) async -> Compression.ItemResult {
        let asset = item.asset
        
        guard asset.mediaType == .video else {
            return Compression.ItemResult(originalSize: 0, compressedSize: 0, spaceSaved: 0,
                                          error: NSError(domain: "VideoCompressor", code: 3001, userInfo: [NSLocalizedDescriptionKey: "Asset is not a video"]),
                                          userCancelled: false, skippedMessage: nil)
        }
        
        // Step 1: Fetch original video file size
        let originalSize: Int64
        switch await fetchVideoSize(for: asset) {
        case .success(let size):
            originalSize = size
        case .failure:
            // Fallback to item's stored size
            originalSize = await MainActor.run { item.originalSize }
        }
        
        progressCallback(0.05)
        
        // Step 2: Compress the video
        let compressResult = await compressVideo(asset: asset, settings: settings, progressCallback: progressCallback)
        
        switch compressResult {
        case .success(let outputURL):
            defer { mediaSaver.cleanup(url: outputURL) }
            
            // Get compressed file size
            let compressedSize: Int64
            do {
                compressedSize = try mediaSaver.fileSize(at: outputURL)
            } catch {
                return Compression.ItemResult(originalSize: originalSize, compressedSize: originalSize, spaceSaved: 0,
                                              error: error, userCancelled: false, skippedMessage: nil)
            }
            
            // Check if compression actually reduced size
            if compressedSize >= originalSize && originalSize > 0 {
                let msg = "No improvement. Video may already be well-optimized or selected quality is too high."
                return Compression.ItemResult(originalSize: originalSize, compressedSize: originalSize, spaceSaved: 0,
                                              error: nil, userCancelled: false, skippedMessage: msg)
            }
            
            // Save compressed video to photo library
            do {
                try await mediaSaver.saveVideo(at: outputURL, originalAsset: asset)
                let spaceSaved = originalSize - compressedSize
                return Compression.ItemResult(originalSize: originalSize, compressedSize: compressedSize, spaceSaved: spaceSaved,
                                              error: nil, userCancelled: false, skippedMessage: nil)
            } catch {
                return Compression.ItemResult(originalSize: originalSize, compressedSize: originalSize, spaceSaved: 0,
                                              error: error, userCancelled: false, skippedMessage: nil)
            }
            
        case .failure(let error):
            let isCancelled = error is CancellationError || (error as NSError).code == 3006
            return Compression.ItemResult(originalSize: originalSize, compressedSize: originalSize, spaceSaved: 0,
                                          error: error, userCancelled: isCancelled, skippedMessage: nil)
        }
    }
    
    // MARK: - Video Compression Pipeline
    
    /// Compress a video using AVAssetWriter (primary) with AVAssetExportSession fallback
    private func compressVideo(
        asset: PHAsset,
        settings: CompressionSettings,
        progressCallback: @escaping (Double) -> Void
    ) async -> Result<URL, Error> {
        // Step 1: Get the original video AVAsset
        guard let avAsset = await fetchOriginalVideoAsset(for: asset) else {
            return .failure(NSError(domain: "VideoCompressor", code: 3003, userInfo: [NSLocalizedDescriptionKey: "Unable to fetch original video asset"]))
        }
        
        // Step 2: Analyze video characteristics
        let videoInfo = await analyzeVideoCharacteristics(asset: avAsset)
        print("[VideoCompressor] Video analysis: \(videoInfo.description)")
        
        // Step 3: Create output URL
        let outputURL = mediaSaver.createTemporaryVideoURL()
        
        // Step 4: Use AVAssetWriter pipeline (primary)
        let config = AVAssetWriterVideoCompressor.CompressionConfig.from(
            settings: settings,
            videoInfo: videoInfo
        )
        print("[VideoCompressor] Using AVAssetWriter pipeline. Config: bitrate=\(config.videoBitrate/1000)kbps, codec=\(config.videoCodec.rawValue)")
        
        let writerResult = await writerCompressor.compress(
            inputAsset: avAsset,
            outputURL: outputURL,
            config: config,
            progressCallback: progressCallback
        )
        
        switch writerResult {
        case .success:
            return writerResult
        case .failure(let writerError):
            print("[VideoCompressor] AVAssetWriter failed: \(writerError.localizedDescription). Falling back to AVAssetExportSession.")
            // Clean up failed writer output
            mediaSaver.cleanup(url: outputURL)
            
            // Fallback: use AVAssetExportSession
            let fallbackURL = mediaSaver.createTemporaryVideoURL()
            return await performExportSessionCompression(
                inputAsset: avAsset,
                outputURL: fallbackURL,
                settings: settings,
                videoInfo: videoInfo,
                progressCallback: progressCallback
            )
        }
    }
    
    // MARK: - Video Asset Fetching
    
    /// Fetch video file size for a PHAsset
    func fetchVideoSize(for asset: PHAsset) async -> Result<Int64, Error> {
        guard asset.mediaType == .video else {
            return .failure(NSError(domain: "VideoCompressor", code: 3001, userInfo: [NSLocalizedDescriptionKey: "Asset is not a video"]))
        }
        
        return await withCheckedContinuation { continuation in
            let resources = PHAssetResource.assetResources(for: asset)
            if let resource = resources.first,
               let fileSize = resource.value(forKey: "fileSize") as? NSNumber {
                continuation.resume(returning: .success(fileSize.int64Value))
            } else {
                // Fallback: request video and get file size
                let options = PHVideoRequestOptions()
                options.version = .original
                options.deliveryMode = .highQualityFormat
                options.isNetworkAccessAllowed = true
                
                PHImageManager.default().requestAVAsset(forVideo: asset, options: options) { avAsset, _, info in
                    if let urlAsset = avAsset as? AVURLAsset {
                        do {
                            let attributes = try FileManager.default.attributesOfItem(atPath: urlAsset.url.path)
                            let size = Int64(attributes[.size] as? UInt64 ?? 0)
                            continuation.resume(returning: .success(size))
                        } catch {
                            continuation.resume(returning: .failure(error))
                        }
                    } else if let error = info?[PHImageErrorKey] as? Error {
                        continuation.resume(returning: .failure(error))
                    } else {
                        continuation.resume(returning: .failure(NSError(domain: "VideoCompressor", code: 3002, userInfo: [NSLocalizedDescriptionKey: "Unable to determine video file size"])))
                    }
                }
            }
        }
    }
    
    /// Fetch the original AVAsset for a video PHAsset
    /// Uses `.current` version — `.original` ignores deliveryMode and triggers warnings
    func fetchOriginalVideoAsset(for asset: PHAsset) async -> AVAsset? {
        return await withCheckedContinuation { continuation in
            let options = PHVideoRequestOptions()
            options.version = .current
            options.deliveryMode = .highQualityFormat
            options.isNetworkAccessAllowed = true
            
            PHImageManager.default().requestAVAsset(forVideo: asset, options: options) { avAsset, _, info in
                if let error = info?[PHImageErrorKey] as? Error {
                    print("[VideoCompressor] Error fetching video asset: \(error.localizedDescription)")
                    continuation.resume(returning: nil)
                } else {
                    continuation.resume(returning: avAsset)
                }
            }
        }
    }
    
    // MARK: - Video Analysis
    
    /// Analyze video characteristics to make smart compression decisions
    func analyzeVideoCharacteristics(asset: AVAsset) async -> Compression.VideoInfo {
        var width: Int = 0
        var height: Int = 0
        var duration: Double = 0
        var bitrate: Double = 0
        var codec: String = "unknown"
        
        do {
            duration = try await asset.load(.duration).seconds
            
            let videoTracks = try await asset.loadTracks(withMediaType: .video)
            if let videoTrack = videoTracks.first {
                let naturalSize = try await videoTrack.load(.naturalSize)
                width = Int(naturalSize.width)
                height = Int(naturalSize.height)
                
                let estimatedDataRate = try await videoTrack.load(.estimatedDataRate)
                bitrate = Double(estimatedDataRate)
                
                let formatDescriptions = try await videoTrack.load(.formatDescriptions)
                if let formatDescription = formatDescriptions.first {
                    let codecType = CMFormatDescriptionGetMediaSubType(formatDescription)
                    codec = fourCharCodeToString(codecType)
                }
            }
        } catch {
            print("[VideoCompressor] Error analyzing video characteristics: \(error.localizedDescription)")
        }
        
        return Compression.VideoInfo(
            width: width,
            height: height,
            duration: duration,
            bitrate: bitrate,
            codec: codec
        )
    }
    
    // MARK: - Smart Preset Selection
    
    /// Smart export preset selection based on video characteristics.
    /// Ensures we never select a preset that would upscale the video (causes VT -12900 errors).
    private func getSmartExportPreset(for quality: CompressionSettings.CompressionQuality, useHEVC: Bool, videoInfo: Compression.VideoInfo) -> String {
        let maxDimension = videoInfo.maxDimension
        let isAlreadyHEVC = videoInfo.codec.contains("hvc") || videoInfo.codec.contains("hev") || videoInfo.codec.contains("265")
        let isLowBitrate = videoInfo.bitrate > 0 && videoInfo.bitrate < 1_000_000
        let isStandardWidth = [320, 352, 480, 640, 720, 960, 1080, 1280, 1440, 1920, 2560, 2880, 3840, 4096, 7680].contains(videoInfo.width)
        let isStandardHeight = [240, 288, 360, 480, 540, 640, 720, 1080, 1280, 1440, 1920, 2160, 2880, 3840, 4320].contains(videoInfo.height)
        let hasNonStandardDimensions = !isStandardWidth && !isStandardHeight
        
        print("[VideoCompressor] Smart preset selection - Resolution: \(videoInfo.width)x\(videoInfo.height), Codec: \(videoInfo.codec), Bitrate: \(videoInfo.bitrate), IsHEVC: \(isAlreadyHEVC), MaxDim: \(maxDimension), NonStandard: \(hasNonStandardDimensions)")
        
        // If video is already HEVC and has low bitrate, prefer H.264 for potential size reduction
        if isAlreadyHEVC && isLowBitrate {
            print("[VideoCompressor] Video is already HEVC with low bitrate, using H.264 for better compression")
            return getExportPreset(for: quality)
        }
        
        // For videos ≤ 1080p OR with non-standard dimensions OR low bitrate:
        // Use H.264 quality-based presets — most reliable, adapt to ANY input resolution
        if maxDimension <= 1080 || isLowBitrate || hasNonStandardDimensions {
            let preset: String
            switch quality {
            case .high:
                preset = AVAssetExportPresetHighestQuality
            case .medium:
                preset = AVAssetExportPresetMediumQuality
            case .low:
                preset = AVAssetExportPresetLowQuality
            }
            print("[VideoCompressor] Using reliable H.264 quality preset: \(preset) (maxDim: \(maxDimension), nonStandard: \(hasNonStandardDimensions), lowBitrate: \(isLowBitrate))")
            return preset
        }
        
        // For large (> 1080p) standard-resolution videos, use resolution-aware HEVC logic
        return getExportPresetWithHEVC(for: quality, useHEVC: useHEVC, maxDimension: maxDimension)
    }
    
    /// Get the basic H.264 quality-based export preset
    private func getExportPreset(for quality: CompressionSettings.CompressionQuality) -> String {
        switch quality {
        case .high:   return AVAssetExportPresetHighestQuality
        case .medium: return AVAssetExportPresetMediumQuality
        case .low:    return AVAssetExportPresetLowQuality
        }
    }
    
    /// Get resolution-aware HEVC export preset.
    /// CRITICAL: Never select a resolution-specific preset whose target resolution
    /// exceeds the input video's resolution.
    private func getExportPresetWithHEVC(for quality: CompressionSettings.CompressionQuality, useHEVC: Bool, maxDimension: Int) -> String {
        if useHEVC {
            let allPresets = AVAssetExportSession.allExportPresets()
            switch quality {
            case .high:
                if allPresets.contains(AVAssetExportPresetHEVCHighestQuality) {
                    return AVAssetExportPresetHEVCHighestQuality
                }
            case .medium:
                if maxDimension >= 3840, allPresets.contains(AVAssetExportPresetHEVC3840x2160) {
                    return AVAssetExportPresetHEVC3840x2160
                }
                if maxDimension >= 1920, allPresets.contains(AVAssetExportPresetHEVC1920x1080) {
                    return AVAssetExportPresetHEVC1920x1080
                }
                if allPresets.contains(AVAssetExportPresetHEVCHighestQuality) {
                    return AVAssetExportPresetHEVCHighestQuality
                }
            case .low:
                if maxDimension >= 1920, allPresets.contains(AVAssetExportPresetHEVC1920x1080) {
                    return AVAssetExportPresetHEVC1920x1080
                }
                if allPresets.contains(AVAssetExportPresetHEVCHighestQuality) {
                    return AVAssetExportPresetHEVCHighestQuality
                }
            }
        }
        
        // Fallback to H.264 quality-based presets
        return getExportPreset(for: quality)
    }
    
    // MARK: - AVAssetExportSession Fallback
    
    /// Perform video compression using AVAssetExportSession with stall detection
    private func performExportSessionCompression(
        inputAsset: AVAsset,
        outputURL: URL,
        settings: CompressionSettings,
        videoInfo: Compression.VideoInfo,
        progressCallback: @escaping (Double) -> Void
    ) async -> Result<URL, Error> {
        let exportPreset = getSmartExportPreset(for: settings.quality, useHEVC: settings.useHEVC, videoInfo: videoInfo)
        print("[VideoCompressor] Selected export preset: \(exportPreset)")
        
        let compatiblePresets = AVAssetExportSession.exportPresets(compatibleWith: inputAsset)
        print("[VideoCompressor] Compatible presets: \(compatiblePresets)")
        
        let presetToUse: String
        if compatiblePresets.contains(exportPreset) {
            presetToUse = exportPreset
        } else {
            let qualityFallbacks = [AVAssetExportPresetMediumQuality, AVAssetExportPresetLowQuality, AVAssetExportPresetHighestQuality]
            presetToUse = qualityFallbacks.first(where: { compatiblePresets.contains($0) }) ?? AVAssetExportPresetMediumQuality
            print("[VideoCompressor] Desired preset \(exportPreset) not compatible, using fallback: \(presetToUse)")
        }
        
        print("[VideoCompressor] Starting export with preset: \(presetToUse), output: \(outputURL.lastPathComponent)")
        return await performCompressionWithPreset(
            inputAsset: inputAsset,
            outputURL: outputURL,
            preset: presetToUse,
            settings: settings,
            progressCallback: progressCallback
        )
    }
    
    /// Perform compression with a specific preset using callback-based API with stall detection
    private func performCompressionWithPreset(
        inputAsset: AVAsset,
        outputURL: URL,
        preset: String,
        settings: CompressionSettings,
        progressCallback: @escaping (Double) -> Void
    ) async -> Result<URL, Error> {
        guard let exportSession = AVAssetExportSession(asset: inputAsset, presetName: preset) else {
            print("[VideoCompressor] ERROR: Failed to create AVAssetExportSession with preset: \(preset)")
            return .failure(NSError(domain: "VideoCompressor", code: 3004, userInfo: [NSLocalizedDescriptionKey: "Unable to create export session with preset: \(preset)"]))
        }
        
        // Determine output file type — prefer .mp4
        let supportedTypes = exportSession.supportedFileTypes
        let outputFileType: AVFileType
        if supportedTypes.contains(.mp4) {
            outputFileType = .mp4
        } else if supportedTypes.contains(.mov) {
            outputFileType = .mov
        } else {
            outputFileType = supportedTypes.first ?? .mp4
        }
        print("[VideoCompressor] Export session created. Preset: \(preset), FileType: \(outputFileType.rawValue)")
        
        exportSession.outputURL = outputURL
        exportSession.outputFileType = outputFileType
        exportSession.shouldOptimizeForNetworkUse = true
        
        if settings.preserveMetadata {
            exportSession.metadataItemFilter = AVMetadataItemFilter.forSharing()
        }
        
        // Use callback-based exportAsynchronously with stall detection
        // The async export() method can hang indefinitely with VideoToolbox errors
        nonisolated(unsafe) let unsafeExportSession = exportSession
        
        let videoDuration = try? await inputAsset.load(.duration).seconds
        let timeoutSeconds: Double = max(60, (videoDuration ?? 120) * 2)
        print("[VideoCompressor] Export starting with timeout: \(Int(timeoutSeconds))s")
        
        let exportResult: AVAssetExportSession.Status = await withCheckedContinuation { continuation in
            var hasResumed = false
            let resumeLock = NSLock()
            
            func safeResume(with status: AVAssetExportSession.Status) {
                resumeLock.lock()
                defer { resumeLock.unlock() }
                guard !hasResumed else { return }
                hasResumed = true
                continuation.resume(returning: status)
            }
            
            // Start the export
            unsafeExportSession.exportAsynchronously {
                print("[VideoCompressor] Export callback fired. Status: \(unsafeExportSession.status.rawValue)")
                safeResume(with: unsafeExportSession.status)
            }
            
            // Stall detection: monitor progress, cancel if stuck
            Task {
                var lastProgress: Float = -1
                var stallCount = 0
                let maxStallChecks = Int(timeoutSeconds / 2)
                
                while !Task.isCancelled {
                    try? await Task.sleep(nanoseconds: 2_000_000_000) // 2 seconds
                    
                    let currentProgress = unsafeExportSession.progress
                    let currentStatus = unsafeExportSession.status
                    
                    let progressValue = Double(currentProgress)
                    await MainActor.run {
                        progressCallback(progressValue)
                    }
                    
                    if currentStatus != .exporting && currentStatus != .waiting {
                        print("[VideoCompressor] Export ended during monitoring. Status: \(currentStatus.rawValue)")
                        return
                    }
                    
                    if currentProgress == lastProgress {
                        stallCount += 1
                        if stallCount >= maxStallChecks {
                            print("[VideoCompressor] Export stalled for \(stallCount * 2)s at progress \(currentProgress). Cancelling.")
                            unsafeExportSession.cancelExport()
                            safeResume(with: .cancelled)
                            return
                        }
                        if stallCount >= 5 {
                            print("[VideoCompressor] WARNING: Export progress stalled at \(currentProgress) for \(stallCount * 2)s")
                        }
                    } else {
                        stallCount = 0
                    }
                    lastProgress = currentProgress
                }
            }
        }
        
        // Check results
        switch exportResult {
        case .completed:
            print("[VideoCompressor] Video compression completed successfully with preset: \(preset)")
            progressCallback(1.0)
            return .success(outputURL)
            
        case .failed:
            let error = exportSession.error ?? NSError(domain: "VideoCompressor", code: 3005, userInfo: [NSLocalizedDescriptionKey: "Export failed with unknown error"])
            print("[VideoCompressor] Video compression failed with preset \(preset): \(error.localizedDescription)")
            try? FileManager.default.removeItem(at: outputURL)
            return .failure(error)
            
        case .cancelled:
            print("[VideoCompressor] Video compression was cancelled/timed out with preset: \(preset)")
            try? FileManager.default.removeItem(at: outputURL)
            return .failure(NSError(domain: "VideoCompressor", code: 3006, userInfo: [NSLocalizedDescriptionKey: "Video compression was cancelled or timed out"]))
            
        default:
            print("[VideoCompressor] Video compression ended with unexpected status: \(exportResult.rawValue)")
            try? FileManager.default.removeItem(at: outputURL)
            return .failure(NSError(domain: "VideoCompressor", code: 3007, userInfo: [NSLocalizedDescriptionKey: "Video compression ended with unexpected status"]))
        }
    }
    
    // MARK: - Helpers
    
    /// Convert FourCharCode to readable string
    private func fourCharCodeToString(_ code: FourCharCode) -> String {
        let codeUInt32 = UInt32(code)
        let bytes: [UInt8] = [
            UInt8((codeUInt32 >> 24) & 0xFF),
            UInt8((codeUInt32 >> 16) & 0xFF),
            UInt8((codeUInt32 >> 8) & 0xFF),
            UInt8(codeUInt32 & 0xFF)
        ]
        return String(bytes: bytes, encoding: .ascii) ?? "unknown"
    }
}
