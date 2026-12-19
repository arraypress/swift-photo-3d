//
//  USDEncoding.swift
//  Photo3D
//
//  Created by David Sherlock on 2026.
//

import Foundation

/// A model as USD text, ready for a USDZ archive.
enum USDEncoding {

    /// The scene file, and the textures it names.
    static func encode(_ model: Model3D) -> (scene: Data, textures: [(name: String, data: Data)]) {
        let root = identifier(model.name)
        var textures: [(name: String, data: Data)] = []
        var text = """
            #usda 1.0
            (
                defaultPrim = "\(root)"
                metersPerUnit = 1
                upAxis = "Y"
            )

            def Xform "\(root)" (
                kind = "component"
            )
            {

            """
        for (n, part) in model.parts.enumerated() where !part.indices.isEmpty {
            let name = identifier(part.name) + "_\(n)"
            var file: String?
            if let data = part.material.texture {
                file = "\(name).\(PictureKind.fileExtension(of: data))"
                textures.append((file!, data))
            }
            text += mesh(part, name: name, root: root) + material(part.material, name: name, root: root, texture: file)
        }
        return (Data((text + "}\n").utf8), textures)
    }

    /// A name USD accepts: letters, digits and underscores, not starting with a digit.
    static func identifier(_ name: String) -> String {
        let clean = String(name.unicodeScalars.map { scalar in
            scalar.isASCII && (CharacterSet.alphanumerics.contains(scalar)) ? Character(scalar) : "_"
        })
        guard let first = clean.first, clean.contains(where: { $0 != "_" }) else { return "Model" }
        return first.isNumber ? "_" + clean : clean
    }

    private static func mesh(_ part: MeshPart, name: String, root: String) -> String {
        let box = MeshBounds.of(part.positions)
        func triples(_ values: [SIMD3<Float>]) -> String { values.map { "(\($0.x), \($0.y), \($0.z))" }.joined(separator: ", ") }
        return """
                def Mesh "\(name)" (
                    prepend apiSchemas = ["MaterialBindingAPI"]
                )
                {
                    uniform token subdivisionScheme = "none"
                    float3[] extent = [\(triples([box.min, box.max]))]
                    int[] faceVertexCounts = [\([String](repeating: "3", count: part.indices.count / 3).joined(separator: ", "))]
                    int[] faceVertexIndices = [\(part.indices.map(String.init).joined(separator: ", "))]
                    point3f[] points = [\(triples(part.positions))]
                    normal3f[] normals = [\(triples(part.normals))] (
                        interpolation = "vertex"
                    )
                    texCoord2f[] primvars:st = [\(part.uvs.map { "(\($0.x), \(1 - $0.y))" }.joined(separator: ", "))] (
                        interpolation = "vertex"
                    )
                    rel material:binding = </\(root)/\(name)_Look>
                }

            """
    }

    private static func material(_ material: Material, name: String, root: String, texture: String?) -> String {
        let path = "/\(root)/\(name)_Look", color = ColorMath.linear(material.color)
        let diffuse = texture == nil
            ? "color3f inputs:diffuseColor = (\(color.x), \(color.y), \(color.z))"
            : "color3f inputs:diffuseColor.connect = <\(path)/Picture.outputs:rgb>"
        let picture = texture.map { file in
            """
                        def Shader "Picture"
                        {
                            uniform token info:id = "UsdUVTexture"
                            asset inputs:file = @\(file)@
                            float2 inputs:st.connect = <\(path)/Place.outputs:result>
                            token inputs:sourceColorSpace = "sRGB"
                            token inputs:wrapS = "repeat"
                            token inputs:wrapT = "clamp"
                            float3 outputs:rgb
                        }
                        def Shader "Place"
                        {
                            uniform token info:id = "UsdPrimvarReader_float2"
                            string inputs:varname = "st"
                            float2 outputs:result
                        }

                """
        } ?? ""
        return """
                def Material "\(name)_Look"
                {
                    token outputs:surface.connect = <\(path)/Surface.outputs:surface>
                    def Shader "Surface"
                    {
                        uniform token info:id = "UsdPreviewSurface"
                        \(diffuse)
                        float inputs:metallic = \(material.metallic)
                        float inputs:roughness = \(material.roughness)
                        token outputs:surface
                    }
            \(picture)    }

            """
    }
}
