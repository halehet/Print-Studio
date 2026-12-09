import Foundation
import CoreGraphics
import Testing
@testable import PrintStudio

@Suite(.serialized)
struct PrintStudioTests {
    @Test func metricPaperDimensionsAndDefault() {
        #expect(SheetSize.defaultSheet.id == "a4")
        #expect(Set(SheetSize.all.map(\.id)) == ["10x15", "a5", "a4", "a3", "a3plus"])
        let expected = ["10x15": (10.16, 15.24), "a5": (14.8, 21.0),
                        "a4": (21.0, 29.7), "a3": (29.7, 42.0), "a3plus": (32.9, 48.3)]
        for sheet in SheetSize.all {
            let size = expected[sheet.id]!
            #expect(abs(Metric.cm(fromPoints: sheet.paperW) - size.0) < 0.01)
            #expect(abs(Metric.cm(fromPoints: sheet.paperH) - size.1) < 0.01)
        }
        #expect(abs(Metric.points(fromCM: 2.54) - 72) < 0.000001)
    }

    @Test func customSizeAndBorderInCentimeters() {
        let layout = LayoutEngine.compute(sheet: .defaultSheet, mode: .custom, orientation: .portrait,
            pixels: CGSize(width: 3000, height: 2000), dpi: 300, borderInches: 1 / Metric.cmPerInch,
            customScale: 18 / (10 * Metric.cmPerInch), hAlign: .center, vAlign: .middle,
            half: .top, cropMarks: false)
        #expect(abs(Metric.cm(fromPoints: layout.rect.width) - 18) < 0.000001)
        #expect(abs(Metric.cm(fromPoints: layout.rect.height) - 12) < 0.000001)
        #expect(abs(Metric.cm(fromPoints: layout.trim.width) - 20) < 0.000001)
        #expect(abs(Metric.cm(fromPoints: layout.trim.height) - 14) < 0.000001)
        #expect(abs(Metric.cm(fromPoints: LayoutEngine.halfGap) - 1.27) < 0.000001)
    }

    @Test func fitAndHalfLayoutsStayInsideEverySheet() {
        for sheet in SheetSize.all {
            for orientation in [PaperOrientation.portrait, .landscape] {
                for mode in [LayoutMode.fit, .half] {
                    for half in HalfPosition.allCases {
                        let l = LayoutEngine.compute(sheet: sheet, mode: mode, orientation: orientation,
                            pixels: CGSize(width: 6000, height: 4000), dpi: 300, borderInches: 0.2,
                            customScale: 1, hAlign: .center, vAlign: .middle, half: half, cropMarks: true)
                        #expect(l.rect.width > 0 && l.rect.height > 0)
                        #expect(l.trim.minX >= sheet.margin - 0.001)
                        #expect(l.trim.minY >= sheet.margin - 0.001)
                        #expect(l.trim.maxX <= l.pageW - sheet.margin + 0.001)
                        #expect(l.trim.maxY <= l.pageH - sheet.margin + 0.001)
                    }
                }
            }
        }
    }

    @Test func a5CannotCreateBorderlessOrFrontFeedJob() throws {
        let a5 = SheetSize.all.first { $0.id == "a5" }!
        let l = LayoutEngine.compute(sheet: a5, mode: .bleed, orientation: .portrait,
            pixels: CGSize(width: 1000, height: 1500), dpi: 300, borderInches: 0,
            customScale: 1, hAlign: .center, vAlign: .middle, half: .top, cropMarks: false)
        #expect(!l.bleed)
        #expect(l.canvasW == a5.paperW)
        #expect(l.rect.minX >= a5.margin)
        #expect(throws: (any Error).self) { try options(a5, bleed: true) }
        #expect(throws: (any Error).self) { try options(a5, front: true) }
        #expect(throws: (any Error).self) { try options(SheetSize.all[0], front: true) }
    }

    @Test func queueSelectionRejectsAirPrintEvenWhenPreferred() {
        let airPrint = P700Driver(contents: "*ModelName: \"EPSON SC-P700 Series\"\n*NickName: \"AirPrint\"")
        let epson = P700Driver(contents: "*ModelName: \"EPSON SC-P700 Series\"\n*EPIJ_CMat 3/Off: \"\"\n*EPIJ_Medi 13/Glossy: \"\"")
        #expect(!airPrint.isCompatible)
        #expect(epson.isCompatible)
        let drivers = ["AirPrint": airPrint, "Studio_USB": epson]
        let selected = Spooler.selectQueue("AirPrint", from: ["AirPrint", "Studio_USB"]) {
            drivers[$0]?.isCompatible == true
        }
        #expect(selected == "Studio_USB")
        let missing = Spooler.selectQueue("Missing", from: ["AirPrint"]) { drivers[$0]?.isCompatible == true }
        #expect(missing == nil)
        #expect(throws: (any Error).self) { try airPrint.validate(options: [("EPIJ_CMat", "3")]) }
        #expect(throws: (any Error).self) { try epson.validate(options: [("EPIJ_Medi", "invalid")]) }
    }

    @Test(.enabled(if: FileManager.default.fileExists(atPath: "/etc/cups/ppd/EPSON_SC_P700_Series_USB.ppd"),
                   "Requires the installed Epson P700 USB driver"))
    func installedP700DriverAgreesWithAllPrintOptionsAndPDFSizes() throws {
        let ppd = try String(contentsOfFile: "/etc/cups/ppd/EPSON_SC_P700_Series_USB.ppd", encoding: .utf8)
        let driver = P700Driver(contents: ppd)
        #expect(driver.isCompatible)
        for sheet in SheetSize.all {
            for bleed in [false, true] where !bleed || sheet.supportsBorderless {
                for front in [false, true] where !front || sheet.supportsFrontFeed {
                    for quality in PrintQuality.allCases {
                        for media in P700.mediaTypes {
                            let settings = try options(sheet, bleed: bleed, front: front, media: media.code, quality: quality)
                            try driver.validate(options: settings)
                        }
                    }
                    let page = try options(sheet, bleed: bleed, front: front).first { $0.0 == "PageSize" }!.1
                    let pattern = #"(?m)^\*PaperDimension "# + NSRegularExpression.escapedPattern(for: page)
                        + #"[/\:][^\n]*?"([0-9.]+) ([0-9.]+)""#
                    let regex = try NSRegularExpression(pattern: pattern)
                    let match = try #require(regex.firstMatch(in: ppd, range: NSRange(ppd.startIndex..., in: ppd)))
                    let w = Double((ppd as NSString).substring(with: match.range(at: 1)))!
                    let h = Double((ppd as NSString).substring(with: match.range(at: 2)))!
                    #expect(abs(w - (bleed ? sheet.bleedW : sheet.paperW)) < 0.001)
                    #expect(abs(h - (bleed ? sheet.bleedH : sheet.paperH)) < 0.001)
                }
            }
        }
    }

    @Test func usbGuardRequiresMatchingConnectedPrinter() throws {
        let usb = "usb://EPSON/SC-P700%20Series?serial=TEST123"
        let matching: [String: Any] = ["idVendor": 0x04b8, "USB Product Name": "EPSON SC-P700 Series",
                                       "USB Serial Number": "TEST123"]
        try USBPrintGuard.validate(deviceURI: usb, devices: [matching])
        #expect(throws: (any Error).self) { try USBPrintGuard.validate(deviceURI: usb, devices: []) }
        for (key, wrong) in [("USB Serial Number", "OTHER123"), ("USB Product Name", "SC-P900 Series"),
                             ("USB Product Name", "SC-P7000 Series")] {
            var other = matching
            other[key] = wrong
            #expect(throws: (any Error).self) { try USBPrintGuard.validate(deviceURI: usb, devices: [other]) }
        }
        var otherVendor = matching
        otherVendor["idVendor"] = 0x1234
        #expect(throws: (any Error).self) { try USBPrintGuard.validate(deviceURI: usb, devices: [otherVendor]) }
        var normalized = matching
        normalized["USB Serial Number"] = "test+123"
        try USBPrintGuard.validate(deviceURI: usb, devices: [normalized])
        for invalid in ["ipp://printer.local/ipp/print", "dnssd://EPSON%20SC-P700._ipp._tcp.local/",
                        "socket://printer.local", "usb://EPSON/SC-P700%20Series",
                        "usb://EPSON/SC-P700%20Series?serial=+", "usb://EPSON/SC-P900%20Series?serial=TEST123"] {
            #expect(throws: (any Error).self) { try USBPrintGuard.validate(deviceURI: invalid, devices: [matching]) }
        }
    }

    @Test func queueSelectionRejectsNetworkEvenWithEpsonDriver() {
        let uris = ["P700_USB": "usb://EPSON/SC-P700%20Series?serial=TEST123",
                    "P700_WiFi": "ipp://printer.local/ipp/print",
                    "Misleading_USB_Name": "dnssd://EPSON._ipp._tcp.local/"]
        let selected = Spooler.selectQueue("P700_WiFi", from: ["P700_WiFi", "Misleading_USB_Name", "P700_USB"]) {
            USBPrinterTarget(deviceURI: uris[$0]!) != nil
        }
        #expect(selected == "P700_USB")
        #expect(Spooler.selectQueue("P700_WiFi", from: ["P700_WiFi", "Misleading_USB_Name"]) {
            USBPrinterTarget(deviceURI: uris[$0]!) != nil
        } == nil)
    }

    @Test func p700ProfilesAndEuropeanMediaNames() {
        #expect(ProfileScanner.isP700Profile("HFA_EpsSC-P700_MK_PhotoRag.icc"))
        #expect(ProfileScanner.isP700Profile("Epson_SC-P900_700_EpsonPremiumGlossy.icc"))
        #expect(!ProfileScanner.isP700Profile("Epson_SC-P7000.icc"))
        #expect(!ProfileScanner.isP700Profile("cifa_p900_ragphot310_m_bk.icc"))
        #expect(PaperCatalog.guessMedia(for: "Epson_SC-P900_700_EpsonPremiumGlossy.icc") == "13")
        #expect(PaperCatalog.guessMedia(for: "Epson_SC-P900_700_EpsonPremiumSemigloss.icc") == "15")
        #expect(PaperCatalog.guessMedia(for: "Epson_SC-P900_700_ArchivalMattePaper.icc") == "14")
        #expect(PaperCatalog.guessMedia(for: "Awagami_Shiramine_Postcard_P700_VFA.icc") == "53")
        let profiles = ProfileScanner.printerProfiles()
        if FileManager.default.fileExists(atPath: "/etc/cups/ppd/EPSON_SC_P700_Series_USB.ppd") {
            #expect(profiles.contains { $0.lastPathComponent == "Epson_SC-P900_700_EpsonPremiumGlossy.icc" })
        }
        for url in profiles where url.path.hasPrefix("/Library/Printers/EPSON/") {
            #expect(ProfileScanner.isP700Profile(url.lastPathComponent))
        }
    }

    private func options(_ sheet: SheetSize, bleed: Bool = false, front: Bool = false,
                         media: String = "13", quality: PrintQuality = .max) throws -> [(String, String)] {
        try Spooler.driverOptions(sheet: sheet, bleed: bleed, mediaCode: media, frontFeed: front,
            overcoat: false, glossSmooth: false, bottomEdge: false, highSpeed: true, quality: quality)
    }
}
