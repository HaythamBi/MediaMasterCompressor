import Foundation
import AVFoundation
import CoreMedia
import VideoToolbox

/// High-performance video compression engine using AVAssetReader + AVAssetWriter.
/// Supports any input resolution, codec, and dimension — no VideoToolbox -12900 errors.
/// Provides frame-level progress reporting and configurable bitrate/codec.
final class AVAssetWriterVideoCompressor {
    
    // MARK: - Types
    
    /// Configuration for video compression
    struct CompressionConfig {
        let videoBitrate: Int           // Target video bitrate in bits per second
        let audioBitrate: Int           // Target audio bitrate in bits per second
        let videoCodec: AVVideoCodecType // .h264 or .hevc
        let audioCodec: AudioFormatID   // kAudioFormatMPEG4AAC
        let maxKeyFrameInterval: Int    // GOP size
        let preserveResolution: Bool    // Keep original resolution
        let targetWidth: Int?           // Optional target width (nil = keep original)
        let targetHeight: Int?          // Optional target height (nil = keep original)
        
        /// Create config from CompressionSettings + video characteristics
        static func from(
            settings: CompressionSettings,
            videoInfo: Compression.VideoInfo
        ) -> CompressionConfig {
            let originalBitrate = videoInfo.bitrate > 0 ? videoInfo.bitrate : 2_000_000
            let isAlreadyHEVC = videoInfo.codec.contains("hvc") || videoInfo.codec.contains("hev") || videoInfo.codec.contains("265")
            
            // Determine target bitrate based on quality setting
            let bitrateMultiplier: Double
            switch settings.quality {
            case .high:
                bitrateMultiplier = 0.7  // 30% reduction
            case .medium:
                bitrateMultiplier = 0.5  // 50% reduction
            case .low:
                bitrateMultiplier = 0.3  // 70% reduction
            }
            
            // Calculate target bitrate with a reasonable floor
            let targetBitrate = max(200_000, Int(originalBitrate * bitrateMultiplier))
            
            // Choose codec: H.264 is universally reliable for all resolutions and dimensions.
            // HEVC can trigger VideoToolbox -12900 errors on:
            //   - Non-standard dimensions (e.g., 464×848, 368×624)
            //   - Dimensions not divisible by 2 (odd width/height)
            //   - iOS Simulator (no hardware HEVC encoder)
            //   - Small resolution videos where HEVC overhead negates gains
            //
            // Only use HEVC for large (>1080p) standard videos where the codec
            // efficiency gains are significant and encoding is reliable.
            let maxDim = max(videoInfo.width, videoInfo.height)
            let widthEvenlyDivisible = videoInfo.width % 16 == 0
            let heightEvenlyDivisible = videoInfo.height % 16 == 0
            let hasCleanDimensions = widthEvenlyDivisible && heightEvenlyDivisible
            let isLargeVideo = maxDim > 1080
            
            let useHEVC = settings.useHEVC
                && isLargeVideo
                && hasCleanDimensions
                && !isAlreadyHEVC  // Don't re-encode HEVC to HEVC
            
            let videoCodec: AVVideoCodecType = useHEVC ? .hevc : .h264
            
            return CompressionConfig(
                videoBitrate: targetBitrate,
                audioBitrate: 128_000,  // 128 kbps AAC
                videoCodec: videoCodec,
                audioCodec: kAudioFormatMPEG4AAC,
                maxKeyFrameInterval: 30,
                preserveResolution: true,
                targetWidth: nil,
                targetHeight: nil
            )
        }
    }
    
    /// Errors specific to the writer-based compression
    enum CompressionError: LocalizedError {
        case cannotCreateReader(String)
        case cannotCreateWriter(String)
        case noVideoTrack
        case readerFailed(String)
        case writerFailed(String)
        case cancelled
        case outputFileMissing
        
        var errorDescription: String? {
            switch self {
            case .cannotCreateReader(let msg): return "Cannot create asset reader: \(msg)"
            case .cannotCreateWriter(let msg): return "Cannot create asset writer: \(msg)"
            case .noVideoTrack: return "No video track found in asset"
            case .readerFailed(let msg): return "Asset reader failed: \(msg)"
            case .writerFailed(let msg): return "Asset writer failed: \(msg)"
            case .cancelled: return "Compression was cancelled"
            case .outputFileMissing: return "Compressed output file not found"
            }
        }
    }
    
    // MARK: - Main Compression Method
    
    /// Compress a video using AVAssetReader + AVAssetWriter pipeline.
    /// Works with any resolution, codec, and dimension.
    /// - Parameters:
    ///   - inputAsset: The source AVAsset
    ///   - outputURL: Destination URL for compressed file
    ///   - config: Compression configuration
    ///   - progressCallback: Called with progress 0.0 to 1.0
    /// - Returns: Result with the output URL or error
    func compress(
        inputAsset: AVAsset,
        outputURL: URL,
        config: CompressionConfig,
        progressCallback: @escaping (Double) -> Void
    ) async -> Result<URL, Error> {
        
        // Remove existing file at output URL
        try? FileManager.default.removeItem(at: outputURL)
        
        do {
            // Get video duration for progress calculation
            let duration = try await inputAsset.load(.duration)
            let totalSeconds = CMTimeGetSeconds(duration)
            print("[AVAssetWriterCompressor] Starting compression. Duration: \(String(format: "%.1f", totalSeconds))s, Target bitrate: \(config.videoBitrate/1000)kbps, Codec: \(config.videoCodec.rawValue)")
            
            // Load tracks
            let videoTracks = try await inputAsset.loadTracks(withMediaType: .video)
            guard let videoTrack = videoTracks.first else {
                return .failure(CompressionError.noVideoTrack)
            }
            let audioTracks = try await inputAsset.loadTracks(withMediaType: .audio)
            let hasAudio = !audioTracks.isEmpty
            
            // Get video properties
            let naturalSize = try await videoTrack.load(.naturalSize)
            let preferredTransform = try await videoTrack.load(.preferredTransform)
            let nominalFrameRate = try await videoTrack.load(.nominalFrameRate)
            
            // Calculate output dimensions (respecting transform for rotation)
            let transformedSize = naturalSize.applying(preferredTransform)
            let outputWidth = abs(Int(transformedSize.width))
            let outputHeight = abs(Int(transformedSize.height))
            
            // Use original dimensions unless target is specified
            let finalWidth: Int
            let finalHeight: Int
            if let targetW = config.targetWidth, let targetH = config.targetHeight {
                finalWidth = targetW
                finalHeight = targetH
            } else {
                // Ensure even dimensions (required by H.264/HEVC encoders)
                finalWidth = outputWidth % 2 == 0 ? outputWidth : outputWidth + 1
                finalHeight = outputHeight % 2 == 0 ? outputHeight : outputHeight + 1
            }
            
            print("[AVAssetWriterCompressor] Input: \(Int(naturalSize.width))x\(Int(naturalSize.height)), Output: \(finalWidth)x\(finalHeight), FPS: \(nominalFrameRate)")
            
            // === SET UP READER ===
            let reader: AVAssetReader
            do {
                reader = try AVAssetReader(asset: inputAsset)
            } catch {
                return .failure(CompressionError.cannotCreateReader(error.localizedDescription))
            }
            
            // Video reader output — decompress to raw pixels
            let videoReaderSettings: [String: Any] = [
                kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange
            ]
            let videoReaderOutput = AVAssetReaderTrackOutput(track: videoTrack, outputSettings: videoReaderSettings)
            videoReaderOutput.alwaysCopiesSampleData = false // Memory optimization
            
            guard reader.canAdd(videoReaderOutput) else {
                return .failure(CompressionError.cannotCreateReader("Cannot add video output to reader"))
            }
            reader.add(videoReaderOutput)
            
            // Audio reader output — decompress to PCM
            var audioReaderOutput: AVAssetReaderTrackOutput?
            if hasAudio, let audioTrack = audioTracks.first {
                let audioSettings: [String: Any] = [
                    AVFormatIDKey: kAudioFormatLinearPCM,
                    AVLinearPCMBitDepthKey: 16,
                    AVLinearPCMIsFloatKey: false,
                    AVLinearPCMIsBigEndianKey: false,
                    AVLinearPCMIsNonInterleaved: false
                ]
                let output = AVAssetReaderTrackOutput(track: audioTrack, outputSettings: audioSettings)
                output.alwaysCopiesSampleData = false
                if reader.canAdd(output) {
                    reader.add(output)
                    audioReaderOutput = output
                }
            }
            
            // === SET UP WRITER ===
            let writer: AVAssetWriter
            do {
                writer = try AVAssetWriter(outputURL: outputURL, fileType: .mp4)
            } catch {
                return .failure(CompressionError.cannotCreateWriter(error.localizedDescription))
            }
            
            // Video writer input
            var videoCompressionProperties: [String: Any] = [
                AVVideoAverageBitRateKey: config.videoBitrate,
                AVVideoMaxKeyFrameIntervalKey: config.maxKeyFrameInterval,
                AVVideoAllowFrameReorderingKey: true
            ]
            // Set profile level based on codec
            if config.videoCodec == .h264 {
                videoCompressionProperties[AVVideoProfileLevelKey] = AVVideoProfileLevelH264HighAutoLevel
            } else {
                videoCompressionProperties[AVVideoProfileLevelKey] = kVTProfileLevel_HEVC_Main_AutoLevel as String
            }
            
            // For HEVC, add expected frame rate for better encoding decisions
            if config.videoCodec == .hevc {
                videoCompressionProperties[AVVideoExpectedSourceFrameRateKey] = nominalFrameRate > 0 ? nominalFrameRate : 30.0
            }
            
            let videoWriterSettings: [String: Any] = [
                AVVideoCodecKey: config.videoCodec,
                AVVideoWidthKey: finalWidth,
                AVVideoHeightKey: finalHeight,
                AVVideoCompressionPropertiesKey: videoCompressionProperties
            ]
            
            let videoWriterInput = AVAssetWriterInput(mediaType: .video, outputSettings: videoWriterSettings)
            videoWriterInput.expectsMediaDataInRealTime = false
            videoWriterInput.transform = preferredTransform
            
            guard writer.canAdd(videoWriterInput) else {
                return .failure(CompressionError.cannotCreateWriter("Cannot add video input to writer"))
            }
            writer.add(videoWriterInput)
            
            // Audio writer input
            var audioWriterInput: AVAssetWriterInput?
            if audioReaderOutput != nil {
                let audioOutputSettings: [String: Any] = [
                    AVFormatIDKey: config.audioCodec,
                    AVNumberOfChannelsKey: 2,
                    AVSampleRateKey: 44100,
                    AVEncoderBitRateKey: config.audioBitrate
                ]
                let audioInput = AVAssetWriterInput(mediaType: .audio, outputSettings: audioOutputSettings)
                audioInput.expectsMediaDataInRealTime = false
                if writer.canAdd(audioInput) {
                    writer.add(audioInput)
                    audioWriterInput = audioInput
                }
            }
            
            // === START PROCESSING ===
            guard reader.startReading() else {
                let errorMsg = reader.error?.localizedDescription ?? "Unknown reader error"
                print("[AVAssetWriterCompressor] Reader failed to start: \(errorMsg)")
                return .failure(CompressionError.readerFailed(errorMsg))
            }
            
            guard writer.startWriting() else {
                let errorMsg = writer.error?.localizedDescription ?? "Unknown writer error"
                print("[AVAssetWriterCompressor] Writer failed to start: \(errorMsg)")
                return .failure(CompressionError.writerFailed(errorMsg))
            }
            
            writer.startSession(atSourceTime: .zero)
            
            // Process video and audio in parallel using dispatch groups
            // Mark non-Sendable AV types for capture in closure-based APIs.
            // These are used only within the dispatch queues below and are not
            // accessed concurrently from different isolation domains.
            nonisolated(unsafe) let unsafeWriter = writer
            nonisolated(unsafe) let unsafeReader = reader
            nonisolated(unsafe) let unsafeVideoWriterInput = videoWriterInput
            nonisolated(unsafe) let unsafeVideoReaderOutput = videoReaderOutput
            nonisolated(unsafe) let unsafeAudioWriterInput = audioWriterInput
            nonisolated(unsafe) let unsafeAudioReaderOutput = audioReaderOutput
            
            let result = await withCheckedContinuation { (continuation: CheckedContinuation<Result<URL, Error>, Never>) in
                let processingQueue = DispatchQueue(label: "com.compressall.videoCompression", qos: .userInitiated)
                let audioQueue = DispatchQueue(label: "com.compressall.audioCompression", qos: .userInitiated)
                
                var videoFinished = false
                var audioFinished = unsafeAudioWriterInput == nil // Already finished if no audio
                let finishLock = NSLock()
                var hasResumed = false
                
                func checkCompletion() {
                    finishLock.lock()
                    let bothDone = videoFinished && audioFinished
                    let shouldResume = bothDone && !hasResumed
                    if shouldResume { hasResumed = true }
                    finishLock.unlock()
                    
                    if shouldResume {
                        unsafeWriter.finishWriting {
                            if unsafeWriter.status == .completed {
                                print("[AVAssetWriterCompressor] Compression completed successfully")
                                continuation.resume(returning: .success(outputURL))
                            } else {
                                let errorMsg = unsafeWriter.error?.localizedDescription ?? "Unknown writer error"
                                print("[AVAssetWriterCompressor] Writer finish failed: \(errorMsg)")
                                continuation.resume(returning: .failure(CompressionError.writerFailed(errorMsg)))
                            }
                        }
                    }
                }
                
                // Process video frames
                unsafeVideoWriterInput.requestMediaDataWhenReady(on: processingQueue) {
                    while unsafeVideoWriterInput.isReadyForMoreMediaData {
                        // Check cancellation
                        if Task.isCancelled {
                            unsafeReader.cancelReading()
                            unsafeVideoWriterInput.markAsFinished()
                            finishLock.lock()
                            videoFinished = true
                            if !hasResumed {
                                hasResumed = true
                                finishLock.unlock()
                                unsafeWriter.cancelWriting()
                                continuation.resume(returning: .failure(CompressionError.cancelled))
                            } else {
                                finishLock.unlock()
                            }
                            return
                        }
                        
                        if let sampleBuffer = unsafeVideoReaderOutput.copyNextSampleBuffer() {
                            // Report progress based on presentation timestamp
                            let pts = CMSampleBufferGetPresentationTimeStamp(sampleBuffer)
                            let currentSeconds = CMTimeGetSeconds(pts)
                            if totalSeconds > 0 {
                                let progress = min(0.95, currentSeconds / totalSeconds)
                                Task { @MainActor in
                                    progressCallback(progress)
                                }
                            }
                            
                            unsafeVideoWriterInput.append(sampleBuffer)
                        } else {
                            // No more video samples
                            unsafeVideoWriterInput.markAsFinished()
                            finishLock.lock()
                            videoFinished = true
                            finishLock.unlock()
                            checkCompletion()
                            return
                        }
                    }
                }
                
                // Process audio samples
                if let unwrappedAudioInput = unsafeAudioWriterInput, let unwrappedAudioOutput = unsafeAudioReaderOutput {
                    nonisolated(unsafe) let safeAudioInput = unwrappedAudioInput
                    nonisolated(unsafe) let safeAudioOutput = unwrappedAudioOutput
                    safeAudioInput.requestMediaDataWhenReady(on: audioQueue) {
                        while safeAudioInput.isReadyForMoreMediaData {
                            if let sampleBuffer = safeAudioOutput.copyNextSampleBuffer() {
                                safeAudioInput.append(sampleBuffer)
                            } else {
                                safeAudioInput.markAsFinished()
                                finishLock.lock()
                                audioFinished = true
                                finishLock.unlock()
                                checkCompletion()
                                return
                            }
                        }
                    }
                }
            }
            
            // Report final progress
            await MainActor.run { progressCallback(1.0) }
            
            // Verify output file exists
            if case .success(let url) = result {
                guard FileManager.default.fileExists(atPath: url.path) else {
                    return .failure(CompressionError.outputFileMissing)
                }
                let attrs = try? FileManager.default.attributesOfItem(atPath: url.path)
                let fileSize = attrs?[.size] as? UInt64 ?? 0
                print("[AVAssetWriterCompressor] Output file size: \(fileSize) bytes")
            }
            
            return result
            
        } catch {
            print("[AVAssetWriterCompressor] Unexpected error: \(error.localizedDescription)")
            try? FileManager.default.removeItem(at: outputURL)
            return .failure(error)
        }
    }
}
