//
//  MeshToolsTests.swift
//  Photo3DTests
//
//  Created by David Sherlock on 2026.
//

import CoreGraphics
import Foundation
import ImageIO
import Testing
@testable import Photo3D

@Suite("Mesh tools") struct MeshToolsTests {

    @Test("The test shapes are what they say")
    func shapes() {
        #expect(Shapes.euler(Shapes.ball()) == 2 && Shapes.openEdges(Shapes.ball()) == 0)
        #expect(abs(Shapes.volume(Shapes.ball()) - 4 / 3 * .pi * 0.512) < 0.01)
        #expect(Shapes.euler(Shapes.hoop(radius: 0.5, thickness: 0.01)) == 0 && Shapes.volume(Shapes.hoop(radius: 0.5, thickness: 0.01)) > 0)
        let plate = Shapes.plate(thickness: 0.01, without: [SIMD2(10, 10)])
        #expect(Shapes.euler(plate) == 0 && Shapes.openEdges(plate) == 0 && Shapes.volume(plate) > 0)
    }

    @Test("A ball keeps its shape with a tenth of the triangles")
    func simplify() {
        let ball = Shapes.ball(), slim = MeshSimplifier.simplify(ball, to: ball.triangleCount / 10)
        #expect(slim.triangleCount <= ball.triangleCount / 10)
        #expect(Shapes.euler(slim) == 2 && Shapes.openEdges(slim) == 0)
        #expect(slim.positions.allSatisfy { abs(($0 * $0).sum().squareRoot() - 0.8) < 0.012 })
        #expect(abs(Shapes.volume(slim) / Shapes.volume(ball) - 1) < 0.02)
    }

    @Test("A shape that is already small enough is left as it is")
    func simplifyNothing() { #expect(MeshSimplifier.simplify(Shapes.ball(across: 12), to: 10_000) == Shapes.ball(across: 12)) }

    @Test("An open edge stays where it was")
    func simplifyOpen() {
        let half = MeshCleaner.cut(Shapes.ball(), beyond: 0, along: SIMD3(0, 1, 0)), slim = MeshSimplifier.simplify(half, to: 900)
        #expect(Shapes.openEdges(half) > 0 && Shapes.openEdges(slim) > 0)
        #expect(abs(slim.bounds.max.y) < 0.004 && abs(slim.bounds.max.x - 0.8) < 0.01)
    }

    @Test("Crumbs go and real parts stay")
    func crumbs() {
        let parts = Shapes.joined(Shapes.ball(radius: 0.5), Shapes.ball(radius: 0.2, at: SIMD3(0.8, 0, 0)))
        #expect(MeshCleaner.withoutCrumbs(Shapes.joined(parts, Shapes.ball(radius: 0.03, at: SIMD3(0, 0.9, 0)))).triangleCount == parts.triangleCount)
    }

    @Test("A cut is clean, and its cap is flat")
    func cutAndClose() {
        let whole = MeshCleaner.withHolesClosed(MeshCleaner.cut(Shapes.ball(), beyond: 0.4, along: SIMD3(0, 0, 1)))
        #expect(Shapes.euler(whole) == 2 && Shapes.openEdges(whole) == 0)
        #expect(abs(whole.bounds.max.z - 0.4) < 1e-5)
        // A ball less the cap above 0.4: π h² (3r − h) / 3.
        let cap = Float.pi * 0.16 * (2.4 - 0.4) / 3
        #expect(abs(Shapes.volume(whole) - (Shapes.volume(Shapes.ball()) - cap)) < 0.01)
    }

    @Test("A cut that misses changes nothing")
    func cutNothing() { #expect(MeshCleaner.cut(Shapes.ball(), beyond: 0.9, along: SIMD3(1, 0, 0)) == Shapes.ball()) }

    @Test("Pinholes through a thin wall are filled", arguments: [Float(0.004), 0.02, 0.05])
    func pinholes(thickness: Float) {
        let filled = MeshCleaner.withoutPinholes(Shapes.plate(thickness: thickness, without: [SIMD2(10, 10), SIMD2(25, 30)]), narrowerThan: 0.08)
        #expect(Shapes.euler(filled) == 2 && Shapes.openEdges(filled) == 0)
        #expect(abs(Shapes.volume(filled) / (4 * thickness) - 1) < 0.02)
    }

    @Test("A hole longer than it is wide is filled too")
    func slit() {
        let filled = MeshCleaner.withoutPinholes(Shapes.plate(thickness: 0.01, without: [SIMD2(10, 10), SIMD2(11, 10), SIMD2(12, 10), SIMD2(13, 10)]), narrowerThan: 0.08)
        #expect(Shapes.euler(filled) == 2 && Shapes.openEdges(filled) == 0)
    }

    @Test("A wide opening and a thin hoop are not pinholes")
    func notPinholes() {
        let opening = Set((10..<16).flatMap { i in (10..<16).map { SIMD2(i, $0) } }), plate = Shapes.plate(thickness: 0.01, without: opening)
        #expect(Shapes.euler(MeshCleaner.withoutPinholes(plate, narrowerThan: 0.08)) == 0)
        let hoop = Shapes.hoop(radius: 0.5, thickness: 0.01)
        #expect(MeshCleaner.withoutPinholes(hoop, narrowerThan: 0.08) == MeshMath.compacted(hoop))
    }

    @Test("A folded spot is ironed flat and the rest is untouched")
    func folds() {
        let ball = Shapes.ball()
        var bad = ball
        // One corner dragged across its neighbours.
        bad.positions[2000] += (bad.positions[2003] - bad.positions[2000]) * 1.1
        let ironed = MeshCleaner.withoutFolds(bad), normals = MeshMath.normals(ironed)
        #expect(normals.indices.allSatisfy { (normals[$0] * ironed.positions[$0]).sum() > 0 })
        #expect(zip(ironed.positions, ball.positions).count { $0 != $1 } < 40)
        #expect(MeshCleaner.withoutFolds(ball) == ball)
    }

    @Test("Paint lands where it was asked for")
    func paint() throws {
        let ball = MeshSimplifier.simplify(Shapes.ball(), to: 3000)
        let part = try MeshPainter.paint(ball, name: "Ball", size: 1024) { places, ways in
            #expect(zip(places, ways).allSatisfy { ($0 * $1).sum() > 0.7 })
            return places.map { $0 / 1.6 + 0.5 }
        }
        #expect(part.indices.count == ball.indices.count && part.uvs.allSatisfy { $0.min() >= 0 && $0.max() <= 1 })
        let data = try #require(part.material.texture), source = try #require(CGImageSourceCreateWithData(data as CFData, nil))
        let picture = try #require(CGImageSourceCreateImageAtIndex(source, 0, nil)), texture = try PhotoReader.pixels(of: picture)
        // Each triangle's middle, looked up in the picture.
        let off = (0..<part.indices.count / 3).map { t in
            let corners = (0..<3).map { Int(part.indices[t * 3 + $0]) }
            let uv = corners.reduce(SIMD2<Float>.zero) { $0 + part.uvs[$1] } / 3, place = corners.reduce(SIMD3<Float>.zero) { $0 + part.positions[$1] } / 3
            let seen = texture.color(x: Double(uv.x) * 1024, y: Double(uv.y) * 1024).color - SIMD3<Double>(place / 1.6 + 0.5)
            return pointwiseMax(seen, -seen).max()
        }.sorted()
        #expect(off[off.count / 2] < 0.01 && off[off.count * 99 / 100] < 0.04)
    }
}
