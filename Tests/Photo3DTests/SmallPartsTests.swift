//
//  SmallPartsTests.swift
//  Photo3DTests
//
//  Created by David Sherlock on 2026.
//

import Foundation
import Testing
@testable import Photo3D

@Suite("Small parts") struct SmallPartsTests {

    @Test("A phone's 16:9 photo has the lens of its 4:3 one")
    func lens() {
        #expect(LensMath.pixels(focal35: 77, width: 2268, height: 4032) == LensMath.pixels(focal35: 77, width: 3024, height: 4032))
        #expect(LensMath.pixels(focal35: 36, width: 6000, height: 4000) == 6000)
    }

    @Test("A ring's place and its row agree")
    func projection() {
        let camera = CameraView(focal: 2000, centreRow: 900, pitch: 0.3)
        for row in [100.0, 900, 1700] {
            #expect(abs(Projection.row(ofDrop: Projection.ring(at: row, camera).drop, camera) - row) < 1e-6)
        }
    }

    @Test("Simplifying keeps the corners and drops the straight runs")
    func simplify() {
        let straight = (0...100).map { ProfilePoint(drop: Double($0), radius: $0 < 50 ? 10 : 20) }
        #expect(ProfileSimplifier.simplify(straight, tolerance: 0.1).map(\.drop) == [0, 49, 50, 100])
    }

    @Test("Smoothing leaves a step sharp")
    func smooth() {
        let step = (0...40).map { ProfilePoint(drop: Double($0), radius: $0 < 20 ? 10 : 20) }
        #expect(ProfileSimplifier.smooth(step, reach: 5, corner: 1) == step)
    }

    @Test("A blurred frame scores below a sharp one")
    func sharpness() {
        let sharp = (0..<(90 * 90)).map { n -> UInt8 in
            let column = n % 90 / 5, row = n / 90 / 5
            return (column + row).isMultiple(of: 2) ? 0 : 255
        }
        let soft = sharp.indices.map { n -> UInt8 in
            let columns = max(0, n % 90 - 3)...min(89, n % 90 + 3), rows = max(0, n / 90 - 3)...min(89, n / 90 + 3)
            let count = columns.count * rows.count
            var total = 0
            for y in rows { for x in columns { total += Int(sharp[y * 90 + x]) } }
            return UInt8(total / count)
        }
        #expect(Sharpness.of(soft, width: 90, height: 90, stride: 90) < Sharpness.of(sharp, width: 90, height: 90, stride: 90) / 3)
    }

    @Test("Too few photos are refused before anything starts")
    func fewPhotos() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        for n in 0..<3 { try Data().write(to: folder.appendingPathComponent("\(n).jpg")) }
        try Data().write(to: folder.appendingPathComponent("notes.txt"))
        guard PhotoCapture.isSupported else { return }
        await #expect(throws: Photo3DError.tooFewPhotos(found: 3, needed: PhotoCapture.fewestPhotos)) {
            try await PhotoCapture.model(from: folder, to: folder.appendingPathComponent("out.usdz"))
        }
    }
}
