import AppKit
import Foundation
import DictorCore

func textInserterTests() -> [TestCase] {
    [
        TestCase(name: "TextInserterTests.insertsTextTriggersPasteAndRestoresOriginalClipboard") {
            let name = NSPasteboard.Name("tinyvoice.test.restore.\(UUID().uuidString)")
            try await MainActor.run {
                let pb = NSPasteboard(name: name)
                pb.clearContents()
                pb.setString("original value", forType: .string)

                var sawTextDuringPaste: String?
                var sawTransientMarker = false
                let inserter = PasteboardTextInserter(
                    pasteboard: pb,
                    restoreDelay: 0.05,
                    postPaste: {
                        sawTextDuringPaste = pb.string(forType: .string)
                        sawTransientMarker = pb.types?.contains(NSPasteboard.PasteboardType("org.nspasteboard.TransientType")) == true
                    }
                )
                inserter.insert("новый текст")
                try expectEqual(sawTextDuringPaste, "новый текст")
                try expect(sawTransientMarker, "Expected org.nspasteboard.TransientType marker during paste")
            }

            try await Task.sleep(nanoseconds: 120_000_000)

            let restored = await MainActor.run {
                NSPasteboard(name: name).string(forType: .string)
            }
            try expectEqual(restored, "original value")
        },
        TestCase(name: "TextInserterTests.doesNotOverwriteClipboardIfUserCopiedDuringRestoreWindow") {
            let name = NSPasteboard.Name("tinyvoice.test.race.\(UUID().uuidString)")
            await MainActor.run {
                let pb = NSPasteboard(name: name)
                pb.clearContents()
                pb.setString("old", forType: .string)
                let inserter = PasteboardTextInserter(
                    pasteboard: pb,
                    restoreDelay: 0.05,
                    postPaste: {
                        pb.clearContents()
                        pb.setString("user-copied", forType: .string)
                    }
                )
                inserter.insert("dictated")
            }
            try await Task.sleep(nanoseconds: 120_000_000)
            let finalValue = await MainActor.run {
                NSPasteboard(name: name).string(forType: .string)
            }
            try expectEqual(finalValue, "user-copied")
        }
    ]
}
