// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit

struct ClipboardHistoryImageEditorTests {
    class Fixture {
        var hidden = false
        func hideHistoryWindow() { hidden = true }
    }
    enum ClipboardImageStore { static var directory: URL? }
    enum AppFeature {
        static let screenshot = Availability()
        struct Availability { let isAvailable = true }
    }
    enum NSSound {
        static var failures = 0
        static func beep() { failures += 1 }
    }
    final class AppDelegate: NSObject, NSApplicationDelegate {
        func closePopover() {}
    }
    final class NotchService {
        static let shared = NotchService()
        func perform(_ action: @escaping () -> Void) { action() }
    }
    enum ScreenshotSelectionController {
        struct Capture {
            let image: CGImage
            let scale: CGFloat
            let anchorRect: CGRect
            var sourceFormat: MediaImageFormat = .png
        }
    }
    final class ScreenshotService {
        typealias ScreenshotSelectionController = ClipboardHistoryImageEditorTests.ScreenshotSelectionController
        static let shared = ScreenshotService()
        var capture: ScreenshotSelectionController.Capture?
        var openedOnMain = false
        func openEditor(with capture: ScreenshotSelectionController.Capture) {
            self.capture = capture
            openedOnMain = Thread.isMainThread
        }
    }
    private static func pump(until done: () -> Bool) {
        let deadline = Date(timeIntervalSinceNow: 2)
        while !done(), Date() < deadline {
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.005))
        }
    }

    static func run(_ suite: TestSuite) {
        _ = NSApplication.shared
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 960, pixelsHigh: 640,
                                          bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
                                          isPlanar: false, colorSpaceName: .deviceRGB,
                                          bytesPerRow: 0, bitsPerPixel: 0)!
            bitmap.setColor(NSColor(deviceRed: 1, green: 0, blue: 0, alpha: 1), atX: 0, y: 0)
            try bitmap.representation(using: .png, properties: [:])!.write(
                to: directory.appendingPathComponent("older.png"))
            let entry = ClipboardHistoryEntry(text: "", copiedAt: .distantPast, kind: .image,
                                               imageFile: "older.png", imageWidth: 960, imageHeight: 640)
            ClipboardImageStore.directory = directory
            let source = directory.appendingPathComponent("older.png")
            let copied = ClipboardPreviewSupport.temporaryCopy(of: source, created: entry.copiedAt)
            suite.expect(copied != nil && copied != source
                         && FileManager.default.contentsEqual(atPath: copied!.path, andPath: source.path),
                         "Open in Preview hands Preview a separate copy of the stored image")
            let second = ClipboardPreviewSupport.temporaryCopy(of: source, created: entry.copiedAt)
            suite.expect(second != nil && second != copied,
                         "opening the same image twice never overwrites the first copy")
            suite.expect(ClipboardPreviewSupport.temporaryCopy(
                            of: directory.appendingPathComponent("missing.png"), created: .now) == nil,
                         "a missing stored image yields no copy")
            for url in [copied, second].compactMap({ $0 }) { try? FileManager.default.removeItem(at: url) }
            suite.expect(ClipboardPreviewSupport.isNewFromClipboard(commandCharacter: "N", modifierMask: 0),
                         "Open in Preview presses Preview's ⌘N, New from Clipboard, so ⌘S asks where to save")
            suite.expect(!ClipboardPreviewSupport.isNewFromClipboard(commandCharacter: "N", modifierMask: 1)
                         && !ClipboardPreviewSupport.isNewFromClipboard(commandCharacter: "O", modifierMask: 0)
                         && !ClipboardPreviewSupport.isNewFromClipboard(commandCharacter: nil, modifierMask: 0),
                         "no other Preview command is mistaken for New from Clipboard")
            let image = ClipboardHistoryImageSupport.editorImage(for: entry, directory: directory)
            var rect = CGRect(origin: .zero, size: image?.size ?? .zero)
            let original = image?.cgImage(forProposedRect: &rect, context: nil, hints: nil)
            suite.expect(original?.width == 960 && original?.height == 640,
                         "editing an older entry loads the stored original beyond thumbnail resolution")
            let pixel = CGContext(data: nil, width: 1, height: 1, bitsPerComponent: 8,
                                  bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            if let corner = original?.cropping(to: CGRect(x: 0, y: 0, width: 1, height: 1)) {
                pixel.draw(corner, in: CGRect(x: 0, y: 0, width: 1, height: 1))
            }
            let bytes = pixel.data!.assumingMemoryBound(to: UInt8.self)
            suite.expect(bytes[0] == 255 && bytes[1] == 0 && bytes[2] == 0 && bytes[3] == 255,
                         "the editor receives the selected historical image pixels")
            try FileManager.default.removeItem(at: directory.appendingPathComponent("older.png"))
            suite.expect(ClipboardHistoryImageSupport.editorImage(for: entry, directory: directory) == nil,
                         "a removed historical image cannot fall back to the current clipboard")
            try Data("not an image".utf8).write(to: directory.appendingPathComponent("older.png"))
            suite.expect(ClipboardHistoryImageSupport.editorImage(for: entry, directory: directory) == nil,
                         "a corrupt stored image is rejected")
            for unsupported in [ClipboardHistoryEntry(text: "plain text"),
                                ClipboardHistoryEntry(text: "", kind: .files, filePaths: ["older.png"]),
                                ClipboardHistoryEntry(text: "", kind: .image),
                                ClipboardHistoryEntry(text: "", kind: .image, imageFile: "../older.png")] {
                suite.expect(ClipboardHistoryImageSupport.editorImage(for: unsupported, directory: directory) == nil,
                             "only a named image inside the history store can be edited")
            }
        } catch {
            suite.expect(false, "history image editor fixture: \(error)")
        }
    }
}
