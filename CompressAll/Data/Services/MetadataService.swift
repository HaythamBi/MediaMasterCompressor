import Foundation
import UIKit
import ImageIO
import AVFoundation
import Photos

/// Service for handling metadata extraction and application
class MetadataService {
    /// Shared instance for singleton access
    static let shared = MetadataService()
    
    /// Private initializer for singleton
    private init() {}
    
    /// Extract metadata from image data
    /// - Parameter imageData: The image data to extract metadata from
    /// - Returns: Dictionary containing metadata
    func extractMetadata(from imageData: Data) -> [String: Any]? {
        // Create an image source from the data
        guard let source = CGImageSourceCreateWithData(imageData as CFData, nil) else {
            return nil
        }
        
        // Extract all metadata
        guard let metadata = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [String: Any] else {
            return nil
        }
        
        return metadata
    }
    
    /// Apply metadata to an image file
    /// - Parameters:
    ///   - metadata: Dictionary containing metadata
    ///   - fileURL: URL to the image file
    /// - Throws: Error if applying metadata fails
    func applyMetadata(_ metadata: [String: Any], to fileURL: URL) throws {
        // Create an image source from the file
        guard let source = CGImageSourceCreateWithURL(fileURL as CFURL, nil) else {
            throw NSError(
                domain: "MetadataService",
                code: 300,
                userInfo: [NSLocalizedDescriptionKey: "Failed to create image source from URL"]
            )
        }
        
        // Create a destination with the source
        guard let destination = CGImageDestinationCreateWithURL(
            fileURL as CFURL,
            CGImageSourceGetType(source)!,
            1,
            nil
        ) else {
            throw NSError(
                domain: "MetadataService",
                code: 301,
                userInfo: [NSLocalizedDescriptionKey: "Failed to create image destination"]
            )
        }
        
        // Get the image from the source
        guard let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
            throw NSError(
                domain: "MetadataService",
                code: 302,
                userInfo: [NSLocalizedDescriptionKey: "Failed to get image from source"]
            )
        }
        
        // Add the image to the destination with metadata
        CGImageDestinationAddImage(destination, image, metadata as CFDictionary)
        
        // Finalize the destination
        if !CGImageDestinationFinalize(destination) {
            throw NSError(
                domain: "MetadataService",
                code: 303,
                userInfo: [NSLocalizedDescriptionKey: "Failed to write metadata to file"]
            )
        }
    }
    
    /// Extract metadata from a video asset
    /// - Parameter asset: The AVAsset to extract metadata from
    /// - Returns: Array of AVMetadataItem
    func extractVideoMetadata(from asset: AVAsset) -> [AVMetadataItem] {
        // Get all metadata
        var metadataItems: [AVMetadataItem] = []
        
        // Common metadata (title, description, etc.)
        metadataItems.append(contentsOf: asset.metadata)
        
        // Format-specific metadata
        for format in asset.availableMetadataFormats {
            metadataItems.append(contentsOf: asset.metadata(forFormat: format))
        }
        
        return metadataItems
    }
    
    /// Extract creation date from asset
    /// - Parameter asset: The PHAsset to extract date from
    /// - Returns: Creation date if available
    func extractCreationDate(from asset: PHAsset) -> Date? {
        return asset.creationDate
    }
    
    /// Extract location from asset
    /// - Parameter asset: The PHAsset to extract location from
    /// - Returns: Location if available
    func extractLocation(from asset: PHAsset) -> CLLocation? {
        return asset.location
    }
    
    /// Create a dictionary of formatted metadata
    /// - Parameter metadata: Raw metadata dictionary
    /// - Returns: Formatted metadata for display
    func formatMetadataForDisplay(_ metadata: [String: Any]) -> [String: String] {
        var formattedMetadata: [String: String] = [:]
        
        // Extract and format common metadata properties
        if let tiffDict = metadata[kCGImagePropertyTIFFDictionary as String] as? [String: Any] {
            if let make = tiffDict[kCGImagePropertyTIFFMake as String] as? String {
                formattedMetadata["Camera Make"] = make
            }
            if let model = tiffDict[kCGImagePropertyTIFFModel as String] as? String {
                formattedMetadata["Camera Model"] = model
            }
            if let dateTime = tiffDict[kCGImagePropertyTIFFDateTime as String] as? String {
                formattedMetadata["Date/Time"] = dateTime
            }
        }
        
        // Extract and format EXIF metadata
        if let exifDict = metadata[kCGImagePropertyExifDictionary as String] as? [String: Any] {
            if let exposureTime = exifDict[kCGImagePropertyExifExposureTime as String] as? Double {
                formattedMetadata["Exposure Time"] = "\(exposureTime) sec"
            }
            if let fNumber = exifDict[kCGImagePropertyExifFNumber as String] as? Double {
                formattedMetadata["F-Number"] = "f/\(fNumber)"
            }
            if let iso = exifDict[kCGImagePropertyExifISOSpeedRatings as String] as? [Int], let isoValue = iso.first {
                formattedMetadata["ISO"] = "\(isoValue)"
            }
            if let focalLength = exifDict[kCGImagePropertyExifFocalLength as String] as? Double {
                formattedMetadata["Focal Length"] = "\(focalLength) mm"
            }
        }
        
        // Extract and format GPS metadata
        if let gpsDict = metadata[kCGImagePropertyGPSDictionary as String] as? [String: Any] {
            var latitudeStr = ""
            var longitudeStr = ""
            
            if let latitude = gpsDict[kCGImagePropertyGPSLatitude as String] as? Double,
               let latitudeRef = gpsDict[kCGImagePropertyGPSLatitudeRef as String] as? String {
                let direction = latitudeRef == "N" ? "N" : "S"
                latitudeStr = String(format: "%.6f° %@", latitude, direction)
            }
            
            if let longitude = gpsDict[kCGImagePropertyGPSLongitude as String] as? Double,
               let longitudeRef = gpsDict[kCGImagePropertyGPSLongitudeRef as String] as? String {
                let direction = longitudeRef == "E" ? "E" : "W"
                longitudeStr = String(format: "%.6f° %@", longitude, direction)
            }
            
            if !latitudeStr.isEmpty && !longitudeStr.isEmpty {
                formattedMetadata["GPS Coordinates"] = "\(latitudeStr), \(longitudeStr)"
            }
            
            if let altitude = gpsDict[kCGImagePropertyGPSAltitude as String] as? Double {
                formattedMetadata["Altitude"] = String(format: "%.1f m", altitude)
            }
        }
        
        // Image dimensions
        if let width = metadata[kCGImagePropertyPixelWidth as String] as? Int,
           let height = metadata[kCGImagePropertyPixelHeight as String] as? Int {
            formattedMetadata["Dimensions"] = "\(width) × \(height)"
        }
        
        // Color model
        if let colorModel = metadata[kCGImagePropertyColorModel as String] as? String {
            formattedMetadata["Color Model"] = colorModel
        }
        
        return formattedMetadata
    }
}