# Print Studio: setup for a new Mac

Print Studio is a native macOS app for the Epson SureColor P700. It supports A5, A4, A3, A3+,
and the Epson 10 × 15 cm photo preset. Physical measurements are shown in centimetres.

## Requirements

- macOS 13 or later and Xcode Command Line Tools.
- An Epson P700 **USB** queue using the **Epson driver**. AirPrint and network queues are blocked.
- RGB printer ICC profiles for the P700 and the papers you use.

## Build and install

    cd path/to/Print-Studio
    ./build.sh --open

The locally signed app is installed at `~/Applications/Print Studio.app`.
The app starts with A4 selected and uses the rear sheet feeder. A5 prints with margins.
Check **Advanced → Print queue** to see the selected Epson queue.
The matching printer must be connected by USB and switched on before a print job is submitted.
Previews work without the printer. Unplugging a cable after submission can leave a job waiting in macOS.

## Add or edit papers

Open **Paper → Edit… → Open profile folder** and put the paper manufacturer's P700 ICC file there.
Press **Refresh**, enable the paper, and choose the Epson media setting specified by its manufacturer.
Initial media suggestions are based on filenames and must be checked. These choices are saved;
adding compatible ICC profiles does not require recompiling the app.
Pairings are remembered by ICC filename across restarts. Under **Extras (this paper)**, Black Enhance
Overcoat and Gloss Smoothing are also stored per profile and initially off. Follow the ICC provider's settings.

## From Photoshop (optional)

Choose File → Scripts → Browse… and select `Photoshop/SendToPrintStudio.jsx`.
It sends a flattened, profile-embedded copy to Print Studio without changing your document.
TIFF, JPEG and PNG files can also be dragged onto the app window.

## Verify before printing

**Preview PDF** produces the page without submitting a job. `python3 check_color_pipeline.py`
checks the color pipeline through the installed P700 driver without using ink or paper.

See [README.md](../README.md) for all controls and the distinction between ICC profiles and driver media types.
