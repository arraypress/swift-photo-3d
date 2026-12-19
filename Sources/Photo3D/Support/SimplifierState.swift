//
//  SimplifierState.swift
//  Photo3D
//
//  Created by David Sherlock on 2026.
//

import Foundation

/// A mesh part-way through losing its edges.
struct SimplifierState {

    private var positions: [SIMD3<Double>]
    private var quadrics: [Quadric]
    private var triangles: [SIMD3<Int32>]

    var triangleCount: Int { triangles.count }

    var mesh: TriangleMesh {
        MeshMath.compacted(TriangleMesh(positions: positions.map { SIMD3<Float>($0) },
                                        indices: triangles.flatMap { [UInt32($0.x), UInt32($0.y), UInt32($0.z)] }))
    }

    init(_ mesh: TriangleMesh) {
        positions = mesh.positions.map { SIMD3<Double>($0) }
        triangles = (0..<mesh.triangleCount).compactMap { t in
            let t = SIMD3(Int32(mesh.indices[t * 3]), Int32(mesh.indices[t * 3 + 1]), Int32(mesh.indices[t * 3 + 2]))
            return t.x == t.y || t.y == t.z || t.z == t.x ? nil : t
        }
        quadrics = [Quadric](repeating: Quadric(), count: positions.count)
        for t in triangles {
            let out = Self.cross(positions[Int(t.x)], positions[Int(t.y)], positions[Int(t.z)]), length = (out * out).sum().squareRoot()
            guard length > 0 else { continue }
            let plane = Quadric(normal: out / length, through: positions[Int(t.x)], weight: length / 2)
            for k in 0..<3 { quadrics[Int(t[k])] += plane }
        }
        // Open edges are held in place by a wall standing on them.
        for edge in Self.edges(triangles) where edge.isOpen {
            let a = positions[edge.a], b = positions[edge.b], t = triangles[edge.triangle]
            let along = b - a, out = Self.cross(positions[Int(t.x)], positions[Int(t.y)], positions[Int(t.z)])
            let wall = Self.product(along, out), length = (wall * wall).sum().squareRoot()
            guard length > 0 else { continue }
            let plane = Quadric(normal: wall / length, through: a, weight: (along * along).sum() * 10)
            quadrics[edge.a] += plane
            quadrics[edge.b] += plane
        }
    }

    private struct Edge {
        let a: Int, b: Int, triangle: Int
        let isOpen: Bool
    }

    private struct Loss {
        let cost: Double
        let a: Int32, b: Int32
        let place: SIMD3<Double>
        let isOpen: Bool
    }

    private static func edges(_ triangles: [SIMD3<Int32>]) -> [Edge] {
        var all: [(key: UInt64, triangle: Int32)] = []
        all.reserveCapacity(triangles.count * 3)
        for (n, t) in triangles.enumerated() {
            for k in 0..<3 {
                let a = UInt64(t[k]), b = UInt64(t[(k + 1) % 3])
                all.append((min(a, b) << 32 | max(a, b), Int32(n)))
            }
        }
        all.sort { $0.key < $1.key }
        var out: [Edge] = []
        out.reserveCapacity(all.count / 2)
        var n = 0
        while n < all.count {
            var end = n + 1
            while end < all.count, all[end].key == all[n].key { end += 1 }
            out.append(Edge(a: Int(all[n].key >> 32), b: Int(all[n].key & 0xFFFF_FFFF), triangle: Int(all[n].triangle), isOpen: end - n == 1))
            n = end
        }
        return out
    }

    /// Takes out as many cheap edges as can go at once without touching
    /// each other, then tidies up.
    mutating func pass(target: Int) {
        let edges = Self.edges(triangles)
        var isOnEdge = [Bool](repeating: false, count: positions.count)
        for edge in edges where edge.isOpen {
            isOnEdge[edge.a] = true
            isOnEdge[edge.b] = true
        }
        var losses = edges.map { edge in loss(edge) }
        losses.sort { $0.cost < $1.cost }

        // Which triangles each corner has.
        var starts = [Int32](repeating: 0, count: positions.count + 1)
        for t in triangles { for k in 0..<3 { starts[Int(t[k]) + 1] += 1 } }
        for n in 1..<starts.count { starts[n] += starts[n - 1] }
        var fill = starts, around = [Int32](repeating: 0, count: triangles.count * 3)
        for (n, t) in triangles.enumerated() {
            for k in 0..<3 {
                around[Int(fill[Int(t[k])])] = Int32(n)
                fill[Int(t[k])] += 1
            }
        }

        var isTouched = [Bool](repeating: false, count: positions.count)
        var goesTo = (0..<Int32(positions.count)).map { $0 }
        var excess = triangles.count - target
        // Only the cheapest third: the rest are judged again once these are gone.
        for loss in losses.prefix(max(64, losses.count / 3)) {
            if excess <= 0 { break }
            let a = Int(loss.a), b = Int(loss.b)
            guard !isTouched[a], !isTouched[b], isOnEdge[a] == isOnEdge[b] || !loss.isOpen, !(isOnEdge[a] && isOnEdge[b] && !loss.isOpen) else { continue }
            let ringA = around[Int(starts[a])..<Int(starts[a + 1])], ringB = around[Int(starts[b])..<Int(starts[b + 1])]
            let near = Set(ringA.flatMap { n in (0..<3).map { triangles[Int(n)][$0] } }), far = Set(ringB.flatMap { n in (0..<3).map { triangles[Int(n)][$0] } })
            // More shared neighbours than the edge's own triangles would pinch the surface.
            guard near.intersection(far).count == (loss.isOpen ? 3 : 4) else { continue }
            // An edge of the surface stays where it is.
            let place = isOnEdge[a] == isOnEdge[b] ? loss.place : positions[isOnEdge[a] ? a : b]
            guard !folds(ringA, a, b, place), !folds(ringB, b, a, place) else { continue }
            positions[a] = place
            quadrics[a] += quadrics[b]
            goesTo[b] = Int32(a)
            for corner in near.union(far) { isTouched[Int(corner)] = true }
            excess -= loss.isOpen ? 1 : 2
        }
        triangles = triangles.compactMap { t in
            let t = SIMD3(goesTo[Int(t.x)], goesTo[Int(t.y)], goesTo[Int(t.z)])
            return t.x == t.y || t.y == t.z || t.z == t.x ? nil : t
        }
    }

    private func loss(_ edge: Edge) -> Loss {
        var sum = quadrics[edge.a]
        sum += quadrics[edge.b]
        let a = positions[edge.a], b = positions[edge.b], middle = (a + b) / 2, step = b - a, length = (step * step).sum()
        var place = middle, error = sum.error(at: middle)
        for other in [a, b] + (sum.best.map { [$0] } ?? []) {
            // A far-off best point means nearly parallel planes: not to be trusted.
            let away = other - middle, found = sum.error(at: other)
            if found < error, (away * away).sum() <= length { (place, error) = (other, found) }
        }
        // On flat ground every edge is free, so short ones go first.
        return Loss(cost: error / max(sum.weight, 1e-30) + length * 1e-4, a: Int32(edge.a), b: Int32(edge.b), place: place, isOpen: edge.isOpen)
    }

    /// Whether moving a corner would turn any of its triangles over.
    private func folds(_ ring: ArraySlice<Int32>, _ corner: Int, _ other: Int, _ place: SIMD3<Double>) -> Bool {
        for n in ring {
            let t = triangles[Int(n)]
            guard t.x != Int32(other), t.y != Int32(other), t.z != Int32(other) else { continue }
            let p = (0..<3).map { positions[Int(t[$0])] }, q = (0..<3).map { Int(t[$0]) == corner ? place : p[$0] }
            let before = Self.cross(p[0], p[1], p[2]), after = Self.cross(q[0], q[1], q[2])
            if (before * after).sum() <= 0.2 * ((before * before).sum() * (after * after).sum()).squareRoot() { return true }
        }
        return false
    }

    private static func product(_ u: SIMD3<Double>, _ v: SIMD3<Double>) -> SIMD3<Double> {
        SIMD3(u.y * v.z - u.z * v.y, u.z * v.x - u.x * v.z, u.x * v.y - u.y * v.x)
    }

    private static func cross(_ a: SIMD3<Double>, _ b: SIMD3<Double>, _ c: SIMD3<Double>) -> SIMD3<Double> { product(b - a, c - a) }
}
