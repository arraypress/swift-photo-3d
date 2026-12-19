//
//  FileFormatTests.swift
//  Photo3DTests
//
//  Created by David Sherlock on 2026.
//

import CoreGraphics
import Foundation
import SceneKit
import Testing
@testable import Photo3D

/// The written files, read back by something else.
@Suite("Files") struct FileFormatTests {

    private func pot(open: Bool = false) throws -> Model3D {
        let photo = try Studio.photo(of: [Studio.turned(bottom: 0.04, top: 0.07, height: 0.15)], pitch: 15, aim: 0.07, distance: 0.6)
        return try SpinModeler.model(of: photo, named: "My pot 2", focalLength35mm: 50, options: SpinOptions(height: 0.15, open: open)).model
    }

    private func run(_ tool: String, _ arguments: [String]) throws -> (status: Int32, text: String) {
        let process = Process(), pipe = Pipe()
        process.executableURL = URL(fileURLWithPath: tool)
        process.arguments = arguments
        process.standardOutput = pipe
        process.standardError = pipe
        try process.run()
        let text = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        process.waitUntilExit()
        return (process.terminationStatus, text)
    }

    @Test("A USDZ opens at its real size, passes Apple's AR check and is a sound zip")
    func usdz() throws {
        let model = try pot(), file = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).usdz")
        defer { try? FileManager.default.removeItem(at: file) }
        try ModelWriter.write(model, to: file)
        let facts = try ModelInspector.facts(of: file)
        #expect(abs(facts.size[1] - 0.15) < 0.0005, "\(facts.size)")
        #expect(facts.triangles == model.triangleCount)
        #expect(facts.textures == 2)
        #expect(try run("/usr/bin/unzip", ["-t", file.path]).status == 0)
        if FileManager.default.fileExists(atPath: "/usr/bin/usdchecker") {
            let check = try run("/usr/bin/usdchecker", ["--arkit", file.path])
            #expect(check.text.contains("Success"), "\(check.text)")
        }
    }

    @Test("Every file in a USDZ starts on a multiple of 64")
    func alignment() throws {
        let files = [(name: "a.usda", data: Data("one".utf8)), (name: "picture.jpg", data: Data(count: 1001)), (name: "a-longer-name.png", data: Data([1]))]
        let zip = USDZArchive.pack(files)
        var from = 0
        for file in files {
            #expect(zip[from..<(from + 4)] == Data([0x50, 0x4B, 3, 4]))
            let extra = Int(zip[from + 28]) | Int(zip[from + 29]) << 8
            let start = from + 30 + file.name.utf8.count + extra
            #expect(start % 64 == 0)
            #expect(zip[start..<(start + file.data.count)] == file.data)
            from = start + file.data.count
        }
    }

    @Test("The checksum is the standard one")
    func checksum() { #expect(CRC32.of(Data("123456789".utf8)) == 0xCBF4_3926) }

    @Test("A GLB's lengths, offsets and counts agree with its bytes")
    func glb() throws {
        let model = try pot(), data = try ModelWriter.encode(model, as: .glb)
        func word(_ at: Int) -> Int { (0..<4).reduce(0) { $0 | Int(data[at + $1]) << (8 * $1) } }
        #expect(data.prefix(4) == Data("glTF".utf8) && word(4) == 2 && word(8) == data.count)
        let length = word(12), json = try #require(try JSONSerialization.jsonObject(with: data[20..<(20 + length)]) as? [String: Any])
        let binary = word(20 + length)
        #expect(20 + length + 8 + binary == data.count)
        let views = try #require(json["bufferViews"] as? [[String: Any]]), accessors = try #require(json["accessors"] as? [[String: Any]])
        for view in views { #expect((view["byteOffset"] as! Int) % 4 == 0 && (view["byteOffset"] as! Int) + (view["byteLength"] as! Int) <= binary) }
        for accessor in accessors {
            let size = ["VEC3": 12, "VEC2": 8, "SCALAR": 4][accessor["type"] as! String]!
            #expect((accessor["count"] as! Int) * size == views[accessor["bufferView"] as! Int]["byteLength"] as! Int)
        }
        #expect((json["meshes"] as? [Any])?.count == model.parts.count)
    }

    @Test("An STL is millimetres with Z up, and Model I/O reads it")
    func stl() throws {
        let model = try pot(), file = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).stl")
        defer { try? FileManager.default.removeItem(at: file) }
        try ModelWriter.write(model, to: file)
        let facts = try ModelInspector.facts(of: file)
        #expect(abs(facts.size[2] - 150) < 0.5, "\(facts.size)")
        #expect(facts.triangles == model.triangleCount)
    }

    @Test("A name USD would refuse is made safe", arguments: [("My pot 2", "My_pot_2"), ("2 pots", "_2_pots"), ("лампа", "Model"), ("", "Model"), ("a\"b}", "a_b_")])
    func names(given: String, safe: String) { #expect(USDEncoding.identifier(given) == safe) }

    @Test("An ending that is not a model format is refused")
    func ending() throws {
        let model = try pot()
        #expect(throws: Photo3DError.self) { try ModelWriter.write(model, to: FileManager.default.temporaryDirectory.appendingPathComponent("pot.fbx")) }
    }

    @Test("A preview shows the model in all six views")
    func preview() throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).usdz")
        defer { try? FileManager.default.removeItem(at: file) }
        try ModelWriter.write(try pot(), to: file)
        let sheet = try PhotoReader.pixels(of: try ModelInspector.sheet(of: file, cell: 120))
        #expect(sheet.width == 360 && sheet.height == 240)
        for n in 0..<6 {
            let x = n % 3 * 120 + 60, y = n / 3 * 120 + 60, at = (y * sheet.width + x) * 4
            #expect(sheet.rgba[at] != sheet.rgba[0] || sheet.rgba[at + 1] != sheet.rgba[1], "view \(n) is empty in the middle")
        }
    }
}
