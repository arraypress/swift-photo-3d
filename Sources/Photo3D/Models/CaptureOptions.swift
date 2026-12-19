//
//  CaptureOptions.swift
//  Photo3D
//
//  Created by David Sherlock on 2026.
//

/// How to turn a set of photos into a model.
public struct CaptureOptions: Sendable, Equatable {
    public var detail: CaptureDetail
    /// The photos were taken one after the next round the object, as a
    /// video's frames are; matching neighbours is quicker and surer.
    public var ordered: Bool
    /// Look harder for something to match on plain, unpatterned objects.
    public var plain: Bool
    /// Model the object alone, leaving out what it stands on.
    public var objectOnly: Bool
    /// The object's real height, in metres; `nil` keeps the capture's own
    /// scale, which only photos with depth make true to life.
    public var height: Double?

    public init(detail: CaptureDetail = .medium, ordered: Bool = false, plain: Bool = false, objectOnly: Bool = true, height: Double? = nil) {
        self.detail = detail
        self.ordered = ordered
        self.plain = plain
        self.objectOnly = objectOnly
        self.height = height
    }
}
