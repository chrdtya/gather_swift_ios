# Gather — SwiftUI app (iOS 17+)

Native iOS client for `gather-api`. Attendees browse events, register and show a real QR ticket;
staff scan tickets with the iPhone camera.

## 1. Start the API first

See `../gather-api/README.md` (`npm run db:reset && npm run dev`).

## 2. Create the Xcode project

### Option A: XcodeGen (fastest)

```bash
brew install xcodegen
cd ios
xcodegen            # creates Gather.xcodeproj from project.yml (camera + http permissions included)
open Gather.xcodeproj
```

### Option B: by hand in Xcode

1. Xcode → File → New → Project → **iOS App**. Product name **Gather**, Interface **SwiftUI**, Language **Swift**. Save it inside `ios/`.
2. Delete the generated `ContentView.swift` and `GatherApp.swift` (Move to Trash).
3. Drag the folders `Gather/App`, `Gather/Core`, `Gather/Features` into the project navigator → **Copy items if needed**, **Create groups**, target **Gather** ticked.
4. Target **Gather** → General → Minimum Deployments: **iOS 17.0**.
5. Target → **Info** tab, add:
   - `Privacy - Camera Usage Description` = `Gather uses the camera to scan ticket QR codes.` (**required**; the scanner crashes without it)
   - `App Transport Security Settings` → `Allow Arbitrary Loads` = `YES` (local http only)

## 3. Run

- **Simulator**: ⌘R. Log in as `radit@gather.test` / `password123` to browse, register and open tickets.
  The simulator has **no camera**, so test check-in with staff → event → **Manual entry** using a ticket code (e.g. from My tickets).
- **Real iPhone (camera scanning)**: plug in the phone, choose it as the run destination, set your Apple ID under Signing & Capabilities (free account works).
  In `App/Config.swift` change `baseURL` to your Mac's LAN IP, e.g. `http://192.168.1.10:3000/api` (find it in System Settings → Wi-Fi → Details). Phone and Mac on the same Wi-Fi.

### Demo the full check-in loop

1. Simulator: log in as **radit@gather.test**, open *Tickets*, then tap today's ticket. The QR is shown and brightness goes up.
2. iPhone: log in as **staff@gather.test**, open *Check-in*, choose today's event, then **Scan tickets**, and point it at the simulator screen.
3. The phone flashes **green "Welcome, Raditya!"**, and within ~3 seconds the simulator's ticket turns into **Checked in** on its own.
   Scan again for **amber "Already checked in"**; scan another event's ticket for **red "Wrong event"**.

## Structure

```
Gather/
  App/        GatherApp (entry), Config (API URL)
  Core/       API (async/await URLSession), Models (Codable), Session (@Observable),
              Keychain (token storage), QRCode (Core Image generator), Theme
  Features/
    Auth/     LoginView (login + register, server field errors)
    Events/   EventsView (search, categories, featured), EventDetailView (MapKit, register/cancel)
    Tickets/  TicketsView, TicketView (real QR, brightness, live check-in polling)
    Staff/    StaffHomeView + CheckInDashboard (live ring), ScannerScreen + QRScanner (AVFoundation), AttendeesView
    Profile/  ProfileView
```

Built with SwiftUI, Observation, async/await, Core Image, AVFoundation, MapKit and Keychain. No third-party packages.
