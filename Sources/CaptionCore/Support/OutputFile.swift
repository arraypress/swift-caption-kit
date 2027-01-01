//
//  OutputFile.swift
//  CaptionCore
//
//  Created by David Sherlock on 2027.
//

import Foundation

/// The file an export writes.
package enum OutputFile {

    /// Makes room for `output`: whatever is there is removed, unless it is `source`.
    ///
    /// Every export here replaces its output, and used to remove it before
    /// reading anything. When the output was the recording itself, that
    /// deleted the footage and then failed for want of it.
    ///
    /// - Parameters:
    ///   - output: Where the result goes.
    ///   - source: The recording it is made from, if there is one.
    /// - Throws: ``ExportError/outputIsSource(_:)``.
    package static func makeRoom(at output: URL, reading source: URL?) throws {
        if let source, isSame(output, source) { throw ExportError.outputIsSource(source) }
        try? FileManager.default.removeItem(at: output)
    }

    /// Whether two paths are one file on the disk, however each is spelled:
    /// a link, another case, a path through `..`.
    static func isSame(_ one: URL, _ other: URL) -> Bool {
        func identity(_ url: URL) -> (any NSObjectProtocol)? {
            // A fresh URL: one that has been asked before answers from its cache.
            try? URL(fileURLWithPath: url.path).resolvingSymlinksInPath()
                .resourceValues(forKeys: [.fileResourceIdentifierKey]).fileResourceIdentifier
        }
        guard let first = identity(one), let second = identity(other) else { return false }
        return first.isEqual(second)
    }
}
