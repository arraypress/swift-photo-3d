//
//  USDZArchive.swift
//  Photo3D
//
//  Created by David Sherlock on 2026.
//

import Foundation

/// The zip a USDZ is: nothing compressed, and every file's bytes starting
/// on a multiple of 64 so they can be read in place.
enum USDZArchive {

    static func pack(_ files: [(name: String, data: Data)]) -> Data {
        var out = Data(), directory = Data()
        for file in files {
            let name = Data(file.name.utf8), start = UInt32(out.count)
            let shared = description(of: file.data, nameLength: name.count)
            // The extra field is padding: a 4-byte header and that many zeros.
            var padding = (64 - (out.count + 30 + name.count) % 64) % 64
            if padding > 0, padding < 4 { padding += 64 }

            out.add(UInt32(0x0403_4b50))
            out.add(UInt16(20))
            out.append(shared)
            out.add(UInt16(padding))
            out.append(name)
            if padding > 0 {
                out.add(UInt16(0x1986))
                out.add(UInt16(padding - 4))
                out.append(Data(count: padding - 4))
            }
            out.append(file.data)

            directory.add(UInt32(0x0201_4b50))
            directory.add(UInt16(20))
            directory.add(UInt16(20))
            directory.append(shared)
            // No extra field, comment, disk number or attributes.
            directory.append(Data(count: 12))
            directory.add(start)
            directory.append(name)
        }
        let start = UInt32(out.count), count = UInt16(files.count)
        out.append(directory)
        out.add(UInt32(0x0605_4b50))
        out.append(Data(count: 4))
        out.add(count)
        out.add(count)
        out.add(UInt32(directory.count))
        out.add(start)
        out.add(UInt16(0))
        return out
    }

    /// The fields a file's own header and the directory share: stored, dated
    /// 1 January 1980 so the same model is the same bytes, checksum and sizes.
    private static func description(of data: Data, nameLength: Int) -> Data {
        var out = Data(count: 6)
        out.add(UInt16(0x21))
        out.add(CRC32.of(data))
        out.add(UInt32(data.count))
        out.add(UInt32(data.count))
        out.add(UInt16(nameLength))
        return out
    }
}
