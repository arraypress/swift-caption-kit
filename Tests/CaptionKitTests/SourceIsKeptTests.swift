//
//  SourceIsKeptTests.swift
//  CaptionKitTests
//
//  Created by David Sherlock on 2027.
//
//  Every export replaces its output, and removed it first. When the output
//  was the recording itself the footage was gone, and two of the four then
//  failed for want of it. So each is run onto its own source, which has to
//  be there afterwards, byte for byte.
//

import AVFoundation
import Foundation
import Testing
@testable import CaptionCore
@testable import CaptionKit

@Suite("An export never replaces its source")
struct SourceIsKeptTests {

    private func clip() async throws -> URL {
        try await writeVideo(width: 64, height: 64, frames: 30, alpha: false) { context, index in
            context.setFillColor(CGColor(red: Double(index) / 30, green: 0.5, blue: 0.2, alpha: 1))
            context.fill(CGRect(x: 0, y: 0, width: 64, height: 64))
        }
    }

    private func document(_ clip: URL?) -> CaptionDocument {
        var document = CaptionDocument(videoURL: clip, renderConfig: RenderConfig(width: 64, height: 64))
        document.videoDuration = 1
        return document
    }

    /// Runs `export` and expects it to refuse `clip`, leaving it as it was.
    private func refuses(_ clip: URL, _ name: String, _ export: () async throws -> Void) async throws {
        let before = try Data(contentsOf: clip)
        do {
            try await export()
            Issue.record("\(name): expected a refusal")
        } catch ExportError.outputIsSource(let url) {
            #expect(url == clip, "\(name)")
        }
        #expect((try? Data(contentsOf: clip)) == before, "\(name): the source must survive")
    }

    @Test("Captions, an overlay, a clip and a splice all refuse it")
    func everyExportRefuses() async throws {
        let clip = try await clip()
        defer { try? FileManager.default.removeItem(at: clip.deletingLastPathComponent()) }
        try await refuses(clip, "captions") { try await CaptionExporter.export(document: document(clip), to: clip) }
        // The overlay never reads the video, so it used to replace it and report success.
        try await refuses(clip, "overlay") { try await OverlayExporter(document: document(clip), outputURL: clip).run() }
        try await refuses(clip, "clip") { _ = try await Clipper.cut(.init(start: 0, end: 0.5), from: clip, to: clip) }
        try await refuses(clip, "splice") { _ = try await Splicer.keep([Cut(start: 0, end: 0.5)], of: clip, to: clip) }
    }

    @Test("The same file by another name is still the source")
    func otherSpellings() async throws {
        let clip = try await clip(), folder = clip.deletingLastPathComponent()
        defer { try? FileManager.default.removeItem(at: folder) }
        let link = folder.appendingPathComponent("link.mov")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: clip)
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("sub"), withIntermediateDirectories: true)
        var spellings = [link, folder.appendingPathComponent("sub/../clip.mov")]
        // On a disk that ignores case, which most are.
        let shouted = folder.appendingPathComponent("CLIP.MOV")
        if FileManager.default.fileExists(atPath: shouted.path) { spellings.append(shouted) }
        for output in spellings {
            try await refuses(clip, output.lastPathComponent) { _ = try await Clipper.cut(.init(start: 0, end: 0.5), from: clip, to: output) }
        }
    }

    @Test("Any other file is replaced, and a timeline with no video can be written")
    func anotherFileIsReplaced() async throws {
        let clip = try await clip(), output = clip.deletingLastPathComponent().appendingPathComponent("out.mov")
        defer { try? FileManager.default.removeItem(at: clip.deletingLastPathComponent()) }
        for source in [clip, nil] {
            try Data("old".utf8).write(to: output)
            try await OverlayExporter(document: document(source), outputURL: output).run()
            #expect(try await !AVURLAsset(url: output).loadTracks(withMediaType: .video).isEmpty)
        }
        #expect("\(ExportError.outputIsSource(clip).localizedDescription)".contains("clip.mov"))
    }
}
