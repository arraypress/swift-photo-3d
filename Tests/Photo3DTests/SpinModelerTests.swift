//
//  SpinModelerTests.swift
//  Photo3DTests
//
//  Created by David Sherlock on 2026.
//

import AppKit
import Foundation
import SceneKit
import Testing
@testable import Photo3D

/// Photographs known shapes and checks the model that comes back.
@Suite("Turned models") struct SpinModelerTests {

    private func close(_ found: Double, _ truth: Double, _ share: Double = 0.02) -> Bool { abs(found - truth) <= truth * share }

    @Test("A plant pot comes back at its true proportions, whatever the tilt", arguments: [4.0, 12, 25, 40])
    func pot(pitch: Double) throws {
        let photo = try Studio.photo(of: [Studio.turned(bottom: 0.04, top: 0.07, height: 0.15)], pitch: pitch, aim: 0.07, distance: 0.6)
        let (model, report) = try SpinModeler.model(of: photo, named: "Pot", focalLength35mm: 50, options: SpinOptions(height: 0.15))
        #expect(abs(report.pitchDegrees - pitch) < 1, "measured \(report.pitchDegrees)")
        #expect(close(report.diameter, 0.14), "\(report.diameter)")
        #expect(close(model.radius(at: 0.075), 0.055), "\(model.radius(at: 0.075))")
        #expect(close(model.radius(at: 0.01), 0.042), "\(model.radius(at: 0.01))")
        #expect(report.outlineMatch > 0.98, "\(report.outlineMatch)")
        #expect(report.lopsided == 0)
    }

    @Test("A camera pointing off-centre is allowed for")
    func offCentre() throws {
        let photo = try Studio.photo(of: [Studio.turned(bottom: 0.05, top: 0.05, height: 0.12)], pitch: 15, aim: 0.13, distance: 0.6, focal35: 26)
        let (model, report) = try SpinModeler.model(of: photo, named: "Tin", focalLength35mm: 26, options: SpinOptions(height: 0.12))
        #expect(abs(report.pitchDegrees - 15) < 1.5, "measured \(report.pitchDegrees)")
        #expect(close(model.radius(at: 0.06), 0.05, 0.03), "\(model.radius(at: 0.06))")
    }

    @Test("A handle is left out, and said to be there")
    func handle() throws {
        let mug = [Studio.turned(bottom: 0.04, top: 0.04, height: 0.1),
                   Studio.box(width: 0.03, height: 0.012, depth: 0.01, at: SCNVector3(0.054, 0.08, 0)),
                   Studio.box(width: 0.03, height: 0.012, depth: 0.01, at: SCNVector3(0.054, 0.025, 0)),
                   Studio.box(width: 0.01, height: 0.067, depth: 0.01, at: SCNVector3(0.066, 0.0525, 0))]
        let photo = try Studio.photo(of: mug, pitch: 12, aim: 0.05, distance: 0.5)
        let (model, report) = try SpinModeler.model(of: photo, named: "Mug", focalLength35mm: 50, options: SpinOptions(height: 0.1))
        #expect(close(model.radius(at: 0.05), 0.04), "\(model.radius(at: 0.05))")
        #expect(report.lopsided > 0.4, "\(report.lopsided)")
        #expect(report.outlineMatch < 0.92, "\(report.outlineMatch)")
    }

    @Test("A tilted phone is straightened")
    func lean() throws {
        let photo = try Studio.photo(of: [Studio.turned(bottom: 0.04, top: 0.06, height: 0.15)], pitch: 10, aim: 0.075, distance: 0.6, roll: 4)
        let (model, report) = try SpinModeler.model(of: photo, named: "Pot", focalLength35mm: 50, options: SpinOptions(height: 0.15))
        #expect(abs(abs(report.leanDegrees) - 4) < 0.3, "\(report.leanDegrees)")
        #expect(close(model.radius(at: 0.075), 0.05), "\(model.radius(at: 0.075))")
    }

    @Test("A lamp opens into a shade, with a stem that reaches inside it")
    func lamp() throws {
        let lamp = [Studio.turned(bottom: 0.07, top: 0.07, height: 0.2), Studio.turned(bottom: 0.01, top: 0.01, height: 0.06, at: 0.2),
                    Studio.turned(bottom: 0.13, top: 0.1, height: 0.18, at: 0.24, color: .systemOrange)]
        let photo = try Studio.photo(of: lamp, pitch: 3, aim: 0.2, distance: 1.6)
        let (model, _) = try SpinModeler.model(of: photo, named: "Lamp", focalLength35mm: 50, options: SpinOptions(height: 0.42, open: true))
        #expect(model.parts.map(\.name) == ["Shade", "Inside", "Rim", "Lower Rim", "Body", "Stem", "Base"])
        #expect(close(model.radius(at: 0.1), 0.07), "\(model.radius(at: 0.1))")
        #expect(close(model.radius(at: 0.33), 0.115), "\(model.radius(at: 0.33))")
        let shade = try #require(model.parts.first { $0.name == "Inside" })
        #expect(close(Double(shade.positions.map(\.y).min()!), 0.24, 0.04), "\(shade.positions.map(\.y).min()!)")
        let stem = try #require(model.parts.first { $0.name == "Stem" })
        #expect(Double(stem.positions.map(\.y).max()!) > 0.28)
    }

    @Test("An open cup has a floor, and walls that face inwards")
    func cup() throws {
        let photo = try Studio.photo(of: [Studio.turned(bottom: 0.035, top: 0.045, height: 0.1)], pitch: 20, aim: 0.05, distance: 0.5)
        let (model, _) = try SpinModeler.model(of: photo, named: "Cup", focalLength35mm: 50, options: SpinOptions(height: 0.1, open: true))
        #expect(model.parts.map(\.name) == ["Outside", "Inside", "Rim", "Base"])
        let inside = try #require(model.parts.first { $0.name == "Inside" })
        #expect(inside.positions.contains { $0.x == 0 && $0.z == 0 && $0.y > 0 && $0.y < 0.003 })
        let wall = try #require(inside.positions.indices.first { inside.positions[$0].y > 0.05 && inside.positions[$0].z > 0.03 })
        #expect(inside.normals[wall].z < 0)
    }

    @Test("Every triangle faces the way its normals say", arguments: [false, true])
    func winding(open: Bool) throws {
        let photo = try Studio.photo(of: [Studio.turned(bottom: 0.04, top: 0.07, height: 0.15)], pitch: 15, aim: 0.07, distance: 0.6)
        let (model, _) = try SpinModeler.model(of: photo, named: "Pot", focalLength35mm: 50, options: SpinOptions(height: 0.15, open: open))
        for part in model.parts {
            let wrong = stride(from: 0, to: part.indices.count, by: 3).filter { n in
                let c = (0..<3).map { part.positions[Int(part.indices[n + $0])] }, a = c[1] - c[0], b = c[2] - c[0]
                let facing = SIMD3(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x)
                return (facing * part.normals[Int(part.indices[n])]).sum() < 0
            }
            #expect(wrong.isEmpty, "\(part.name): \(wrong.count) of \(part.indices.count / 3)")
        }
    }

    @Test("The photo's colour goes on, with left on the left")
    func color() throws {
        // Left half red, right half blue, as the camera sees it.
        var photo = try Studio.photo(of: [Studio.turned(bottom: 0.05, top: 0.05, height: 0.15)], pitch: 5, aim: 0.075, distance: 0.6)
        var pixels = photo.rgba
        for n in stride(from: 0, to: pixels.count, by: 4) {
            let right = n / 4 % photo.width >= photo.width / 2
            (pixels[n], pixels[n + 1], pixels[n + 2]) = right ? (0, 0, 255) : (255, 0, 0)
        }
        photo = PixelImage(width: photo.width, height: photo.height, rgba: pixels)
        let outline = try OutlineReading.outline(of: photo), axis = AxisFit.fit(outline)
        let camera = CameraView(focal: 1700, centreRow: 600, pitch: 5 * .pi / 180)
        let profile = TurnedHull.profile(halfWidths: AxisFit.halfWidths(outline, about: axis).values, top: outline.top, camera)
        // One window either side of the front, before the repeat fades in.
        let right = Projection.point(drop: profile[100].drop, radius: profile[100].radius, angle: 0.5, camera)
        let seen = PixelSampling.color(photo, x: axis.column(at: right.row) + right.across, y: right.row)
        #expect(seen.color.z > 0.9 && seen.color.x < 0.1)
    }

    /// Where a ball touches the table is out of sight, so its height — and
    /// with it the scale — is only good to several per cent.
    @Test("A ball has no flat base, so the tilt is taken as usual")
    func ball() throws {
        let ball = SCNNode(geometry: SCNSphere(radius: 0.06))
        ball.position = SCNVector3(0, 0.06, 0)
        let photo = try Studio.photo(of: [ball], pitch: 15, aim: 0.06, distance: 0.6)
        let (model, report) = try SpinModeler.model(of: photo, named: "Ball", focalLength35mm: 50, options: SpinOptions(height: 0.12))
        #expect(report.baseError! > PitchFit.believable && report.pitchDegrees == 10)
        #expect(close(report.diameter, 0.12, 0.08), "\(report.diameter) at \(report.pitchDegrees), base \(report.baseError ?? -1)")
        #expect(close(model.radius(at: 0.06), 0.06, 0.08))
    }

    @Test("An empty cutout, and one that runs off the photo, are refused")
    func refusals() throws {
        #expect(throws: Photo3DError.self) { try SpinModeler.model(of: PixelImage(width: 50, height: 90, rgba: [UInt8](repeating: 0, count: 50 * 90 * 4)), named: "Nothing") }
        #expect(throws: Photo3DError.self) { try SpinModeler.model(of: PixelImage(width: 50, height: 90, rgba: [UInt8](repeating: 255, count: 50 * 90 * 4)), named: "Everything") }
    }
}
