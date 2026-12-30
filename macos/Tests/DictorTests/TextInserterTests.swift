import AppKit
import DictorCore
import Foundation

func textInserterTests() -> [TestCase] {
    [
        TestCase(name: "TextInserterTests.insertsTextTriggersPasteAndRestoresOriginalClipboard") {
            let name = NSPasteboard.Name("dictor.test.restore.\(UUID().uuidString)")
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

            let deadline = CFAbsoluteTimeGetCurrent() + 2.0
            var restored: String?
            while CFAbsoluteTimeGetCurrent() < deadline {
                restored = await MainActor.run { NSPasteboard(name: name).string(forType: .string) }
                if restored == "original value" { break }
                try await Task.sleep(nanoseconds: 20_000_000)
            }
            try expectEqual(restored, "original value")
        },
        TestCase(name: "TextInserterTests.doesNotOverwriteClipboardIfUserCopiedDuringRestoreWindow") {
            let name = NSPasteboard.Name("dictor.test.race.\(UUID().uuidString)")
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
            try await Task.sleep(nanoseconds: 250_000_000)
            let finalValue = await MainActor.run {
                NSPasteboard(name: name).string(forType: .string)
            }
            try expectEqual(finalValue, "user-copied")
        },
        TestCase(name: "TextInserterTests.backToBackInsertionsRestoreOriginalUserClipboard") {
            let name = NSPasteboard.Name("dictor.test.backtoback.\(UUID().uuidString)")
            await MainActor.run {
                let pb = NSPasteboard(name: name)
                pb.clearContents()
                pb.setString("original-user-clip", forType: .string)

                let inserter = PasteboardTextInserter(
                    pasteboard: pb,
                    restoreDelay: 0.08,
                    postPaste: {}
                )
                inserter.insert("first dictation")
                inserter.insert("second dictation")
            }

            let deadline = CFAbsoluteTimeGetCurrent() + 2.0
            var restored: String?
            while CFAbsoluteTimeGetCurrent() < deadline {
                restored = await MainActor.run { NSPasteboard(name: name).string(forType: .string) }
                if restored == "original-user-clip" { break }
                try await Task.sleep(nanoseconds: 20_000_000)
            }
            try expectEqual(restored, "original-user-clip")
        }
    ]
}
