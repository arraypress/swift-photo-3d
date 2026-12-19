//
//  GLBEncoding.swift
//  Photo3D
//
//  Created by David Sherlock on 2026.
//

import Foundation

/// A model as binary glTF 2.0, textures inside.
enum GLBEncoding {

    static func encode(_ model: Model3D) throws(Photo3DError) -> Data {
        var binary = Data(), views: [[String: Any]] = [], accessors: [[String: Any]] = []
        var materials: [[String: Any]] = [], textures: [[String: Any]] = [], images: [[String: Any]] = []
        var meshes: [[String: Any]] = [], nodes: [[String: Any]] = []

        func view(_ data: Data, target: Int?) -> Int {
            binary.append(Data(count: (4 - binary.count % 4) % 4))
            var view: [String: Any] = ["buffer": 0, "byteOffset": binary.count, "byteLength": data.count]
            if let target { view["target"] = target }
            views.append(view)
            binary.append(data)
            return views.count - 1
        }
        func accessor(_ data: Data, count: Int, type: String, component: Int, target: Int, extra: [String: Any] = [:]) -> Int {
            accessors.append(["bufferView": view(data, target: target), "componentType": component, "count": count, "type": type]
                .merging(extra) { $1 })
            return accessors.count - 1
        }
        func floats(_ values: [Float]) -> Data { values.withUnsafeBytes { Data($0) } }

        for part in model.parts where !part.indices.isEmpty {
            let box = MeshBounds.of(part.positions), color = ColorMath.linear(part.material.color)
            let position = accessor(floats(part.positions.flatMap { [$0.x, $0.y, $0.z] }), count: part.positions.count, type: "VEC3", component: 5126, target: 34962,
                                    extra: ["min": [box.min.x, box.min.y, box.min.z].map(Double.init), "max": [box.max.x, box.max.y, box.max.z].map(Double.init)])
            let normal = accessor(floats(part.normals.flatMap { [$0.x, $0.y, $0.z] }), count: part.normals.count, type: "VEC3", component: 5126, target: 34962)
            let place = accessor(floats(part.uvs.flatMap { [$0.x, $0.y] }), count: part.uvs.count, type: "VEC2", component: 5126, target: 34962)
            let index = accessor(part.indices.withUnsafeBytes { Data($0) }, count: part.indices.count, type: "SCALAR", component: 5125, target: 34963)
            var surface: [String: Any] = ["metallicFactor": part.material.metallic, "roughnessFactor": part.material.roughness]
            if let data = part.material.texture {
                images.append(["bufferView": view(data, target: nil), "mimeType": PictureKind.mediaType(of: data)])
                textures.append(["source": images.count - 1])
                surface["baseColorTexture"] = ["index": textures.count - 1]
            } else {
                surface["baseColorFactor"] = [color.x, color.y, color.z, 1]
            }
            materials.append(["name": part.name, "pbrMetallicRoughness": surface])
            meshes.append(["name": part.name, "primitives": [[
                "attributes": ["POSITION": position, "NORMAL": normal, "TEXCOORD_0": place], "indices": index, "material": materials.count - 1,
            ] as [String: Any]]])
            nodes.append(["name": part.name, "mesh": meshes.count - 1])
        }
        guard !meshes.isEmpty else { throw .unwritable("an empty model") }
        nodes.append(["name": model.name, "children": Array(meshes.indices)])
        binary.append(Data(count: (4 - binary.count % 4) % 4))

        var document: [String: Any] = [
            "asset": ["version": "2.0", "generator": "Photo3D"], "scene": 0, "scenes": [["nodes": [nodes.count - 1]]],
            "nodes": nodes, "meshes": meshes, "materials": materials, "accessors": accessors, "bufferViews": views,
            "buffers": [["byteLength": binary.count]],
        ]
        if !images.isEmpty {
            document["images"] = images
            document["textures"] = textures
        }
        guard var json = try? JSONSerialization.data(withJSONObject: document, options: [.sortedKeys, .withoutEscapingSlashes]) else { throw .unwritable("the glTF document") }
        json.append(Data(repeating: 0x20, count: (4 - json.count % 4) % 4))
        var out = Data("glTF".utf8)
        out.add(UInt32(2))
        out.add(UInt32(12 + 8 + json.count + 8 + binary.count))
        out.add(UInt32(json.count))
        out.append(Data("JSON".utf8))
        out.append(json)
        out.add(UInt32(binary.count))
        out.append(Data([0x42, 0x49, 0x4E, 0]))
        out.append(binary)
        return out
    }
}
