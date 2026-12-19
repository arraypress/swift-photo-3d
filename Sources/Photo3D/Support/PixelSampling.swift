//
//  PixelSampling.swift
//  Photo3D
//
//  Created by David Sherlock on 2026.
//

import Foundation

/// Reads a picture between its pixels, and turns it upright.
enum PixelSampling {

    /// The colour (sRGB, 0…1) and alpha at a place, pixel middles at .5.
    /// Colours are weighed by alpha, so a clear pixel's do not bleed in.
    static func color(_ image: PixelImage, x: Double, y: Double) -> (color: SIMD3<Double>, alpha: Double) {
        let px = x - 0.5, py = y - 0.5
        let x0 = Int(px.rounded(.down)), y0 = Int(py.rounded(.down))
        let fx = px - Double(x0), fy = py - Double(y0)
        var color = SIMD3<Double>.zero, alpha = 0.0
        for (dx, dy, share) in [(0, 0, (1 - fx) * (1 - fy)), (1, 0, fx * (1 - fy)), (0, 1, (1 - fx) * fy), (1, 1, fx * fy)] {
            let cx = x0 + dx, cy = y0 + dy
            guard share > 0, cx >= 0, cy >= 0, cx < image.width, cy < image.height else { continue }
            let n = (cy * image.width + cx) * 4
            let a = Double(image.rgba[n + 3]) / 255 * share
            color += SIMD3(Double(image.rgba[n]), Double(image.rgba[n + 1]), Double(image.rgba[n + 2])) / 255 * a
            alpha += a
        }
        return (alpha > 0 ? color / alpha : .zero, alpha)
    }

    /// The picture turned by `angle` radians about its middle, on a canvas
    /// that holds all of it, so an axis leaning right by `angle` stands up.
    static func upright(_ image: PixelImage, by angle: Double) -> PixelImage {
        let w = Double(image.width), h = Double(image.height), s = sin(angle), c = cos(angle)
        let width = Int((w * abs(c) + h * abs(s)).rounded(.up)), height = Int((h * abs(c) + w * abs(s)).rounded(.up))
        var out = [UInt8](repeating: 0, count: width * height * 4)
        for y in 0..<height {
            let dy = Double(y) + 0.5 - Double(height) / 2
            for x in 0..<width {
                let dx = Double(x) + 0.5 - Double(width) / 2
                let (color, alpha) = color(image, x: w / 2 + dx * c + dy * s, y: h / 2 - dx * s + dy * c)
                guard alpha > 0 else { continue }
                let n = (y * width + x) * 4
                for k in 0..<3 { out[n + k] = UInt8((color[k] * 255).rounded()) }
                out[n + 3] = UInt8((min(1, alpha) * 255).rounded())
            }
        }
        return PixelImage(width: width, height: height, rgba: out)
    }
}
