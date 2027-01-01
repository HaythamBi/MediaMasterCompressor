import Foundation
import Photos

/// Handles saving compressed media and managing temporary files
final class MediaSaver {
    static let shared = MediaSaver()
    
    private let photoLibraryService = PhotoLibraryService.shared
    
    private init() {}
    
    /// Save compressed image data to photo library
    func saveImage(data: Data, originalAsset: PHAsset) async throws {
        try await photoLibraryService.saveCompressedImage(imageData: data, originalAsset: originalAsset)
    }
    
    /// Save compressed video to photo library
    func saveVideo(at url: URL, originalAsset: PHAsset) async throws {
        try await photoLibraryService.saveCompressedVideo(videoURL: url, originalAsset: originalAsset)
    }
    
    /// Delete original assets from photo library
    func deleteOriginals(_ assets: [PHAsset]) async throws {
        try await photoLibraryService.deleteAssetsAsync(assets: assets)
    }
    
    /// Create a temporary URL for compressed video output
    func createTemporaryVideoURL() -> URL {
        let tempDir = FileManager.default.temporaryDirectory
        let fileName = "compressed_video_\(UUID().uuidString).mp4"
        return tempDir.appendingPathComponent(fileName)
    }
    
    /// Clean up a temporary file
    func cleanup(url: URL) {
        try? FileManager.default.removeItem(at: url)
    }
    
    /// Clean up all leftover temporary compression files
    func cleanupAllTemporaryFiles() {
        let tempDir = FileManager.default.temporaryDirectory
        do {
            let tempFiles = try FileManager.default.contentsOfDirectory(at: tempDir, includingPropertiesForKeys: nil)
            for file in tempFiles where file.lastPathComponent.hasPrefix("compressed_video_") {
                try? FileManager.default.removeItem(at: file)
                print("[MediaSaver] Removed leftover temp file: \(file.lastPathComponent)")
            }
        } catch {
            print("[MediaSaver] Error cleaning temp directory: \(error.localizedDescription)")
        }
    }
    
    /// Get file size at a URL
    func fileSize(at url: URL) throws -> Int64 {
        let attributes = try FileManager.default.attributesOfItem(atPath: url.path)
        return Int64(attributes[.size] as? UInt64 ?? 0)
    }
}
