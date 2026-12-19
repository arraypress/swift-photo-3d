//
//  Model3D+Size.swift
//  Photo3D
//
//  Created by David Sherlock on 2026.
//

/// Sizes read off the parts.
extension Model3D {
    /// The model's triangle count.
    public var triangleCount: Int { parts.reduce(0) { $0 + $1.indices.count / 3 } }

    /// The model's corner-to-corner box, in metres.
    public var bounds: (min: SIMD3<Float>, max: SIMD3<Float>) { MeshBounds.of(parts.lazy.flatMap(\.positions)) }
}
