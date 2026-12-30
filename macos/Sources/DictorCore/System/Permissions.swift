import AppKit
import ApplicationServices
import AVFoundation
import Foundation

public struct TCCResetDecision: Equatable, Sendable {
    public let resetAccessibility: Bool
    public let resetMicrophone: Bool

    public init(resetAccessibility: Bool, resetMicrophone: Bool) {
        self.resetAccessibility = resetAccessibility
        self.resetMicrophone = resetMicrophone
    }
}

public enum Permissions {
    public static func isAccessibilityTrusted(prompt: Bool = false) -> Bool {
        let options = ["AXTrustedCheckOptionPrompt": prompt] as CFDictionary
        return AXIsProcessTrustedWithOptions(options)
    }

    public static func microphoneStatus() -> AVAuthorizationStatus {
        AVCaptureDevice.authorizationStatus(for: .audio)
    }

    public static func requestMicrophone() async -> Bool {
        await AVCaptureDevice.requestAccess(for: .audio)
    }

    /// Computes a stable fingerprint for the current app binary so we can detect
    /// when an ad-hoc signed app was replaced by an update (which invalidates its CDHash in TCC).
    public static func currentBuildFingerprint(bundle: Bundle = .main) -> String {
        let shortVersion = bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
        let buildVersion = bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "0"
        var mtime = "0"
        if let execURL = bundle.executableURL,
           let attrs = try? FileManager.default.attributesOfItem(atPath: execURL.path),
           let modDate = attrs[.modificationDate] as? Date {
            mtime = String(Int(modDate.timeIntervalSince1970))
        }
        return "\(shortVersion)|\(buildVersion)|\(mtime)"
    }

    /// Pure domain decision: only clear stale TCC entries once when the app binary changed
    /// and the corresponding permission is currently not granted.
    public static func decideStaleTCCReset(
        previousFingerprint: String?,
        hasPriorAppLaunch: Bool,
        currentFingerprint: String,
        hasAccessibility: Bool,
        microphoneStatus: AVAuthorizationStatus
    ) -> TCCResetDecision {
        let binaryChanged: Bool
        if let previous = previousFingerprint {
            binaryChanged = (previous != currentFingerprint)
        } else {
            binaryChanged = hasPriorAppLaunch
        }

        guard binaryChanged else {
            return TCCResetDecision(resetAccessibility: false, resetMicrophone: false)
        }

        return TCCResetDecision(
            resetAccessibility: !hasAccessibility,
            resetMicrophone: microphoneStatus != .authorized
        )
    }

    /// Resets a stale TCC entry for this app's own bundle ID via macOS's standard `tccutil`
    /// so the user does not have to manually delete the dead entry with "−" after an update.
    @discardableResult
    public static func resetTCC(service: String, bundleIdentifier: String) -> Bool {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/tccutil")
        process.arguments = ["reset", service, bundleIdentifier]
        process.standardOutput = Pipe()
        process.standardError = Pipe()
        do {
            try process.run()
            process.waitUntilExit()
            return process.terminationStatus == 0
        } catch {
            return false
        }
    }

    @MainActor
    public static func openAccessibilitySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    @MainActor
    public static func openMicrophoneSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone") {
            NSWorkspace.shared.open(url)
        }
    }
}
