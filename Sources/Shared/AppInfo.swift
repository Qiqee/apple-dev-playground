import Foundation
#if canImport(Darwin)
import Darwin
#endif
#if os(iOS)
import UIKit
#endif
#if os(watchOS)
import WatchKit
#endif

/// 共享的运行时环境信息，用于在界面中展示真实设备/系统信息。
public struct AppInfo: Sendable {
    public let appName: String
    public let version: String
    public let buildNumber: String
    public let osName: String
    public let osVersion: String
    public let cpuArchitecture: String

    public init(
        appName: String = "Apple Dev Playground",
        version: String? = nil,
        buildNumber: String? = nil,
        osName: String? = nil,
        osVersion: String? = nil,
        cpuArchitecture: String? = nil
    ) {
        let info = Bundle.main.infoDictionary
        self.appName = appName
        self.version = version ?? (info?["CFBundleShortVersionString"] as? String ?? "1.0.0")
        self.buildNumber = buildNumber ?? (info?["CFBundleVersion"] as? String ?? "1")
        #if os(macOS)
        self.osName = osName ?? "macOS"
        self.osVersion = osVersion ?? ProcessInfo.processInfo.operatingSystemVersionString
        #elseif os(iOS)
        self.osName = osName ?? UIDevice.current.systemName
        self.osVersion = osVersion ?? UIDevice.current.systemVersion
        #elseif os(watchOS)
        self.osName = osName ?? "watchOS"
        self.osVersion = osVersion ?? WKInterfaceDevice.current().systemVersion
        #else
        self.osName = osName ?? "Apple Platform"
        self.osVersion = osVersion ?? "unknown"
        #endif
        #if canImport(Darwin)
        var sysinfo = utsname()
        let result = uname(&sysinfo)
        let machineBuffer = sysinfo.machine
        let machine = withUnsafePointer(to: machineBuffer) { ptr in
            ptr.withMemoryRebound(to: CChar.self, capacity: MemoryLayout.size(ofValue: machineBuffer)) { cptr in
                String(cString: cptr)
            }
        }
        self.cpuArchitecture = cpuArchitecture ?? (result == 0 ? machine : "unknown")
        #else
        self.cpuArchitecture = cpuArchitecture ?? "unknown"
        #endif
    }
}
