# Adding from the main window, and scanning barcodes

Status: built, 2026-12-08. Builds on [v1-core](./v1-core.md#adding-a-book) and
[comics](./comics.md#adding-changes-to-v1-cores-adding-a-book). Mockups:
[placement](./mockups/scan-and-add-placement.html) and
[flow](./mockups/scan-and-add-flow.html).

## Why

The command bar is how I add things, but sometimes I'm already in the main
window, and sometimes I'm holding the book or comic and don't want to type a
title or 17 digits. The main window is mostly a shortcut to what I want to do,
so adding from it should be one click, and scanning should be one look at the
barcode.

## Goals

*   An **＋ Add** button in the main window that opens the add screen, where I
    can type a title, an ISBN, or a comic barcode.
*   A **📷** button next to it that opens the camera, reads a barcode, and gets
    me to the same place as typing it would.
*   For a comic, the scan reads the issue's add-on too, so one scan finds the
    exact issue. I confirm what it read before anything is added.

## Non-goals

*   No changes to the add screen's results, the duplicate check, or what
    happens after picking a result. Scanning and the new button feed into the
    flow that's already there.
*   No scanning from a photo file, and no scanning of more than one barcode in
    a row. One scan, one add.
*   No iOS app work. The parts that aren't camera code go in RememberKit so the
    iOS app can reuse them later.

## Anti-goals

*   A scan must never add the wrong issue without me seeing it. A misread digit
    in the add-on means a different issue, so comics always stop on a confirm
    card.
*   The camera never runs unless the scanner is open on screen.

## What changes from earlier decisions

*   `comics.md` lists "No camera scanning on the Mac. Barcodes are typed in
    v1." as a non-goal, and puts camera scanning under later work. This design
    replaces that. The decision is logged in `decisions.md` on 2026-12-08.

## Approaches

### Where Add and Scan live

*   **A. Toolbar, top right.** Always visible. Rejected: Pedro picked C.
*   **B. Toolbar plus big Search and Scan buttons on the empty screen.** My
    pick at the time. Rejected: Pedro picked C.
*   **C. Bottom of the sidebar, like Reminders' "Add List".** Picked. It sits
    next to the list of books. The cost: it hides when the sidebar is
    collapsed. ⌘N still works then, and the command bar always does.

### How a comic scan gets its issue

The bars of a comic's barcode hold the 12-digit UPC. The issue is in the
5-digit add-on next to it, and Apple's barcode reader (Vision) doesn't read
add-on bars.

*   **Read the 5 printed digits above the add-on with text recognition.**
    Picked. One scan gets the exact issue. It can misread, so there's a confirm
    card.
*   **Read the 12 digits, then pick the issue from Metron's results.**
    Rejected: an extra step on every comic.
*   **Read the 12 digits, then type the 5.** Rejected: half the typing scanning
    is meant to remove.

### Which camera code

*   **AVFoundation capture plus Vision (`VNDetectBarcodesRequest`,
    `VNRecognizeTextRequest`) on the live frames.** Picked. It works on macOS
    15 with the built-in camera and with an iPhone through Continuity Camera.
*   **VisionKit's `DataScannerViewController`.** Rejected: iOS only.
*   **Continuity Camera's "Take Photo" into the app, then read the still.**
    Rejected: it needs an iPhone every time, and it's a photo round trip
    instead of a live view.

## The flow

### 1. ＋ Add

*   The sidebar gets a row pinned to its bottom with two buttons: "＋ Add" and
    a camera icon (`camera`).
*   **＋ Add** (and **⌘N**, from a new "File" menu item "Add Book…") opens the
    add screen with an empty search box focused.
*   Both buttons go through the exit guard first, like any other move away
    from an entry: if I'm leaving an entry that needs "Where did you stop?",
    that sheet comes first, and the add screen or the scanner opens after it.
    So a scan result never has to wait on the guard (my call).
*   The add screen gets a search box at the top, shown while searching and on
    the results. The duplicate, unit, and "Write about #N now?" steps don't
    show it. It's filled with the query when the add screen came from the bar
    or a scan. Pressing Return navigates to `.add(query:)` with the new text,
    which starts a fresh add flow and keeps where Esc goes back to. It searches
    for what's in the box, the same as `add <text>` in the bar: a title, an
    ISBN, or a UPC. Editing the box doesn't search on every keystroke (my call:
    it keeps Open Library and Metron requests down, and matches the bar).
*   ~~An empty add screen shows only the box and "Add by hand".~~ Changed
    2026-12-08: an empty add screen shows only the box. See "Add by hand is
    the fallback" in `decisions.md`.

### 2. 📷 Scan

*   Opens a sheet over the main window with the live camera, a guide box, the
    hint "Hold the barcode inside the box", a camera menu, and Cancel.
*   **Which camera:** an iPhone through Continuity Camera when one is
    available, else the built-in camera, else any other camera (my call: the
    iPhone camera reads small barcodes far better). The menu switches cameras,
    and the choice is remembered for next time.
*   **Permission:** the first time, macOS asks for camera access, with the
    reason "Remember uses the camera to read barcodes on books and comics."
    If access is denied, the sheet says so and has a button that opens the
    Camera pane in Privacy & Security.
*   **No camera at all:** the sheet says "No camera found" with Cancel.
*   Closing the sheet, for any reason, stops the camera.

### 3a. A book

*   A barcode that reads as an ISBN (EAN-13 starting 978 or 979) closes the
    sheet and opens the add screen with that ISBN in the search box, already
    searched. From there it's exactly like typing it.
*   A collected edition is a book with an ISBN, so it goes this way too, and
    the "Comic (collected edition)" choice on the add screen works as today.

### 3b. A comic

*   A barcode that reads as a UPC-A (12 digits, or EAN-13 starting with 0)
    starts looking for the add-on: 5 digits printed just above or beside the
    right end of the barcode.
*   As soon as it has both, the camera view is replaced by a confirm card:
    *   the issue Metron found for the 17 digits: cover, "Absolute Batman #1",
        and "Absolute Batman (2024) · Scott Snyder"
    *   "Read:" with the 12 digits and the 5 digits in two editable fields
    *   buttons: "Scan again", "Cancel", and "Add #1" (the default)
*   While Metron is looking it up, the card says "Looking up…". Editing a
    digit and pressing Return looks it up again.
*   What the card shows depends on how many issues Metron returns (my calls):
    *   **One:** the issue, with "Add #N".
    *   **Several:** a short list of them (cover, issue, series), and picking
        one adds it. There's no "Add" button then.
    *   **None, or Metron unreachable, or no login:** the same message the add
        screen shows for that UPC, and nothing to add.
*   If the add-on can't be read within 3 seconds of the barcode reading
    steadily (my call on the time), the card opens anyway with the 5-digit
    field empty and focused. Nothing is looked up until it has 5 digits, so
    the card never shows the long list a bare 12-digit UPC can bring back.
*   **"Add #1"** closes the sheet and continues exactly as picking that issue
    on the add screen does today: the duplicate check (Already reading, with
    "Log this issue"; Stopped, with "Resume"), the series tab, and "Write
    about #1 now?".

### 3c. Any other barcode

*   An EAN-13 that's neither an ISBN nor a UPC (a magazine's 977, a European
    comic, a cereal box) shows "That's not a book or comic barcode" under the
    camera view, and the scanner keeps looking (my call: a scan has no title to
    fall back to).

## Parts

### RememberKit (shared with iOS later)

*   **`ScanReading`** (new, `Comics/ScanReading.swift`): a pure function that
    takes what Vision saw in a frame and decides what was scanned.
    *   Input: barcodes (payload, symbology, bounding box) and text
        (string, bounding box), in Vision's normalized coordinates.
    *   Output: `.isbn(String)`, `.comic(upc: String, addOn: String?)`, or
        `.nothing`.
    *   The add-on is a text observation that's exactly 5 digits, starts to
        the right of the main barcode's right edge, and overlaps the barcode's
        height or sits just above it. A 5-digit string that's part of the UPC's
        own printed digits (like "38291" in "7 61941 38291 3") never counts. If
        several match, the one nearest the barcode's right edge wins.
    *   Assumption to check first: that Vision's box for the UPC stops at the
        main bars and doesn't take in the add-on bars. The first build step is
        a short spike on real comic barcodes with both cameras to confirm it.
        If the box does take them in, the rule uses the right end of the UPC's
        printed digits instead.
    *   Every code goes through `UPC.normalize` or the ISBN check, so a bad
        check digit is `.nothing`.
    *   Output also gets `.other(String)` for an EAN-13 that's neither (3c).
    *   Tests: an ISBN, a UPC with its add-on, a UPC with no add-on, the UPC's
        own right-hand 5 digits (ignored), a 5-digit number far from the
        barcode (ignored), a bad check digit, an EAN-13 with a leading 0, and
        a 977 EAN.
*   **Steadiness:** a small type next to `ScanReading`, fed one reading per
    frame, and unit tested (my calls):
    *   An ISBN counts after the same ISBN shows in 3 frames in a row.
    *   For a comic, the UPC counts after the same UPC shows in 3 frames in a
        row. That starts the 3-second clock for the add-on.
    *   The add-on counts once the same 5 digits have shown in 2 frames. If
        two different add-ons show up, it waits for one to show twice. When
        the clock runs out, it takes an add-on seen twice if there is one,
        else none.

### App

*   **`Remember/Scan/CameraScanner.swift`** (new): the `AVCaptureSession`,
    camera discovery (`AVCaptureDevice.DiscoverySession` with
    `.continuityCamera`, `.builtInWideAngleCamera`, and `.external`), frames to
    Vision off the main thread, and readings to `ScanReading`.
*   **`Remember/Scan/ScanSheet.swift`** (new): the preview, the guide box, the
    camera menu, the permission and no-camera states, and the comic confirm
    card.
*   **`SidebarView`**: the pinned "＋ Add" and camera row.
*   **`AddBookView`**: the search box, and opening with no query.
*   **`Navigator`**: `.add(query:)` accepts an empty query, and a way to start
    the add flow from a picked issue (for the confirm card's "Add").
*   **Commands**: "Add Book…" ⌘N.
*   **`project.yml`** (`info.properties`, since XcodeGen rewrites
    `Info.plist`): `NSCameraUsageDescription`, and
    `NSCameraUseContinuityCameraDeviceType` so iPhones show up. The app isn't
    sandboxed and has no hardened runtime, so no camera entitlement is needed.

## Testing

*   Unit tests for `ScanReading` and the steadiness check, with hand-built
    Vision-like inputs. No camera needed.
*   UI tests for ＋ Add, ⌘N, and the search box, with the in-memory store.
*   The camera can't run in a UI test, so Debug builds take
    `-uiScanImage <path>`: the 📷 button then runs that image through the same
    Vision and `ScanReading` path instead of the camera (my call: a launch
    argument, not an open panel, so tests don't fight a file dialog).
*   The test images are barcodes the tests draw themselves (bars plus printed
    digits), not photos of covers, so nothing copyrighted goes in the public
    repo.
*   Under `-uiTesting` there's no Metron login, so the book path and the
    "no login" card run in the normal UI tests. The card with a found issue
    runs in the opt-in live checks (`MetronChecks`), with my real login, like
    M2. No fake Metron in the app.
*   By hand: scan Absolute Batman #1 and a book with the built-in camera and
    with an iPhone, deny camera access once, and close the sheet mid-scan and
    check the camera light goes off.

## Left to the builder

*   The exact look of the sheet and card, within the mockups.
*   How the sidebar's bottom row is pinned (a `safeAreaInset` is the likely
    way).
*   Whether the preview uses `AVCaptureVideoPreviewLayer` in an
    `NSViewRepresentable` or draws frames itself.
