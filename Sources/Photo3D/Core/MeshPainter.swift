//
//  MeshPainter.swift
//  Photo3D
//
//  Created by David Sherlock on 2026.
//

import Foundation

/// Gives a bare shape a texture.
public enum MeshPainter {

    /// Unwraps a shape onto a square picture and paints it.
    ///
    /// - Parameters:
    ///   - mesh: The shape. Under 200,000 triangles is sensible.
    ///   - name: The part's name.
    ///   - size: The texture's width and height, in pixels.
    ///   - roughness: 0 mirror-smooth … 1 matt.
    ///   - colors: The colour (sRGB, 0…1) at each of a list of places on the
    ///     surface, given with which way the surface faces there.
    public static func paint(_ mesh: TriangleMesh, name: String, size: Int = 2048, roughness: Double = 0.8,
                             colors: ([SIMD3<Float>], [SIMD3<Float>]) throws -> [SIMD3<Float>]) throws -> MeshPart {
        guard !mesh.indices.isEmpty else { return MeshPart(name: name) }
        let normals = MeshMath.normals(mesh), sheet = ChartSheet(mesh, normals: normals, size: size)
        let painted = try sheet.picture(mesh, normals: normals, colors: colors)
        return MeshPart(name: name, positions: sheet.corners.map { mesh.positions[Int($0)] }, normals: sheet.corners.map { normals[Int($0)] },
                        uvs: sheet.uvs, indices: sheet.indices,
                        material: Material(texture: try PictureEncoding.jpeg(painted), roughness: roughness))
    }
}
