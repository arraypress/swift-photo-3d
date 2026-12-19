//
//  PhotoReader.swift
//  Photo3D
//
//  Created by David Sherlock on 2026.
//

import CoreGraphics
import Foundation
import ImageIO

/// Reads photos into plain pixels.
public enum PhotoReader {

    /// A photo, upright, in sRGB, no side longer than `limit`.
    ///
    /// - Throws: ``Photo3DError/unreadable(_:)``.
    public static func read(_ url: URL, limit: Int = 4096) throws(Photo3DError) -> Photo {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                  kCGImageSourceCreateThumbnailFromImageAlways: true,
                  kCGImageSourceCreateThumbnailWithTransform: true,
                  kCGImageSourceThumbnailMaxPixelSize: limit,
              ] as CFDictionary) else { throw .unreadable(url.lastPathComponent) }
        let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
        let exif = properties?[kCGImagePropertyExifDictionary] as? [CFString: Any]
        let focal = (exif?[kCGImagePropertyExifFocalLenIn35mmFilm] as? NSNumber)?.doubleValue
        return Photo(image: try pixels(of: image), focalLength35mm: focal.flatMap { $0 > 0 ? $0 : nil })
    }

    /// A picture's pixels: 8-bit sRGB with straight alpha.
    public static func pixels(of image: CGImage) throws(Photo3DError) -> PixelImage {
        let width = image.width, height = image.height
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        let drawn = bytes.withUnsafeMutableBytes { buffer -> Bool in
            guard let space = CGColorSpace(name: CGColorSpace.sRGB),
                  let context = CGContext(data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8,
                                          bytesPerRow: width * 4, space: space,
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { throw .unreadable("the picture's pixels") }
        for n in stride(from: 0, to: bytes.count, by: 4) where bytes[n + 3] != 0 && bytes[n + 3] != 255 {
            let alpha = Int(bytes[n + 3])
            for c in 0..<3 { bytes[n + c] = UInt8(min(255, (Int(bytes[n + c]) * 255 + alpha / 2) / alpha)) }
        }
        return PixelImage(width: width, height: height, rgba: bytes)
    }
}
