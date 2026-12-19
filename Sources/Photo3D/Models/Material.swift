//
//  Material.swift
//  Photo3D
//
//  Created by David Sherlock on 2026.
//

import Foundation

/// How one part of a model looks.
public struct Material: Sendable, Equatable {
    /// The colour where there is no texture: sRGB, 0…1.
    public var color: SIMD3<Double>
    /// A JPEG or PNG wrapped over the part.
    public var texture: Data?
    /// 0 mirror-smooth … 1 matt.
    public var roughness: Double
    /// 0 not metal … 1 metal.
    public var metallic: Double

    public init(color: SIMD3<Double> = .one, texture: Data? = nil, roughness: Double = 0.8, metallic: Double = 0) {
        self.color = color
        self.texture = texture
        self.roughness = roughness
        self.metallic = metallic
    }
}
