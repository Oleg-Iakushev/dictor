import AVFoundation
import DictorCore
import Foundation

func permissionsTests() -> [TestCase] {
    [
        TestCase(name: "PermissionsTests.freshInstallDoesNotResetTCC") {
            let decision = Permissions.decideStaleTCCReset(
                previousFingerprint: nil,
                hasPriorAppLaunch: false,
                currentFingerprint: "1.2.1|1.2.1|1000",
                hasAccessibility: false,
                microphoneStatus: .notDetermined
            )
            try expectEqual(decision, TCCResetDecision(resetAccessibility: false, resetMicrophone: false))
        },
        TestCase(name: "PermissionsTests.sameBuildDoesNotResetTCC") {
            let decision = Permissions.decideStaleTCCReset(
                previousFingerprint: "1.2.1|1.2.1|1000",
                hasPriorAppLaunch: true,
                currentFingerprint: "1.2.1|1.2.1|1000",
                hasAccessibility: false,
                microphoneStatus: .denied
            )
            try expectEqual(decision, TCCResetDecision(resetAccessibility: false, resetMicrophone: false))
        },
        TestCase(name: "PermissionsTests.updatedBuildResetsOnlyMissingPermissions") {
            let d1 = Permissions.decideStaleTCCReset(
                previousFingerprint: "1.2.0|1.2.0|1000",
                hasPriorAppLaunch: true,
                currentFingerprint: "1.2.1|1.2.1|2000",
                hasAccessibility: false,
                microphoneStatus: .authorized
            )
            try expectEqual(d1, TCCResetDecision(resetAccessibility: true, resetMicrophone: false))

            let d2 = Permissions.decideStaleTCCReset(
                previousFingerprint: "1.2.0|1.2.0|1000",
                hasPriorAppLaunch: true,
                currentFingerprint: "1.2.1|1.2.1|2000",
                hasAccessibility: true,
                microphoneStatus: .authorized
            )
            try expectEqual(d2, TCCResetDecision(resetAccessibility: false, resetMicrophone: false))

            let d3 = Permissions.decideStaleTCCReset(
                previousFingerprint: "1.2.0|1.2.0|1000",
                hasPriorAppLaunch: true,
                currentFingerprint: "1.2.1|1.2.1|2000",
                hasAccessibility: false,
                microphoneStatus: .denied
            )
            try expectEqual(d3, TCCResetDecision(resetAccessibility: true, resetMicrophone: true))
        },
        TestCase(name: "PermissionsTests.upgradeFromPreFingerprintVersionTriggersResetOnce") {
            let decision = Permissions.decideStaleTCCReset(
                previousFingerprint: nil,
                hasPriorAppLaunch: true,
                currentFingerprint: "1.2.1|1.2.1|2000",
                hasAccessibility: false,
                microphoneStatus: .authorized
            )
            try expectEqual(decision, TCCResetDecision(resetAccessibility: true, resetMicrophone: false))
        }
    ]
}
