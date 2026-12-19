//
//  Studio.swift
//  Photo3DTests
//
//  Created by David Sherlock on 2026.
//

import AppKit
import CoreGraphics
import Foundation
import Metal
import SceneKit
@testable import Photo3D

/// Photographs shapes of known size with SceneKit: a camera none of the
/// library's own arithmetic has a hand in.
enum Studio {

    /// A photo, background clear, of shapes standing on the origin.
    ///
    /// - Parameters:
    ///   - pitch: How far down the camera is tilted, in degrees.
    ///   - aim: The height on the axis it points at.
    ///   - focal35: The lens, on a 4:3 upright frame.
    ///   - roll: How far the camera is turned about its own axis, in degrees.
    static func photo(of nodes: [SCNNode], pitch: Double, aim: Double, distance: Double, focal35: Double = 50, roll: Double = 0,
                      size: (width: Int, height: Int) = (900, 1200)) throws -> PixelImage {
        let scene = SCNScene()
        scene.background.contents = NSColor.clear
        nodes.forEach(scene.rootNode.addChildNode)
        let light = SCNNode()
        light.light = SCNLight()
        light.light!.type = .ambient
        scene.rootNode.addChildNode(light)
        let camera = SCNNode()
        camera.camera = SCNCamera()
        camera.camera!.zNear = 0.01
        camera.camera!.projectionDirection = .vertical
        camera.camera!.fieldOfView = 2 * atan(Double(size.height) / 2 / LensMath.pixels(focal35: focal35, width: size.width, height: size.height)) * 180 / .pi
        let tilt = pitch * .pi / 180
        camera.position = SCNVector3(0, aim + distance * sin(tilt), distance * cos(tilt))
        camera.eulerAngles = SCNVector3(-tilt, 0, roll * .pi / 180)
        scene.rootNode.addChildNode(camera)
        let renderer = SCNRenderer(device: MTLCreateSystemDefaultDevice(), options: nil)
        renderer.scene = scene
        renderer.pointOfView = camera
        let picture = renderer.snapshot(atTime: 0, with: CGSize(width: size.width, height: size.height), antialiasingMode: .multisampling4X)
        return try PhotoReader.pixels(of: picture.cgImage(forProposedRect: nil, context: nil, hints: nil)!)
    }

    /// A cone, cylinder or plate standing at `base`.
    static func turned(bottom: Double, top: Double, height: Double, at base: Double = 0, color: NSColor = .systemTeal) -> SCNNode {
        let shape = SCNCone(topRadius: top, bottomRadius: bottom, height: height)
        shape.radialSegmentCount = 200
        shape.firstMaterial!.diffuse.contents = color
        shape.firstMaterial!.lightingModel = .constant
        let node = SCNNode(geometry: shape)
        node.position = SCNVector3(0, base + height / 2, 0)
        return node
    }

    static func box(width: Double, height: Double, depth: Double, at place: SCNVector3) -> SCNNode {
        let node = SCNNode(geometry: SCNBox(width: width, height: height, length: depth, chamferRadius: 0))
        node.geometry!.firstMaterial!.diffuse.contents = NSColor.systemTeal
        node.geometry!.firstMaterial!.lightingModel = .constant
        node.position = place
        return node
    }
}

extension Model3D {
    /// The widest radius of the model's outside near a height, in metres.
    func radius(at height: Double, within: Double = 0.004) -> Double {
        // Between rings the surface is straight, so walk the edges.
        var widest = 0.0
        for part in parts where part.name != "Inside" {
            for n in stride(from: 0, to: part.indices.count, by: 3) {
                let corners = (0..<3).map { part.positions[Int(part.indices[n + $0])] }
                for (a, b) in [(corners[0], corners[1]), (corners[1], corners[2]), (corners[2], corners[0])] {
                    let low = Double(min(a.y, b.y)), high = Double(max(a.y, b.y))
                    guard low <= height, high >= height, high > low else { continue }
                    let share = (Float(height) - a.y) / (b.y - a.y), spot = a + (b - a) * share
                    widest = max(widest, Double((spot.x * spot.x + spot.z * spot.z).squareRoot()))
                }
            }
        }
        return widest
    }
}
