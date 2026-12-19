//
//  Shapes.swift
//  Photo3DTests
//
//  Created by David Sherlock on 2026.
//

import Foundation
@testable import Photo3D

/// Shapes whose every measurement is known.
enum Shapes {

    /// A grid bent round both ways: a sphere's or a hoop's.
    private static func grid(_ across: Int, _ down: Int, closesDown: Bool, at place: (Float, Float) -> SIMD3<Float>) -> TriangleMesh {
        var mesh = TriangleMesh()
        let rows = closesDown ? down : down + 1
        for j in 0..<rows { for i in 0..<across { mesh.positions.append(place(Float(i) / Float(across), Float(j) / Float(down))) } }
        for j in 0..<down {
            for i in 0..<across {
                let a = UInt32(j * across + i), b = UInt32(j * across + (i + 1) % across)
                let c = UInt32((j + 1) % rows * across + i), d = UInt32((j + 1) % rows * across + (i + 1) % across)
                mesh.indices += [a, c, b, b, c, d]
            }
        }
        return mesh
    }

    static func ball(radius: Float = 0.8, at centre: SIMD3<Float> = .zero, across: Int = 96) -> TriangleMesh {
        let down = across / 2
        var mesh = grid(across, down - 2, closesDown: false) { u, v in
            let turn = u * 2 * .pi, rise = Float.pi * (1 + v * Float(down - 2)) / Float(down)
            return centre + radius * SIMD3(sin(rise) * sin(turn), cos(rise), sin(rise) * cos(turn))
        }
        let top = UInt32(mesh.positions.count), last = UInt32((down - 2) * across)
        mesh.positions += [centre + SIMD3(0, radius, 0), centre - SIMD3(0, radius, 0)]
        for i in 0..<UInt32(across) {
            let next = (i + 1) % UInt32(across)
            mesh.indices += [top, i, next, top + 1, last + next, last + i]
        }
        return mesh
    }

    static func hoop(radius: Float, thickness: Float) -> TriangleMesh {
        grid(120, 10, closesDown: true) { u, v in
            let turn = u * 2 * .pi, round = -v * 2 * .pi, reach = radius + thickness * cos(round)
            return SIMD3(reach * sin(turn), thickness * sin(round), reach * cos(turn))
        }
    }

    /// A thin square plate with cells left out: `holes` in a 40 by 40 grid, 0.05 to a cell.
    static func plate(thickness: Float, without holes: Set<SIMD2<Int>>) -> TriangleMesh {
        let side = 40
        var mesh = TriangleMesh()
        for layer in 0...1 {
            for j in 0...side { for i in 0...side { mesh.positions.append(SIMD3(Float(i) * 0.05 - 1, Float(j) * 0.05 - 1, layer == 0 ? 0 : thickness)) } }
        }
        let layer = (side + 1) * (side + 1)
        func corner(_ i: Int, _ j: Int, _ up: Int) -> UInt32 { UInt32(up * layer + j * (side + 1) + i) }
        func isThere(_ i: Int, _ j: Int) -> Bool { (0..<side).contains(i) && (0..<side).contains(j) && !holes.contains(SIMD2(i, j)) }
        func wall(_ a: (Int, Int), _ b: (Int, Int)) {
            mesh.indices += [corner(a.0, a.1, 0), corner(b.0, b.1, 0), corner(b.0, b.1, 1), corner(a.0, a.1, 0), corner(b.0, b.1, 1), corner(a.0, a.1, 1)]
        }
        for j in 0..<side {
            for i in 0..<side where isThere(i, j) {
                mesh.indices += [corner(i, j, 1), corner(i + 1, j, 1), corner(i + 1, j + 1, 1), corner(i, j, 1), corner(i + 1, j + 1, 1), corner(i, j + 1, 1)]
                mesh.indices += [corner(i, j, 0), corner(i + 1, j + 1, 0), corner(i + 1, j, 0), corner(i, j, 0), corner(i, j + 1, 0), corner(i + 1, j + 1, 0)]
                if !isThere(i, j - 1) { wall((i, j), (i + 1, j)) }
                if !isThere(i + 1, j) { wall((i + 1, j), (i + 1, j + 1)) }
                if !isThere(i, j + 1) { wall((i + 1, j + 1), (i, j + 1)) }
                if !isThere(i - 1, j) { wall((i, j + 1), (i, j)) }
            }
        }
        return MeshMath.compacted(mesh)
    }

    static func joined(_ a: TriangleMesh, _ b: TriangleMesh) -> TriangleMesh {
        TriangleMesh(positions: a.positions + b.positions, indices: a.indices + b.indices.map { $0 + UInt32(a.positions.count) })
    }

    /// Corners less edges plus faces: 2 for each whole piece, less 2 for each hole through it.
    static func euler(_ mesh: TriangleMesh) -> Int { Set(mesh.indices).count - edges(mesh).count + mesh.triangleCount }

    /// How many edges have a triangle on one side only.
    static func openEdges(_ mesh: TriangleMesh) -> Int { edges(mesh).values.count { $0 != 2 } }

    private static func edges(_ mesh: TriangleMesh) -> [UInt64: Int] {
        var found: [UInt64: Int] = [:]
        for t in stride(from: 0, to: mesh.indices.count, by: 3) {
            for k in 0..<3 {
                let a = UInt64(mesh.indices[t + k]), b = UInt64(mesh.indices[t + (k + 1) % 3])
                found[min(a, b) << 32 | max(a, b), default: 0] += 1
            }
        }
        return found
    }

    /// The space inside, positive when the triangles face outwards.
    static func volume(_ mesh: TriangleMesh) -> Float {
        (0..<mesh.triangleCount).reduce(0) { sum, t in
            let a = mesh.positions[Int(mesh.indices[t * 3])], b = mesh.positions[Int(mesh.indices[t * 3 + 1])], c = mesh.positions[Int(mesh.indices[t * 3 + 2])]
            return sum + (a * MeshMath.cross(b, c)).sum() / 6
        }
    }
}
