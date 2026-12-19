//
//  TriangleMesh.swift
//  Photo3D
//
//  Created by David Sherlock on 2026.
//

/// A bare shape: corners, and the triangles between them.
public struct TriangleMesh: Sendable, Equatable {
    public var positions: [SIMD3<Float>]
    /// Three per triangle, anticlockwise from outside.
    public var indices: [UInt32]

    public init(positions: [SIMD3<Float>] = [], indices: [UInt32] = []) {
        self.positions = positions
        self.indices = indices
    }

    /// The number of triangles.
    public var triangleCount: Int { indices.count / 3 }

    /// The corner-to-corner box.
    public var bounds: (min: SIMD3<Float>, max: SIMD3<Float>) { MeshBounds.of(positions) }
}
