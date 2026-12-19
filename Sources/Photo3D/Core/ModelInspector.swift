//
//  ModelInspector.swift
//  Photo3D
//
//  Created by David Sherlock on 2026.
//

import AppKit
import Foundation
import Metal
import ModelIO
import SceneKit
import SceneKit.ModelIO

/// Opens a model file to measure it or to take its picture.
///
/// Reads what SceneKit and Model I/O read: USDZ, USD, OBJ, STL and PLY.
/// Neither opens glTF.
public enum ModelInspector {

    /// The file endings that can be opened.
    public static let readable: Set<String> = ["usdz", "usd", "usda", "usdc", "obj", "stl", "ply", "dae", "scn", "abc"]

    /// A model's size, and what it is made of.
    public static func facts(of url: URL) throws(Photo3DError) -> ModelFacts {
        let root = try scene(url).rootNode
        var triangles = 0, vertices = 0, materials = Set<ObjectIdentifier>(), textures = 0
        root.enumerateHierarchy { node, _ in
            guard let geometry = node.geometry else { return }
            vertices += geometry.sources(for: .vertex).first?.vectorCount ?? 0
            triangles += geometry.elements.filter { $0.primitiveType == .triangles || $0.primitiveType == .polygon }.reduce(0) { $0 + $1.primitiveCount }
            for material in geometry.materials where materials.insert(ObjectIdentifier(material)).inserted {
                textures += [material.diffuse, material.normal, material.roughness, material.metalness, material.ambientOcclusion, material.emission]
                    .filter { !($0.contents == nil || $0.contents is NSColor || $0.contents is NSNumber) }.count
            }
        }
        let box = root.boundingBox
        return ModelFacts(size: [box.max.x - box.min.x, box.max.y - box.min.y, box.max.z - box.min.z].map(Double.init),
                          triangles: triangles, vertices: vertices, materials: materials.count, textures: textures)
    }

    /// Pictures of a model from all round, on one sheet: front, a corner,
    /// the side, the back, above and below.
    ///
    /// - Parameter cell: Each picture's width and height, in pixels.
    public static func sheet(of url: URL, cell: Int = 640) throws(Photo3DError) -> CGImage {
        let scene = try scene(url)
        let box = scene.rootNode.boundingBox
        let middle = SCNVector3((box.min.x + box.max.x) / 2, (box.min.y + box.max.y) / 2, (box.min.z + box.max.z) / 2)
        let reach = Double(max(box.max.x - box.min.x, box.max.y - box.min.y, box.max.z - box.min.z))
        guard reach > 0, let device = MTLCreateSystemDefaultDevice() else { throw .unreadable("\(url.lastPathComponent): there is no shape in it") }

        scene.background.contents = NSColor(white: 0.86, alpha: 1)
        let lights = SCNNode()
        for (type, strength) in [(SCNLight.LightType.ambient, 800.0), (.directional, 300)] {
            let node = SCNNode()
            node.light = SCNLight()
            node.light!.type = type
            node.light!.intensity = strength
            node.eulerAngles = SCNVector3(-0.8, 0.4, 0)
            lights.addChildNode(node)
        }
        scene.rootNode.addChildNode(lights)
        let camera = SCNNode()
        camera.camera = SCNCamera()
        camera.camera!.fieldOfView = 26
        camera.camera!.zNear = reach / 50
        camera.camera!.zFar = reach * 50
        scene.rootNode.addChildNode(camera)
        let renderer = SCNRenderer(device: device, options: nil)
        renderer.scene = scene
        renderer.pointOfView = camera
        renderer.autoenablesDefaultLighting = false

        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(data: nil, width: cell * 3, height: cell * 2, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                                      bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { throw .unwritable("the preview") }
        for (n, view) in [(0.0, 12.0), (40, 20), (90, 12), (180, 12), (30, 50), (30, -35)].enumerated() {
            let turn = view.0 * .pi / 180, rise = view.1 * .pi / 180, distance = reach * 2.9
            camera.position = SCNVector3(Double(middle.x) + distance * sin(turn) * cos(rise), Double(middle.y) + distance * sin(rise),
                                         Double(middle.z) + distance * cos(turn) * cos(rise))
            camera.look(at: middle, up: SCNVector3(0, 1, 0), localFront: SCNVector3(0, 0, -1))
            lights.eulerAngles = SCNVector3(0, turn, 0)
            let picture = renderer.snapshot(atTime: 0, with: CGSize(width: cell, height: cell), antialiasingMode: .multisampling4X)
            guard let image = picture.cgImage(forProposedRect: nil, context: nil, hints: nil) else { throw .unwritable("the preview") }
            context.draw(image, in: CGRect(x: n % 3 * cell, y: (1 - n / 3) * cell, width: cell, height: cell))
        }
        guard let sheet = context.makeImage() else { throw .unwritable("the preview") }
        return sheet
    }

    private static func scene(_ url: URL) throws(Photo3DError) -> SCNScene {
        let kind = url.pathExtension.lowercased()
        guard FileManager.default.fileExists(atPath: url.path) else { throw .unreadable("\(url.path): no such file") }
        guard readable.contains(kind) else { throw .unreadable("\(url.lastPathComponent): \(kind.isEmpty ? "it has no file ending" : "a .\(kind) file can't be opened here")") }
        if ["stl", "ply", "abc"].contains(kind) {
            let asset = MDLAsset(url: url)
            guard asset.count > 0 else { throw .unreadable(url.lastPathComponent) }
            return SCNScene(mdlAsset: asset)
        }
        guard let scene = try? SCNScene(url: url, options: nil) else { throw .unreadable(url.lastPathComponent) }
        return scene
    }
}
