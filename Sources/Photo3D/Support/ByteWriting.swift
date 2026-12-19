//
//  ByteWriting.swift
//  Photo3D
//
//  Created by David Sherlock on 2026.
//

import Foundation

/// Appends numbers to data the way every format here stores them: smallest byte first.
extension Data {
    mutating func add(_ value: UInt16) { Swift.withUnsafeBytes(of: value.littleEndian) { append(contentsOf: $0) } }
    mutating func add(_ value: UInt32) { Swift.withUnsafeBytes(of: value.littleEndian) { append(contentsOf: $0) } }
    mutating func add(_ value: Float) { add(value.bitPattern) }
}
