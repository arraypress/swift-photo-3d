//
//  MeshCleaner.swift
//  Photo3D
//
//  Created by David Sherlock on 2026.
//

/// Tidies a shape that came from a model or a scanner.
public enum MeshCleaner {

    /// Drops loose crumbs: every separate piece with less than `share` of
    /// the biggest piece's surface.
    public static func withoutCrumbs(_ mesh: TriangleMesh, share: Float = 0.02) -> TriangleMesh {
        var parent = Array(0..<mesh.positions.count)
        func root(_ n: Int) -> Int {
            var n = n
            while parent[n] != n {
                parent[n] = parent[parent[n]]
                n = parent[n]
            }
            return n
        }
        for t in stride(from: 0, to: mesh.indices.count, by: 3) {
            let a = root(Int(mesh.indices[t]))
            for k in 1...2 { parent[root(Int(mesh.indices[t + k]))] = a }
        }
        var areas: [Int: Float] = [:]
        for t in 0..<mesh.triangleCount {
            let cross = MeshMath.cross(mesh, triangle: t)
            areas[root(Int(mesh.indices[t * 3])), default: 0] += (cross * cross).sum().squareRoot()
        }
        let least = (areas.values.max() ?? 0) * share
        let kept = (0..<mesh.triangleCount).filter { areas[root(Int(mesh.indices[$0 * 3]))]! >= least }
        return MeshMath.compacted(TriangleMesh(positions: mesh.positions, indices: kept.flatMap { mesh.indices[$0 * 3..<$0 * 3 + 3] }))
    }

    /// Closes every hole with a flat-as-possible patch.
    public static func withHolesClosed(_ mesh: TriangleMesh) -> TriangleMesh {
        var out = mesh
        for loop in HolePatch.loops(of: mesh) { HolePatch.close(loop, in: &out) }
        return out
    }

    /// Slices off everything further than `distance` along `direction`. The
    /// cut is left open; ``withHolesClosed(_:)`` caps it.
    public static func cut(_ mesh: TriangleMesh, beyond distance: Float, along direction: SIMD3<Float>) -> TriangleMesh {
        MeshSlice.keep(mesh, below: distance, along: MeshMath.unit(direction))
    }

    /// Irons out triangles that lie folded back over their neighbours, which
    /// show as dark slits: their corners are drawn to the middle of those around.
    public static func withoutFolds(_ mesh: TriangleMesh) -> TriangleMesh { FoldIroning.ironed(mesh) }

    /// Fills tunnels narrower than `width` that go right through a wall: the
    /// specks of daylight a thin wall gets when a model is only just fine
    /// enough to hold it. Thin strands and wide openings are left alone.
    public static func withoutPinholes(_ mesh: TriangleMesh, narrowerThan width: Float) -> TriangleMesh {
        var mesh = mesh
        for _ in 0..<6 {
            let rings = PinholeSearch(mesh, width: width).rings()
            if rings.isEmpty { break }
            // With the tunnel's wall gone, each side of it is a hole of its own.
            let corners = Set(rings.joined())
            let kept = (0..<mesh.triangleCount).filter { t in !(0..<3).contains { corners.contains(mesh.indices[t * 3 + $0]) } }
            mesh = withHolesClosed(TriangleMesh(positions: mesh.positions, indices: kept.flatMap { mesh.indices[$0 * 3..<$0 * 3 + 3] }))
        }
        return MeshMath.compacted(mesh)
    }
}
