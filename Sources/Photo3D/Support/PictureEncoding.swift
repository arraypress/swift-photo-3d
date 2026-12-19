//
//  PictureEncoding.swift
//  Photo3D
//
//  Created by David Sherlock on 2026.
//

import CoreGraphics
import Foundation
import ImageIO

/// Pixels as JPEG data, for textures.
enum PictureEncoding {

    static func jpeg(_ image: PixelImage, quality: Double = 0.92) throws(Photo3DError) -> Data {
        guard let provider = CGDataProvider(data: Data(image.rgba) as CFData),
              let space = CGColorSpace(name: CGColorSpace.sRGB),
              let picture = CGImage(width: image.width, height: image.height, bitsPerComponent: 8, bitsPerPixel: 32,
                                    bytesPerRow: image.width * 4, space: space,
                                    bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
                                    provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent) else {
            throw .unwritable("a texture")
        }
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data, "public.jpeg" as CFString, 1, nil) else { throw .unwritable("a texture") }
        CGImageDestinationAddImage(destination, picture, [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { throw .unwritable("a texture") }
        return data as Data
    }
}
