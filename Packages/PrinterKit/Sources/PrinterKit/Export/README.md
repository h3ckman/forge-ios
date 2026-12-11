<!-- SPDX-License-Identifier: MPL-2.0 -->
# Export connector

`ExportConnection`: tier 0 (forge D-39). No printer on the network: G-code is written into a folder the person picked, and the printer reads it from there.

- **Files:** any folder the document picker offers, including iCloud Drive and On My iPhone.
- **SD card:** a USB-C card reader shows up in the document picker as a drive; pick the card (or a folder on it).
- **Share sheet and AirDrop:** the app writes to a temporary folder through this connector, then shares the file.

It adopts `FileUploading` only. Writes never overwrite (`cube.gcode` → `cube 2.gcode`), go through `NSFileCoordinator` on Apple platforms, and are read back to verify (SD cards fail quietly). It deletes only files it wrote in the same session; everything else in the folder is the person's (D-12). Starting a print is refused: it starts on the printer. The caller starts and stops security-scoped access around the calls.

**API source:** none; Foundation's file APIs only. **Checked:** 2026-12-10.
