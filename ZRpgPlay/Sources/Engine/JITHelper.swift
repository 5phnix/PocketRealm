import Foundation
import UIKit

enum JITHelper {
    private static let csOpsStatus: UInt32 = 0
    private static let csDebugged: UInt32 = 0x10000000

    static let stikJITReleaseURL = URL(string: "https://github.com/StephenDev0/StikJIT/releases/latest")!

    /// Read-only check of the current process's CS_DEBUGGED flag via libSystem's csops.
    static var isJITEnabled: Bool {
        typealias CSOpsFunc = @convention(c) (pid_t, UInt32, UnsafeMutableRawPointer?, Int) -> Int32
        guard let handle = dlopen(nil, RTLD_NOW),
              let sym = dlsym(handle, "csops") else {
            return false
        }
        let csops = unsafeBitCast(sym, to: CSOpsFunc.self)
        var flags: UInt32 = 0
        let rc = csops(getpid(), csOpsStatus, &flags, MemoryLayout<UInt32>.size)
        return rc == 0 && (flags & csDebugged) != 0
    }

    @MainActor
    static var isStikJITInstalled: Bool {
        guard let url = URL(string: "stikjit://") else { return false }
        return UIApplication.shared.canOpenURL(url)
    }

    @MainActor
    static func launchStikJIT() {
        let bundleID = Bundle.main.bundleIdentifier ?? "com.pocketrealm.app"
        let encoded = bundleID.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? bundleID
        if let url = URL(string: "stikjit://enable-jit?bundle-id=\(encoded)") {
            UIApplication.shared.open(url)
        }
    }
}
