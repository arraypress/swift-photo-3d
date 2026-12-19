//
//  PixelImage+Color.swift
//  Photo3D
//
//  Created by David Sherlock on 2026.
//

/// Reading a picture between its pixels.
extension PixelImage {
    /// The colour (sRGB, 0…1) and alpha at a place, pixel middles at .5.
    /// Clear pixels' colours do not bleed in.
    public func color(x: Double, y: Double) -> (color: SIMD3<Double>, alpha: Double) { PixelSampling.color(self, x: x, y: y) }
}
