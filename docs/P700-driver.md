# Epson SureColor P700 integration

Print Studio requires Epson's P700 macOS driver, identified by `ModelName: EPSON SC-P700 Series`
and its `EPIJ_` color/media controls. It reads `/etc/cups/ppd/<queue>.ppd` at runtime and validates
the selected options before calling `lp`. Only `usb://EPSON/SC-P700...` queues identifying a serial number
are accepted. AirPrint and network queues are excluded. Printer settings are not modified.
`USBPrintGuard` checks the local IOKit registry for the matching Epson vendor, P700 model and serial
before rendering and immediately before spooling. It never opens the USB device. Missing devices or
an unreadable registry stop submission. Disconnecting after submission can still leave a CUPS job waiting.

The values below were checked against the installed Epson P700 PPD. PDF dimensions intentionally
match its rounding, rather than independently rounding from centimetres.

| UI size | PageSize | EPIJ_Size | Portrait PDF size, points | Borderless retain size |
| --- | --- | --- | --- | --- |
| 10 × 15 cm | EPKG | 74 | 288 × 432 | Yes |
| A5 | A5 | 23 | 419.6 × 595.2 | No |
| A4 | A4 | 1 | 595.2 × 841.8 | Yes |
| A3 | A3 | 0 | 841.8 × 1190.6 | Yes |
| A3+ | EP13x19 | 10 | 932.6 × 1369.2 | Yes |

Standard sheet pages have an 8.4-point margin (about 0.296 cm).
Borderless retain-size pages use `.4SideNMgnRet` and add 28 points to each page dimension.
Epson's nominal 10 × 15 cm photo preset is exactly 10.16 × 15.24 cm.
The front thick-paper variants are supported in the spooler for A4/A3/A3+; the app UI uses the rear feeder.

Color conversion uses Little CMS before spooling. `EPIJ_Mode=3` and `EPIJ_CMat=3` select the
Epson driver's advanced mode with color adjustment off. High and Max Quality use `EPIJ_Qual=36`
and `52`, respectively. Optional effects are explicitly set to 0 or 1 for every job.

The full machine PPD is deliberately not copied into the repository. Epson ICC filenames containing
`SC-P900_700` are shared profiles for both models and must keep their original names.

References: [Epson P700 paper support](https://download4.epson.biz/sec_pubs/sc-p700_series/useg/en/GUID-6C121EA2-11DE-480E-A3FE-BEECE9D3448F.htm),
[commercial-paper support](https://download4.epson.biz/sec_pubs/sc-p700_series/useg/en/GUID-84895692-027D-4B26-8432-FAB55AF485D6.htm).
