import Foundation
import CoreGraphics

// MARK: - Epson P700 driver constants (taken from the installed PPD)

struct MediaType: Identifiable, Hashable {
    let code: String
    let name: String
    var id: String { code }
}

enum P700 {
    static let defaultQueue = "EPSON_SC_P700_Series_USB"

    /// EPIJ_Medi codes from the P700 PPD.
    static let mediaTypes: [MediaType] = [
        MediaType(code: "183", name: "Fine Art Matte"),
        MediaType(code: "27", name: "Epson Premium Luster Photo Paper"),
        MediaType(code: "157", name: "Baryta"),
        MediaType(code: "13", name: "Epson Premium Glossy"),
        MediaType(code: "15", name: "Epson Premium Semigloss"),
        MediaType(code: "145", name: "Photo Paper Glossy"),
        MediaType(code: "53", name: "Velvet Fine Art Paper"),
        MediaType(code: "88", name: "UltraSmooth Fine Art Paper"),
        MediaType(code: "17", name: "Watercolor Paper Radiant White"),
        MediaType(code: "181", name: "Washi"),
        MediaType(code: "14", name: "Epson Archival Matte Paper"),
        MediaType(code: "2", name: "Epson Photo Quality Ink Jet"),
        MediaType(code: "153", name: "Canvas Satin"),
        MediaType(code: "155", name: "Canvas Matte"),
        MediaType(code: "106", name: "Proofing Paper White Semimatte"),
        MediaType(code: "0", name: "Plain Paper / Bright White Paper"),
    ]

    static func mediaName(_ code: String) -> String {
        mediaTypes.first(where: { $0.code == code })?.name ?? "Media \(code)"
    }

    /// Pixels per inch the image is resampled to before color conversion.
    static let targetPPI: Double = 360
}

// MARK: - Sheet sizes

enum Metric {
    static let cmPerInch: Double = 2.54
    static let pointsPerCM: Double = 72 / cmPerInch
    static func cm(fromPoints points: Double) -> Double { points / pointsPerCM }
    static func points(fromCM cm: Double) -> Double { cm * pointsPerCM }
}

struct SheetSize: Identifiable {
    let id: String
    let label: String
    let ppdName: String     // PageSize value in the PPD
    let epijSize: String    // EPIJ_Size value
    let paperW: Double      // points, portrait
    let paperH: Double
    let margin: Double      // driver margin on every side, points
    var markScale: Double = 1   // crop mark size relative to the standard marks; smaller sheets get smaller marks
    var supportsBorderless: Bool = true
    var supportsFrontFeed: Bool = true

    /// "Borderless, Retain Size" pages are 14 pt larger than the paper on every side.
    static let bleedExtra: Double = 14

    var bleedW: Double { paperW + 2 * SheetSize.bleedExtra }
    var bleedH: Double { paperH + 2 * SheetSize.bleedExtra }

    static let all: [SheetSize] = [
        // Match the P700 PPD's exact page dimensions, including Epson's nominal 10 × 15 cm preset.
        SheetSize(id: "10x15", label: "10 × 15 cm", ppdName: "EPKG", epijSize: "74",
                  paperW: 288, paperH: 432, margin: 8.4, markScale: 0.5, supportsFrontFeed: false),
        SheetSize(id: "a5", label: "A5 · 14.8 × 21 cm", ppdName: "A5", epijSize: "23",
                  paperW: 419.6, paperH: 595.2, margin: 8.4, markScale: 0.5,
                  supportsBorderless: false, supportsFrontFeed: false),
        SheetSize(id: "a4", label: "A4 · 21 × 29.7 cm", ppdName: "A4", epijSize: "1",
                  paperW: 595.2, paperH: 841.8, margin: 8.4, markScale: 0.75),
        SheetSize(id: "a3", label: "A3 · 29.7 × 42 cm", ppdName: "A3", epijSize: "0",
                  paperW: 841.8, paperH: 1190.6, margin: 8.4),
        SheetSize(id: "a3plus", label: "A3+ · 32.9 × 48.3 cm", ppdName: "EP13x19", epijSize: "10",
                  paperW: 932.6, paperH: 1369.2, margin: 8.4),
    ]

    static var defaultSheet: SheetSize { all.first { $0.id == "a4" }! }
}

// MARK: - Simple enums

enum LayoutMode: String, CaseIterable, Identifiable {
    case fit, bleed, custom, half
    var id: String { rawValue }
    var label: String {
        switch self {
        case .fit: return "Fit"
        case .bleed: return "Full bleed"
        case .custom: return "Custom"
        case .half: return "Half sheet"
        }
    }
}

enum PaperOrientation: String, CaseIterable, Identifiable {
    case auto, portrait, landscape
    var id: String { rawValue }
    var label: String {
        switch self {
        case .auto: return "Auto"
        case .portrait: return "Portrait"
        case .landscape: return "Landscape"
        }
    }
}

enum Intent: String, CaseIterable, Identifiable {
    case relative, perceptual, saturation, absolute
    var id: String { rawValue }
    var label: String {
        switch self {
        case .relative: return "Relative Colorimetric"
        case .perceptual: return "Perceptual"
        case .saturation: return "Saturation"
        case .absolute: return "Absolute Colorimetric"
        }
    }
    /// Little CMS intent codes.
    var cmsCode: Int {
        switch self {
        case .perceptual: return 0
        case .relative: return 1
        case .saturation: return 2
        case .absolute: return 3
        }
    }
}

enum HAlign: String, CaseIterable, Identifiable {
    case left, center, right
    var id: String { rawValue }
    var label: String {
        switch self {
        case .left: return "Left"
        case .center: return "Center"
        case .right: return "Right"
        }
    }
    var factor: Double {
        switch self {
        case .left: return 0
        case .center: return 0.5
        case .right: return 1
        }
    }
}

enum VAlign: String, CaseIterable, Identifiable {
    case top, middle, bottom
    var id: String { rawValue }
    var label: String {
        switch self {
        case .top: return "Top"
        case .middle: return "Middle"
        case .bottom: return "Bottom"
        }
    }
    /// Page coordinates have the origin at the bottom, so top is 1.
    var factor: Double {
        switch self {
        case .top: return 1
        case .middle: return 0.5
        case .bottom: return 0
        }
    }
}

enum HalfPosition: String, CaseIterable, Identifiable {
    case top, bottom, left, right
    var id: String { rawValue }
    var label: String {
        switch self {
        case .top: return "Top"
        case .bottom: return "Bottom"
        case .left: return "Left"
        case .right: return "Right"
        }
    }
}

// MARK: - Crop marks

enum CropMarks {
    static let baseOffset: Double = 4.5     // gap between the image corner and the mark, points
    static let baseLength: Double = 18      // length of each mark, points

    /// How far the marks reach out from the trim corner, points. `scale` comes from the sheet size.
    static func extent(scale: Double) -> Double { (baseOffset + baseLength) * scale }

    /// Eight short line segments, two at every corner of the image, outside the image.
    static func segments(for r: CGRect, scale: Double = 1) -> [(CGPoint, CGPoint)] {
        let o = CGFloat(baseOffset * scale)
        let l = CGFloat(baseLength * scale)
        var segs: [(CGPoint, CGPoint)] = []
        for (cx, dx) in [(r.minX, CGFloat(-1)), (r.maxX, CGFloat(1))] {
            for (cy, dy) in [(r.minY, CGFloat(-1)), (r.maxY, CGFloat(1))] {
                segs.append((CGPoint(x: cx + dx * o, y: cy), CGPoint(x: cx + dx * (o + l), y: cy)))
                segs.append((CGPoint(x: cx, y: cy + dy * o), CGPoint(x: cx, y: cy + dy * (o + l))))
            }
        }
        return segs
    }
}

// MARK: - Layout

struct LayoutResult {
    var canvasW: Double     // physical page sent to the printer (portrait), points
    var canvasH: Double
    var pageW: Double       // the page as you hold it (swapped when landscape)
    var pageH: Double
    var landscape: Bool
    var bleed: Bool
    var margin: Double
    var rect: CGRect        // where the image goes, in page coordinates, origin bottom-left
    var trim: CGRect        // the image plus its white border; crop marks sit at the corners of this
    var otherCell: CGRect?  // the free half in half-sheet mode
    var cropMarks: Bool
    var markScale: Double   // crop mark size for this sheet
}

enum LayoutEngine {
    /// Internally retained in inches for saved-layout compatibility; all controls show centimetres.
    static let maxBorderInches: Double = 0.5
    static let halfGap: Double = 36            // 1.27 cm

    /// Gap between the two prints when crop marks are on: room for both prints' marks, never under 1.27 cm.
    static func halfGapWithMarks(markScale: Double) -> Double {
        max(halfGap, 2 * CropMarks.extent(scale: markScale) + 12)
    }

    static func compute(sheet: SheetSize,
                        mode: LayoutMode,
                        orientation: PaperOrientation,
                        pixels: CGSize,
                        dpi: Double,
                        borderInches: Double,
                        customScale: Double,
                        hAlign: HAlign,
                        vAlign: VAlign,
                        half: HalfPosition,
                        cropMarks: Bool) -> LayoutResult {
        let pw = max(Double(pixels.width), 1)
        let ph = max(Double(pixels.height), 1)
        let aspect = pw / ph
        let useDPI = dpi > 1 ? dpi : 300

        let landscape: Bool
        switch orientation {
        case .auto: landscape = (mode == .half) ? false : (pw >= ph)
        case .portrait: landscape = false
        case .landscape: landscape = true
        }

        let bleed = (mode == .bleed) && sheet.supportsBorderless
        let marks = cropMarks && !bleed
        let markInset = marks ? CropMarks.extent(scale: sheet.markScale) : 0

        let canvasW = bleed ? sheet.bleedW : sheet.paperW
        let canvasH = bleed ? sheet.bleedH : sheet.paperH
        let pageW = landscape ? canvasH : canvasW
        let pageH = landscape ? canvasW : canvasH

        var rect: CGRect
        var other: CGRect? = nil
        let b = bleed ? 0 : min(max(borderInches, 0), maxBorderInches) * 72   // white border around the photo, points

        switch mode == .bleed && !sheet.supportsBorderless ? .fit : mode {
        case .fit:
            let m = sheet.margin + markInset + b
            let avail = CGRect(x: m, y: m, width: max(pageW - 2 * m, 1), height: max(pageH - 2 * m, 1))
            var w = Double(avail.width)
            var h = w / aspect
            if h > Double(avail.height) {
                h = Double(avail.height)
                w = h * aspect
            }
            rect = place(w, h, in: avail, hAlign: hAlign, vAlign: vAlign)

        case .bleed:
            var w = pageW
            var h = w / aspect
            if h < pageH {
                h = pageH
                w = h * aspect
            }
            rect = CGRect(x: (pageW - w) / 2, y: (pageH - h) / 2, width: w, height: h)

        case .custom:
            let w = pw / useDPI * 72 * max(customScale, 0.01)
            let h = ph / useDPI * 72 * max(customScale, 0.01)
            let m = sheet.margin + markInset
            let avail = CGRect(x: m, y: m, width: pageW - 2 * m, height: pageH - 2 * m)
            let t = place(w + 2 * b, h + 2 * b, in: avail, hAlign: hAlign, vAlign: vAlign)
            rect = t.insetBy(dx: CGFloat(b), dy: CGFloat(b))

        case .half:
            let gap = marks ? halfGapWithMarks(markScale: sheet.markScale) : halfGap
            let m = sheet.margin + markInset
            let area = CGRect(x: m, y: m, width: max(pageW - 2 * m, 1), height: max(pageH - 2 * m, 1))
            let cellH = max((Double(area.height) - gap) / 2, 1)
            let cellW = max((Double(area.width) - gap) / 2, 1)
            let cell: CGRect
            var ha = HAlign.center
            var va = VAlign.middle
            switch half {
            case .top:
                cell = CGRect(x: area.minX, y: area.maxY - cellH, width: area.width, height: cellH)
                other = CGRect(x: area.minX, y: area.minY, width: area.width, height: cellH)
                va = .top
            case .bottom:
                cell = CGRect(x: area.minX, y: area.minY, width: area.width, height: cellH)
                other = CGRect(x: area.minX, y: area.maxY - cellH, width: area.width, height: cellH)
                va = .bottom
            case .left:
                cell = CGRect(x: area.minX, y: area.minY, width: cellW, height: area.height)
                other = CGRect(x: area.maxX - cellW, y: area.minY, width: cellW, height: area.height)
                ha = .left
            case .right:
                cell = CGRect(x: area.maxX - cellW, y: area.minY, width: cellW, height: area.height)
                other = CGRect(x: area.minX, y: area.minY, width: cellW, height: area.height)
                ha = .right
            }
            let inner = cell.insetBy(dx: CGFloat(b), dy: CGFloat(b))
            var w = Double(inner.width)
            var h = w / aspect
            if h > Double(inner.height) {
                h = Double(inner.height)
                w = h * aspect
            }
            rect = place(w, h, in: inner, hAlign: ha, vAlign: va)
        }

        return LayoutResult(canvasW: canvasW, canvasH: canvasH, pageW: pageW, pageH: pageH,
                            landscape: landscape, bleed: bleed, margin: sheet.margin,
                            rect: rect, trim: rect.insetBy(dx: CGFloat(-b), dy: CGFloat(-b)),
                            otherCell: other, cropMarks: marks, markScale: sheet.markScale)
    }

    /// Puts a w x h box inside avail using the alignment. If the box is bigger than the space, it is centered.
    private static func place(_ w: Double, _ h: Double, in avail: CGRect,
                              hAlign: HAlign, vAlign: VAlign) -> CGRect {
        let slackX = Double(avail.width) - w
        let slackY = Double(avail.height) - h
        let x = slackX >= 0 ? Double(avail.minX) + slackX * hAlign.factor : Double(avail.minX) + slackX / 2
        let y = slackY >= 0 ? Double(avail.minY) + slackY * vAlign.factor : Double(avail.minY) + slackY / 2
        return CGRect(x: x, y: y, width: w, height: h)
    }
}

// MARK: - Papers

struct PaperPreset: Identifiable, Hashable {
    let id: String          // profile file name
    var name: String
    var url: URL
    var mediaCode: String
    var hidden: Bool
}

struct PaperOverride: Codable {
    var mediaCode: String?
    var hidden: Bool?
    var frontFeed: Bool?     // feed through the front "Thick" path instead of the top sheet feeder
    var overcoat: Bool?      // Black Enhance Overcoat
    var glossSmooth: Bool?   // Gloss Smoothing
    var bottomEdge: Bool?    // Bottom Edge Print Quality Priority
    var highSpeed: Bool?     // bidirectional printing (driver default in this app: on)
}

enum PaperCatalog {
    static func displayName(for file: String) -> String {
        let base = (file as NSString).deletingPathExtension
        let known: [String: String] = [
            "cifa_p700_barytamatt_310_m_bk": "Canson Baryta Photographique II Matt 310",
            "canson_p700_barytamatt_310_m_bk": "Canson Baryta Photographique II Matt 310",
            "cifa_p700_platine310_p_bk": "Canson Platine Fibre Rag 310",
        ]
        if let k = known[base] { return k }
        let epsonPrefix = "Epson_SC-P900_700_"
        if base.hasPrefix(epsonPrefix) {
            let paper = splitCamel(String(base.dropFirst(epsonPrefix.count)))
            return paper.hasPrefix("Epson ") ? paper : "Epson " + paper
        }
        if base.hasPrefix("RR ") {
            let rest = String(base.dropFirst(3)).replacingOccurrences(of: " EpP700", with: "")
            return "Red River " + rest
        }
        return base.replacingOccurrences(of: "_", with: " ")
    }

    static func splitCamel(_ s: String) -> String {
        var out = ""
        for (i, ch) in s.enumerated() {
            if i > 0, ch.isUppercase, let last = out.last, last != " ", last != "-" {
                out.append(" ")
            }
            out.append(ch)
        }
        return out
    }

    /// First guess at the Epson media type for a profile. Editable in the app.
    static func guessMedia(for file: String) -> String {
        let n = file.lowercased()
        // Filename-based suggestions only: paper makers' instructions take precedence in Paper > Edit.
        if n.contains("barytamatt") { return "183" }
        if n.contains("_vfa") { return "53" }
        if n.contains("baryta") { return "157" }
        if n.contains("luster") || n.contains("lustre") { return "27" }
        if n.contains("canvassatin") { return "153" }
        if n.contains("canvasmatte") { return "155" }
        if n.contains("washi") { return "181" }
        if n.contains("watercolor") { return "17" }
        if n.contains("velvet") { return "53" }
        if n.contains("ultrasmooth") { return "88" }
        if n.contains("proofing") { return "106" }
        if n.contains("archivalmatte") || n.contains("presentationpapermatte") { return "14" }
        if n.contains("photoqualityinkjet") { return "2" }
        if n.contains("premiumphotopapersemi") || n.contains("premiumsemigloss") { return "15" }
        if n.contains("premiumphotopaperglossy") || n.contains("premiumglossy") { return "13" }
        if n.contains("photopaperglossy") { return "145" }
        if n.contains("palo duro") || n.contains("aurora") { return "183" }
        if n.contains("satin") { return "15" }
        if n.contains("gloss") { return "13" }
        if n.contains("standard") { return "13" }
        return "183"
    }

    static func guessHidden(for file: String) -> Bool {
        let n = file.lowercased()
        return n.contains("canvas") || n.contains("washi") || n.contains("proofing") || n.contains("_standard")
    }

    static func build(overrides: [String: PaperOverride]) -> [PaperPreset] {
        var presets: [PaperPreset] = []
        for url in ProfileScanner.printerProfiles() {
            let file = url.lastPathComponent
            let o = overrides[file]
            presets.append(PaperPreset(
                id: file,
                name: displayName(for: file),
                url: url,
                mediaCode: o?.mediaCode ?? guessMedia(for: file),
                hidden: o?.hidden ?? guessHidden(for: file)
            ))
        }
        presets.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        return presets
    }
}

// MARK: - ICC profile discovery

enum ProfileScanner {
    static var folders: [URL] {
        [
            FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/ColorSync/Profiles"),
            URL(fileURLWithPath: "/Library/ColorSync/Profiles"),
            URL(fileURLWithPath: "/Library/Printers/EPSON/InkjetPrinter2/ICCProfiles"),
        ]
    }

    static func printerProfiles() -> [URL] {
        var seen = Set<String>()
        var result: [URL] = []
        let fm = FileManager.default
        for folder in folders {
            guard let en = fm.enumerator(at: folder, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]) else {
                continue
            }
            for case let url as URL in en {
                let ext = url.pathExtension.lowercased()
                guard ext == "icc" || ext == "icm" else { continue }
                let file = url.lastPathComponent
                // Epson installs bundles for many printers. Include only P700/shared P700-P900 profiles
                // from its driver folder; user-installed ColorSync profiles remain available to edit.
                if folder.path.hasPrefix("/Library/Printers/EPSON/") && !isP700Profile(file) { continue }
                if seen.contains(file) { continue }
                if isPrinterRGB(url) {
                    seen.insert(file)
                    result.append(url)
                }
            }
        }
        return result
    }

    static func isP700Profile(_ name: String) -> Bool {
        name.range(of: #"(?i)(p700(?![0-9])|p900[_-]700(?![0-9]))"#,
                   options: .regularExpression) != nil
    }

    /// True for output-class (printer) profiles with an RGB color space.
    static func isPrinterRGB(_ url: URL) -> Bool {
        guard let fh = try? FileHandle(forReadingFrom: url) else { return false }
        defer { try? fh.close() }
        guard let data = try? fh.read(upToCount: 128), data.count == 128 else { return false }
        let cls = String(data: data.subdata(in: 12..<16), encoding: .ascii)
        let space = String(data: data.subdata(in: 16..<20), encoding: .ascii)
        return cls == "prtr" && space == "RGB "
    }
}
