# Print Studio

A native Mac app for the Epson SureColor P700, based on [Kalina Print Studio](https://github.com/kalinaworld/Print-Studio).
Only the controls you use: paper (profile + media type paired), sheet size, orientation,
fit in margins / full bleed / custom size, rendering intent, black point compensation, copies.

Choose High Quality or Max Quality. Finest Detail is enabled and driver color management is off.
The app does the color conversion itself (Little CMS), the same way Photoshop Manages Colors does.

## Build and install

    cd Print-Studio
    ./build.sh --open

Requires macOS 13 or later, Xcode Command Line Tools, and the Epson P700 driver.
Installs an ad-hoc-signed app to `~/Applications/Print Studio.app`. To build a bundle elsewhere:

    ./build.sh --output "/absolute/path/Print Studio.app"

The app requires a **USB queue using Epson's P700 driver**. On this Mac that is `EPSON_SC_P700_Series_USB`.
AirPrint and all network queues are excluded, even if a network queue uses the Epson driver.
Before rendering a print and again immediately before submitting it, the app checks that the P700
with the queue's USB serial number is present in the Mac's USB device registry. Without a matching
connected printer, no job is submitted to CUPS. PDF previews remain available without a printer.
If the cable is disconnected after a job has already been submitted, macOS may retain that job;
the app does not cancel previously submitted jobs automatically.
The selected queue can be inspected under **Advanced → Print queue**.

## Paper sizes and units

All physical dimensions in the interface use centimetres; printed-area statistics use cm².
Resolution remains in ppi/dpi. A4 is the starting size on each launch.

| Size | Nominal dimensions |
| --- | --- |
| Photo | 10 × 15 cm |
| A5 | 14.8 × 21 cm |
| A4 | 21 × 29.7 cm |
| A3 | 29.7 × 42 cm |
| A3+ | 32.9 × 48.3 cm |

A3+ is a photo-paper size rather than a DIN A-series size. Epson's preset labelled 10 × 15 cm
uses an exact driver page of 10.16 × 15.24 cm. PDF geometry follows the installed driver's page
dimensions so CUPS does not rescale the image. A5 supports printing with margins; its borderless
option is unavailable. The app currently uses the rear sheet feeder.

## Maintaining paper types

A paper preset combines an **ICC printer profile** with an **Epson media type**. The media type
controls ink and paper handling; the ICC profile controls the color conversion.

1. Install the paper manufacturer's **P700 RGB printer ICC profile** in `~/Library/ColorSync/Profiles`
   or `/Library/ColorSync/Profiles`. The app also discovers P700 profiles inside Epson's driver bundles.
2. Open **Paper → Edit…**. **Open profile folder** opens the per-user ColorSync folder.
3. Click **Refresh** after adding a profile. No code change or rebuild is needed.
4. Tick the papers you want in the main selector, and choose the media type recommended by the paper
   manufacturer. The initial mapping is only a filename-based suggestion, not a verified calibration.
   The profile filename is shown to help distinguish printer models and paper variants.

Visibility and media pairings are saved in this app's preferences, independently of the original app.
They survive restarts and app updates, and are keyed by ICC filename for the current Mac user.
Renaming a profile gives it a new identity; deleting app preferences removes these saved pairings.
Overcoat, gloss smoothing, bottom-edge priority and high-speed settings are also saved per paper.
The available Epson media codes and default filename rules are defined in `Sources/PrintStudio/Models.swift`;
extending those driver choices requires a code change. Installing another compatible ICC profile does not.
The app accepts output-class RGB profiles; display profiles and CMYK printer profiles are omitted.

### Black Enhance Overcoat and Gloss Smoothing

Open **Extras (this paper)** to set these separately for each ICC profile. Both start **off** and
the app sends their saved on/off values explicitly with every print job.

- **Black Enhance Overcoat** uses light gray ink over dark areas for deeper blacks. The P700 has
  no separate clear gloss-optimizer cartridge. Epson supports this feature on certain glossy papers;
  it can slow printing and increase the required margins.
- **Gloss Smoothing** makes gloss more even on supported photo papers and can reduce black density.
  Availability depends on media type and quality.

Use the settings recommended by the ICC profile's provider; changing them changes the printing
conditions the profile describes. The app exposes the driver switches but does not calculate all
media/quality compatibility rules or simulate the surface effects in its preview. The actual result
and margins with these effects enabled still need a physical print check.

References: [Epson Black Enhance Overcoat](https://epson.ca/faq/SPT_C11CH38201~faq-0000c8a-scp700_900),
[Epson macOS print settings](https://download4.epson.biz/sec_pubs/sc-p700_series/useg/en/GUID-437D6F5D-251E-4855-8DD6-07C7B5402E24.htm).

## From Photoshop

1. Photoshop: File > Scripts > Browse... and pick Photoshop/SendToPrintStudio.jsx (or copy it into
   Photoshop's Presets/Scripts folder so it shows up in File > Scripts, then give it a shortcut under
   Edit > Keyboard Shortcuts).
2. Run it. It saves a flattened copy of the open document (profile embedded) and opens Print Studio.

You can also drop a TIFF/JPEG/PNG on the window or press Cmd-O.

## Layout options

- Fit / Full bleed / Custom / Half sheet (top, bottom, left or right, leaves the other half free, at least 1.27 cm gap)
- Position buttons for Fit and Custom
- Crop marks (not available in Full bleed)

## Gamut warning and intent suggestion

- Under Color, "Show colors the paper can't print" paints the colors the chosen paper cannot reproduce magenta on the
  page preview, using the intent and black point setting you have selected. The line under the preview says how much
  of the photo that is.
- The app also checks every photo against the selected paper with Relative Colorimetric. When a lot of it is out of
  gamut it suggests Perceptual, but only if that paper's Perceptual table really renders those colors differently from
  Relative. If it doesn't, it says so instead of suggesting a switch that would change nothing. It also nudges you off
  Saturation and Absolute for photos, and off Perceptual when almost everything fits.
- The check runs on a reduced copy of the preview, so it is quick. It follows the Brightness slider.

## Brightness, contrast and saturation

Three sliders under Color, each -50 to +50, all applied to the print and the preview (and so to the soft proof).
Brightness lifts or darkens the midtones. Contrast adds (or removes) an S-curve. Brightness and contrast keep pure
black and white where they are, so nothing clips. Saturation scales color strength, +50 doubling it and -50 halving it.
They are saved with each print, so Print again restores them, and each photo starts at 0.

Under the gamut note, "Fit colors to paper" looks for the gentlest Saturation setting (never lower than -35) that
leaves 5% or less of the photo outside what the paper can print, then moves the slider there. It is a global change,
so for a photo with a few very vivid colors, easing just those in Photoshop will look better.

## Soft proof

Under Color, "Soft proof: show how it will print" shows the page preview as the chosen paper and intent will render
it. It runs the same photo-to-paper conversion the print uses, then shows those paper values on your screen, so it
follows the intent, black point compensation, brightness and paper you have selected.

"Simulate paper white and black" also keeps the paper's own white and black. Without it, paper white is shown as
screen white. With it, a matte paper looks flatter and slightly warmer, closer to the real print. A screen still can't
show everything about a print (surface, texture, light), so treat it as a guide and not a proof.

The gamut overlay works on top of the soft proof.

## Paper-free color check

    python3 check_color_pipeline.py

Pushes a patch chart through the same print filters a real job uses, writes the result to a file instead of
the printer, and compares the colors. Uses no ink or paper. Report and temporary raster files go to
`.build/color-check`. The default check uses the installed app and the Epson P700 USB queue.
Use `--app /path/to/PrintStudio`, `--queue QUEUE_NAME`, or `--output-dir /path` to override them.
The command fails if the app's default untagged PDF path does not preserve the converted colors.

    ./test.sh

The test suite uses Swift Testing (Swift 6 or later) and works with standalone Command Line Tools.
The script loads the bundled Testing macro plugin explicitly when using standalone Command Line Tools.
Tests cover metric layout, the supported sizes, invalid A5 options, queue selection, and profile discovery.
They also check USB model/serial matching, rejection of network queues, and blocking while disconnected.
When the Epson P700 USB PPD is installed, the tests also compare every emitted driver option and PDF
page dimension against it. These tests do not submit print jobs.

For a read-only check of the actual USB connection (exit code 1 means printing is blocked):

    ~/Applications/Print\ Studio.app/Contents/MacOS/PrintStudio --check-usb

## Test without wasting paper

"Preview PDF" renders exactly what would be sent and opens it in Preview. Nothing is printed.

## Files

- Sources/PrintStudio: the app (SwiftUI)
- Sources/CLcms2: Little CMS (MIT license) plus a small shim
- docs/P700-driver.md: page sizes and driver integration notes

## License

MIT, see [LICENSE](LICENSE). The original author's copyright notice is retained.
Little CMS in Sources/CLcms2 keeps its own MIT license (LICENSE-lcms2.txt).
