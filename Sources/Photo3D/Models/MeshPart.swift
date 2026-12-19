//
//  MeshPart.swift
//  Photo3D
//
//  Created by David Sherlock on 2026.
//

/// One surface of a model: triangles, and how they look.
///
/// Metres, Y up, the photographed side facing +Z.
public struct MeshPart: Sendable, Equatable {
    public var name: String
    public var positions: [SIMD3<Float>]
    public var normals: [SIMD3<Float>]
    /// Texture coordinates, from the picture's top left.
    public var uvs: [SIMD2<Float>]
    /// Three per triangle, anticlockwise from outside.
    public var indices: [UInt32]
    public var material: Material

    public init(name: String, positions: [SIMD3<Float>] = [], normals: [SIMD3<Float>] = [],
                uvs: [SIMD2<Float>] = [], indices: [UInt32] = [], material: Material = Material()) {
        self.name = name
        self.positions = positions
        self.normals = normals
        self.uvs = uvs
        self.indices = indices
        self.material = material
    }
}
