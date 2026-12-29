import Foundation
import DictorCore

func audioMathTests() -> [TestCase] {
    [
        TestCase(name: "AudioMathTests.emptyAndSilenceReturnZero") {
            try expectEqual(AudioMath.computeRMS([]), 0)
            try expectEqual(AudioMath.computeRMS([0, 0, 0, 0]), 0)
        },
        TestCase(name: "AudioMathTests.fullScaleAndClamping") {
            let full = AudioMath.computeRMS([1.0, -1.0, 1.0, -1.0])
            try expect(abs(full - 1.0) < 0.0001, "Expected 1.0, got \(full)")

            let half = AudioMath.computeRMS([0.5, -0.5, 0.5, -0.5])
            try expect(abs(half - 0.5) < 0.0001, "Expected 0.5, got \(half)")

            let clipped = AudioMath.computeRMS([2.0, -2.0])
            try expectEqual(clipped, 1.0)
        },
        TestCase(name: "AudioMathTests.normalizedLevelMapsQuietSpeechToVisibleRange") {
            // Silence -> 0
            try expectEqual(AudioMath.normalizedLevel(rms: 0.0), 0.0)
            // Quiet MacBook mic speech (~0.01 RMS = -40 dB) must be clearly visible (> 0.3)
            let quietSpeech = AudioMath.normalizedLevel(rms: 0.01)
            try expect(quietSpeech > 0.30 && quietSpeech < 0.60, "Expected 0.30..0.60 for 0.01 RMS, got \(quietSpeech)")
            // Normal speech (~0.05 RMS = -26 dB) must be high (> 0.6)
            let normalSpeech = AudioMath.normalizedLevel(rms: 0.05)
            try expect(normalSpeech > 0.60 && normalSpeech < 0.90, "Expected 0.60..0.90 for 0.05 RMS, got \(normalSpeech)")
            // Loud speech (~0.25+ RMS) clamps to 1.0
            try expectEqual(AudioMath.normalizedLevel(rms: 0.30), 1.0)
        }
    ]
}
