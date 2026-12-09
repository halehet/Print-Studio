import Foundation
import IOKit

/// A queue must name a particular P700 on USB, not just have "USB" in its display name.
struct USBPrinterTarget {
    let serial: String

    init?(deviceURI: String) {
        guard let uri = URLComponents(string: deviceURI),
              uri.scheme?.lowercased() == "usb", uri.host?.lowercased() == "epson",
              Self.isP700Model(uri.path),
              let serial = uri.queryItems?.first(where: { $0.name == "serial" })?.value,
              !Self.normalizedSerial(serial).isEmpty else { return nil }
        self.serial = Self.normalizedSerial(serial)
    }

    static func isP700Model(_ name: String) -> Bool {
        let model = name.lowercased().filter { $0.isLetter || $0.isNumber }
        return ["scp700", "scp700series", "epsonscp700", "epsonscp700series"].contains(model)
    }

    static func normalizedSerial(_ value: String) -> String {
        // Apple's CUPS USB backend strips '+' from USB serial numbers.
        value.replacingOccurrences(of: "+", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    func matches(_ properties: [String: Any]) -> Bool {
        guard (properties["idVendor"] as? NSNumber)?.intValue == 0x04b8,
              let model = properties["USB Product Name"] as? String, Self.isP700Model(model),
              let actualSerial = properties["USB Serial Number"] as? String else { return false }
        return Self.normalizedSerial(actualSerial) == serial
    }
}

enum USBPrintGuard {
    static func deviceURI(queue: String) -> String? {
        guard let output = InkReader.shell("/usr/bin/lpstat", ["-v", queue]),
              let line = output.split(separator: "\n").first,
              let separator = line.range(of: ": ") else { return nil }
        return String(line[separator.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func isUSBQueue(_ queue: String) -> Bool {
        deviceURI(queue: queue).flatMap { USBPrinterTarget(deviceURI: $0) } != nil
    }

    /// Reads the local registry only. Does not open the USB device or send a print job.
    static func connectedDevices() throws -> [[String: Any]] {
        var devices: [[String: Any]] = []
        for className in ["IOUSBHostDevice", "IOUSBDevice"] {
            var iterator: io_iterator_t = 0
            guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching(className), &iterator) == KERN_SUCCESS else {
                throw PipelineError.failed("Could not check the USB connection. Nothing was sent. Reconnect the P700 by USB and try again.")
            }
            defer { IOObjectRelease(iterator) }
            while true {
                let device = IOIteratorNext(iterator)
                if device == 0 { break }
                defer { IOObjectRelease(device) }
                var properties: Unmanaged<CFMutableDictionary>?
                if IORegistryEntryCreateCFProperties(device, &properties, kCFAllocatorDefault, 0) == KERN_SUCCESS,
                   let values = properties?.takeRetainedValue() as? [String: Any] {
                    devices.append(values)
                }
            }
        }
        return devices
    }

    static func validate(deviceURI: String, devices: [[String: Any]]) throws {
        guard let target = USBPrinterTarget(deviceURI: deviceURI) else {
            throw PipelineError.failed("Print Studio requires an Epson P700 USB queue with a device serial number. Wi-Fi and AirPrint queues are blocked.")
        }
        guard devices.contains(where: target.matches) else {
            throw PipelineError.failed("The selected P700 is not connected by USB. Nothing was sent or queued. Connect its USB cable, turn the printer on, and try again.")
        }
    }

    static func requireConnected(queue: String) throws {
        guard let uri = deviceURI(queue: queue) else {
            throw PipelineError.failed("Could not read the P700 USB queue. Nothing was sent. Check the print queue in Advanced.")
        }
        try validate(deviceURI: uri, devices: connectedDevices())
    }
}
