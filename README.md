# Pantry

A native SwiftUI iOS app to track food expiry dates.

## Setup in Xcode

1. **Create a new Xcode project**
   - File → New → Project → iOS → App
   - Product Name: `Pantry`
   - Interface: SwiftUI
   - Language: Swift
   - Storage: **None** (SwiftData is added manually)
   - Minimum Deployment: **iOS 17.0**

2. **Add source files**
   - Delete the auto-generated `ContentView.swift`
   - Drag all files from this folder into the Xcode project navigator,
     preserving the folder structure (check "Create groups")

3. **Add camera permission to Info.plist**
   - Select the project → target → Info tab
   - Add key: `Privacy - Camera Usage Description`
   - Value: `Pantry uses your camera to scan product barcodes.`

4. **Build & Run** on a real device (camera required for barcode scanning)

## Features

| Feature | Details |
|---|---|
| Barcode scanner | AVFoundation, auto-looks up name via Open Food Facts |
| Manual add | Name, brand, expiry date picker with quick +3/7/30/90d shortcuts, quantity |
| Home screen | Sorted by expiry · swipe to delete · search |
| Visual indicators | Red ≤3 days · Yellow ≤7 days · Green otherwise |
| Urgent banner | Appears when items expire within 3 days |
| Storage | SwiftData (local, no account needed) |

## File Structure

```
Pantry/
├── PantryApp.swift              – App entry + SwiftData container
├── Theme.swift                  – Colors and ExpiryStatus extensions
├── Models/
│   └── PantryItem.swift         – SwiftData model
├── Services/
│   └── OpenFoodFactsService.swift – Barcode → product name lookup
└── Views/
    ├── HomeView.swift            – Main screen
    ├── ItemCardView.swift        – Per-item card component
    ├── AddItemView.swift         – Add item sheet
    └── ScannerView.swift         – Camera barcode scanner
```
