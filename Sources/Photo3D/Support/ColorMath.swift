//
//  ColorMath.swift
//  Photo3D
//
//  Created by David Sherlock on 2026.
//

import Foundation

/// sRGB to linear light and back.
enum ColorMath {
    static func linear(_ value: Double) -> Double {
        value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
    }

    static func linear(_ color: SIMD3<Double>) -> SIMD3<Double> {
        SIMD3(linear(color.x), linear(color.y), linear(color.z))
    }

    static func encoded(_ value: Double) -> Double {
        value <= 0.0031308 ? value * 12.92 : 1.055 * pow(value, 1 / 2.4) - 0.055
    }
}
