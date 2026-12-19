//
//  ModelWriter.swift
//  Photo3D
//
//  Created by David Sherlock on 2026.
//

import Foundation

/// Writes a model to disk.
public enum ModelWriter {

    /// The bytes of a model in a format.
    public static func encode(_ model: Model3D, as format: ModelFormat) throws(Photo3DError) -> Data {
        switch format {
        case .usdz:
            let (scene, textures) = USDEncoding.encode(model)
            return USDZArchive.pack([(name: USDEncoding.identifier(model.name) + ".usda", data: scene)] + textures)
        case .glb: return try GLBEncoding.encode(model)
        case .stl: return STLEncoding.encode(model)
        }
    }

    /// Writes a model, in the format its file name ends with.
    ///
    /// - Throws: ``Photo3DError/unwritable(_:)`` for an ending that is not a
    ///   ``ModelFormat``, or a place that cannot be written.
    public static func write(_ model: Model3D, to url: URL) throws(Photo3DError) {
        guard let format = ModelFormat(rawValue: url.pathExtension.lowercased()) else {
            throw .unwritable("\(url.lastPathComponent): use .usdz, .glb or .stl")
        }
        let data = try encode(model, as: format)
        do { try data.write(to: url, options: .atomic) } catch { throw .unwritable("\(url.path): \(error.localizedDescription)") }
    }
}
