import Foundation

extension FileManager {
    /// Returns the directory URL for the temporary 'CompressAll' folder
    var compressAllTempDirectory: URL {
        let tempDirectory = temporaryDirectory
        let compressAllDirectory = tempDirectory.appendingPathComponent("CompressAll", isDirectory: true)
        
        // Create directory if it doesn't exist
        if !fileExists(atPath: compressAllDirectory.path) {
            do {
                try createDirectory(at: compressAllDirectory, withIntermediateDirectories: true)
            } catch {
                print("Error creating CompressAll temp directory: \(error)")
            }
        }
        
        return compressAllDirectory
    }
    
    /// Clears the temporary 'CompressAll' folder
    func clearCompressAllTempDirectory() {
        let compressAllDirectory = compressAllTempDirectory
        
        do {
            let contents = try contentsOfDirectory(at: compressAllDirectory, includingPropertiesForKeys: nil)
            for file in contents {
                try removeItem(at: file)
            }
        } catch {
            print("Error clearing CompressAll temp directory: \(error)")
        }
    }
    
    /// Generates a unique temporary file URL for storing a compressed media item
    /// - Parameters:
    ///   - originalName: The original file name
    ///   - isVideo: Whether this is a video file
    /// - Returns: A unique file URL in the temporary directory
    func uniqueTempFileURL(
        originalName: String,
        isVideo: Bool
    ) -> URL {
        let fileExtension = isVideo ? "mp4" : "jpg"
        let baseName = originalName
            .components(separatedBy: ".")
            .dropLast()
            .joined(separator: ".")
        let uniqueFilename = "\(baseName)_compressed_\(UUID().uuidString).\(fileExtension)"
        
        return compressAllTempDirectory.appendingPathComponent(uniqueFilename)
    }
    
    /// Returns the file size of a file at a given URL
    /// - Parameter url: The URL of the file
    /// - Returns: The file size in bytes, or nil if the file doesn't exist
    func fileSize(at url: URL) -> Int64? {
        do {
            let attributes = try attributesOfItem(atPath: url.path)
            if let size = attributes[.size] as? NSNumber {
                return size.int64Value
            }
            return nil
        } catch {
            print("Error getting file size: \(error)")
            return nil
        }
    }
    
    /// Gets a formatted string of the file size
    /// - Parameter url: The URL of the file
    /// - Returns: A human-readable file size string
    func formattedFileSize(at url: URL) -> String {
        guard let size = fileSize(at: url) else {
            return "Unknown"
        }
        
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useKB, .useMB, .useGB]
        formatter.countStyle = .file
        
        return formatter.string(fromByteCount: size)
    }
    
    /// Checks whether the device has enough storage space for a given size
    /// - Parameter requiredSize: The required size in bytes
    /// - Returns: True if there's enough space, false otherwise
    func hasEnoughFreeSpace(requiredSize: Int64) -> Bool {
        do {
            let url = NSURL(fileURLWithPath: NSHomeDirectory())
            let values = try url.resourceValues(forKeys: [.volumeAvailableCapacityKey])
            if let capacity = values[.volumeAvailableCapacityKey] as? NSNumber {
                return capacity.int64Value >= requiredSize
            }
            return false
        } catch {
            print("Error checking free space: \(error)")
            return false
        }
    }
    
    /// Returns the available free space on the device
    /// - Returns: Available space in bytes, or nil if it couldn't be determined
    func availableFreeSpace() -> Int64? {
        do {
            let url = NSURL(fileURLWithPath: NSHomeDirectory())
            let values = try url.resourceValues(forKeys: [.volumeAvailableCapacityKey])
            if let capacity = values[.volumeAvailableCapacityKey] as? NSNumber {
                return capacity.int64Value
            }
            return nil
        } catch {
            print("Error getting free space: \(error)")
            return nil
        }
    }
    
    /// Returns a formatted string of the available free space
    /// - Returns: A human-readable free space string
    func formattedAvailableFreeSpace() -> String {
        guard let freeSpace = availableFreeSpace() else {
            return "Unknown"
        }
        
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useKB, .useMB, .useGB]
        formatter.countStyle = .file
        
        return formatter.string(fromByteCount: freeSpace)
    }
}