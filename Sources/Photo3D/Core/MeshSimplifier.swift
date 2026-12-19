//
//  MeshSimplifier.swift
//  Photo3D
//
//  Created by David Sherlock on 2026.
//

import Foundation

/// Makes the same shape out of fewer triangles.
///
/// Edges whose loss changes the surface least go first (Garland and
/// Heckbert's quadric error), a batch at a time.
public enum MeshSimplifier {

    /// - Parameters:
    ///   - mesh: The shape.
    ///   - triangles: How many to aim for. A shape with fewer is returned as it is.
    public static func simplify(_ mesh: TriangleMesh, to triangles: Int) -> TriangleMesh {
        guard mesh.triangleCount > triangles else { return mesh }
        var state = SimplifierState(mesh)
        while state.triangleCount > triangles {
            let before = state.triangleCount
            state.pass(target: triangles)
            // Nothing left that can go without folding the surface.
            if before - state.triangleCount < max(1, before / 500) { break }
        }
        return state.mesh
    }
}
