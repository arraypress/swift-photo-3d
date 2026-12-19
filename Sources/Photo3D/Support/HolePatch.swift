//
//  HolePatch.swift
//  Photo3D
//
//  Created by David Sherlock on 2026.
//

/// Finds the edges of a surface, and sews them shut.
enum HolePatch {

    /// Each hole as a ring of corners, in the direction a patch needs.
    static func loops(of mesh: TriangleMesh) -> [[UInt32]] {
        var edges = Set<UInt64>()
        for t in stride(from: 0, to: mesh.indices.count, by: 3) {
            for k in 0..<3 { edges.insert(UInt64(mesh.indices[t + k]) << 32 | UInt64(mesh.indices[t + (k + 1) % 3])) }
        }
        // An edge nobody runs back along is open; the patch runs back along it.
        var next: [UInt32: [UInt32]] = [:]
        for edge in edges.sorted() {
            let a = UInt32(edge >> 32), b = UInt32(truncatingIfNeeded: edge)
            if !edges.contains(UInt64(b) << 32 | UInt64(a)) { next[b, default: []].append(a) }
        }
        var found: [[UInt32]] = []
        for start in next.keys.sorted() {
            while next[start]?.isEmpty == false {
                var ring = [start], seen = [start: 0], at = start
                while let to = next[at]?.popLast() {
                    if let first = seen[to] {
                        // Where a ring pinches, each half is its own hole.
                        if ring.count - first >= 3 { found.append(Array(ring[first...])) }
                        for corner in ring[(first + 1)...] { seen[corner] = nil }
                        ring.removeSubrange((first + 1)...)
                    } else {
                        seen[to] = ring.count
                        ring.append(to)
                    }
                    at = to
                }
            }
        }
        return found
    }

    /// Fills a ring by cutting off corners, the best-shaped first.
    static func close(_ ring: [UInt32], in mesh: inout TriangleMesh) {
        var normal = SIMD3<Float>.zero
        for k in ring.indices {
            normal += MeshMath.cross(mesh.positions[Int(ring[k])], mesh.positions[Int(ring[(k + 1) % ring.count])])
        }
        normal = MeshMath.unit(normal)
        let u = MeshMath.unit(MeshMath.cross(abs(normal.x) < 0.9 ? SIMD3(1, 0, 0) : SIMD3(0, 1, 0), normal)), v = MeshMath.cross(normal, u)
        var rest = ring.map { index in
            let p = mesh.positions[Int(index)]
            return (index: index, at: SIMD2((p * u).sum(), (p * v).sum()))
        }
        func turn(_ a: SIMD2<Float>, _ b: SIMD2<Float>, _ c: SIMD2<Float>) -> Float {
            (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x)
        }
        while rest.count > 3 {
            var best = (score: -Float.infinity, at: 0)
            for k in rest.indices {
                let a = rest[(k + rest.count - 1) % rest.count].at, b = rest[k].at, c = rest[(k + 1) % rest.count].at
                let area = turn(a, b, c), step = c - a
                // Round triangles first; folded ones only when nothing else is left.
                var score = area / max(1e-20, (step * step).sum())
                if score <= best.score { continue }
                if area > 0, rest.contains(where: { $0.at != a && $0.at != b && $0.at != c
                    && turn(a, b, $0.at) >= 0 && turn(b, c, $0.at) >= 0 && turn(c, a, $0.at) >= 0 }) { score = -1e6 + min(score, 1) }
                if score > best.score { best = (score, k) }
            }
            let k = best.at
            mesh.indices += [rest[(k + rest.count - 1) % rest.count].index, rest[k].index, rest[(k + 1) % rest.count].index]
            rest.remove(at: k)
        }
        mesh.indices += rest.map(\.index)
    }
}
