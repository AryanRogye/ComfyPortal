//
//  HapticManager.swift
//  ComfyPortal
//
//  Created by Aryan Rogye on 11/28/26.
//

import Foundation
import AppKit
import IOKit
import Darwin
import LoggingCore

private typealias MTActuatorCreateFromDeviceIDFn =
@convention(c) (UInt64) -> Unmanaged<CFTypeRef>?

private typealias MTActuatorOpenFn =
@convention(c) (CFTypeRef) -> IOReturn

private typealias MTActuatorActuateFn = @convention(c) (
    _ actuator: CFTypeRef,
    _ pattern: Int32,
    _ unknown1: UInt32,
    _ unknown2: Float32,
    _ unknown3: Float32
) -> IOReturn

private typealias MTActuatorCloseFn =
@convention(c) (CFTypeRef) -> IOReturn

enum HapticPattern: Int32 {
    case back = 1
    case click = 2
    case weak = 3
    case medium = 4
    case weakMedium = 5
    case strong = 6

    var backup: NSHapticFeedbackManager.FeedbackPattern {
        switch self {
        case .back:
                .generic
        case .click:
                .generic
        case .weak:
                .generic
        case .medium:
                .levelChange
        case .weakMedium:
                .levelChange
        case .strong:
                .levelChange
        }
    }
}

@MainActor
final class HapticManager {
    static let shared = HapticManager()

    private struct Session {
        let handle: UnsafeMutableRawPointer
        var deviceID: UInt64
        var actuator: CFTypeRef

        let open: MTActuatorOpenFn
        let actuate: MTActuatorActuateFn
        let close: MTActuatorCloseFn
    }

    private var session: Session?

    private init() {
        loadFramework()
    }

    public func backHaptic() {
        haptic(pattern: .back)
    }

    public func clickHaptic() {
        haptic(pattern: .click)
    }

    public func weakHaptic() {
        haptic(pattern: .weak)
    }

    public func mediumHaptic() {
        haptic(pattern: .medium)
    }

    public func weakMediumHaptic() {
        haptic(pattern: .weakMedium)
    }

    public func strongHaptic() {
        haptic(pattern: .strong)
    }

    private func haptic(pattern: HapticPattern) {
        if session == nil { loadFramework() }

        func backupHaptic() {
            NSHapticFeedbackManager.defaultPerformer.perform(
                pattern.backup,
                performanceTime: .now
            )
        }

        guard var session else {
            backupHaptic()
            return
        }
        if let newID = getMTDeviceID() {
            if session.deviceID != newID {
                /// we need to load a new device id and haptic
                if let actuator = createActuator(deviceID: newID, using: session.handle) {
                    session.deviceID = newID
                    session.actuator = actuator
                    self.session = session
                } else {
                    backupHaptic()
                    return
                }
            }
        } else {
            backupHaptic()
            return
        }

        guard session.open(session.actuator) == kIOReturnSuccess else {
            backupHaptic()
            return
        }

        defer {
            _ = session.close(session.actuator)
        }

        let result = session.actuate(session.actuator, pattern.rawValue, 0, 0, 0)
        if result != kIOReturnSuccess {
            backupHaptic()
        }
    }

    private func loadFramework() {
        guard let handle = dlopen(
            "/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport",
            RTLD_NOW
        ) else {
            LoggingCore.shared.log("Cant Load MultitouchSupport", category: "HapticManager")
            return
        }
        LoggingCore.shared.log("Loaded MultitouchSupport Using Dylib", category: "HapticManager")

        defer {
            if session == nil {
                dlclose(handle)
            }
        }

        guard let deviceID = getMTDeviceID() else {
            LoggingCore.shared.log("Cant Create a DeviceID", category: "HapticManager")
            return
        }

        guard let actuator = createActuator(deviceID: deviceID, using: handle) else {
            LoggingCore.shared.log("Cant Create Actuator", category: "HapticManager")
            return
        }

        guard let open = createOpenActuator(using: handle) else {
            LoggingCore.shared.log("Cant Create Open Actuator", category: "HapticManager")
            return
        }

        guard let actuate = createActuateActuator(using: handle) else {
            LoggingCore.shared.log("Cant Create Actuate Actuator", category: "HapticManager")
            return
        }

        guard let close = createCloseActuator(using: handle) else {
            LoggingCore.shared.log("Cant Create Close Actuator", category: "HapticManager")
            return
        }

        self.session = .init(
            handle: handle,
            deviceID: deviceID,
            actuator: actuator,
            open: open,
            actuate: actuate,
            close: close
        )

        LoggingCore.shared.log("Created A Haptic Session", category: "HapticManager")
    }


    private func createActuator(deviceID: UInt64, using handle: UnsafeMutableRawPointer) -> CFTypeRef? {
        guard let symbol = dlsym(handle, "MTActuatorCreateFromDeviceID") else {
            return nil
        }

        let createActuator = unsafeBitCast(
            symbol,
            to: MTActuatorCreateFromDeviceIDFn.self
        )

        guard let actuator = createActuator(deviceID)?.takeRetainedValue() else {
            print("Failed to create actuator")
            return nil
        }

        return actuator
    }

    private func createFunction<T>(using handle: UnsafeMutableRawPointer, named name: String, for type: T.Type) -> T? {
        guard let symbol = dlsym(handle, name) else {
            return nil
        }

        let function = unsafeBitCast(
            symbol,
            to: type
        )

        return function
    }

    private func createOpenActuator(using handle: UnsafeMutableRawPointer) -> MTActuatorOpenFn? {
        return createFunction(using: handle, named: "MTActuatorOpen", for: MTActuatorOpenFn.self)
    }

    private func createActuateActuator(using handle: UnsafeMutableRawPointer) -> MTActuatorActuateFn? {
        return createFunction(using: handle, named: "MTActuatorActuate", for: MTActuatorActuateFn.self)
    }

    private func createCloseActuator(using handle: UnsafeMutableRawPointer) -> MTActuatorCloseFn? {
        return createFunction(using: handle, named: "MTActuatorClose", for: MTActuatorCloseFn.self)
    }
}

extension HapticManager {
    func getMTDeviceID() -> UInt64? {
        // 1. Target the Multitouch service directly instead of iterating from the root
        guard let matching = IOServiceMatching("AppleMultitouchDevice") else {
            return nil
        }

        var iterator: io_iterator_t = 0
        let result = IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iterator)

        guard result == KERN_SUCCESS else {
            print("IOServiceGetMatchingServices failed with error: \(result)")
            return nil
        }
        defer { IOObjectRelease(iterator) }

        while case let service = IOIteratorNext(iterator), service != 0 {
            defer { IOObjectRelease(service) }

            // 2. Fetch the property from the matching multitouch entry.
            // The key is "Multitouch ID" (see `ioreg -c AppleMultitouchDevice -l`)
            if let property = IORegistryEntryCreateCFProperty(
                service,
                "Multitouch ID" as CFString,
                kCFAllocatorDefault,
                0
            )?.takeRetainedValue() {

                // 3. Bridge through NSNumber so signed/unsigned 64-bit mismatches don't fail
                if let number = property as? NSNumber {
                    return number.uint64Value
                }
            }
        }

        return nil
    }
}
