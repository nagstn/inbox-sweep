# InboxSweep (Android & iOS)

Cross-platform Flutter app (Android & iOS) + Node.js IMAP backend for cleaning marketing, newsletters, social notifications, and unwanted emails from **any email ID** (Gmail, Outlook/Hotmail, Yahoo, iCloud, Zoho, Fastmail, or custom IMAP domains).

## Architecture
- `backend/`: Express + `imapflow` server that auto-detects IMAP settings from any email address, scans & classifies emails (`marketing`, `newsletter`, `social`, `unwanted`, `other`), groups them by sender, parses `List-Unsubscribe` headers, and executes bulk Trash / Archive / Mark Read / Unsubscribe actions. Includes a built-in **Demo Mode** so you can test immediately without real credentials.
- `mobile/`: Flutter Material 3 app targeting **Android** and **iOS** with sender grouping, category filters, search, sorting, one-tap Quick Clean, and multi-select bulk actions.

## Running Locally

### 1. Start the Backend
```bash
cd backend
npm install
npm start
```
The server listens on `http://0.0.0.0:3001`.

### 2. Run the Flutter App (Android / iOS)
```bash
cd mobile
flutter run
```
- **Android Emulator**: Uses `http://10.0.2.2:3001` automatically.
- **iOS Simulator**: Uses `http://localhost:3001` automatically.
- **Physical Android / iPhone**: Open **Advanced IMAP & Server Settings** on the Connect screen and set **Backend Server URL** to `http://<your-computer-LAN-IP>:3001`.
- **No-login testing**: Tap **Try Demo Inbox (No Login Needed)** to test scanning, filtering, sender grouping, and bulk cleaning immediately.

## Google Play Store Release

### 1. Deploy the Backend (HTTPS)
Deploy `backend/` using the included `backend/Dockerfile` (e.g., Render, Railway, Fly.io, or Google Cloud Run) to get your HTTPS URL, such as `https://inboxsweep-api.example.com`.

### 2. Create a Release Signing Key
```powershell
cd mobile/android/app
keytool -genkey -v -keystore inboxsweep-release.jks -keyalg RSA -keysize 2048 -validity 10000 -alias inboxsweep
```
Copy `mobile/android/key.properties.example` to `mobile/android/key.properties` and fill in your keystore passwords.

### 3. Build the Signed `.aab`
```powershell
cd mobile
flutter build appbundle --release --dart-define=API_BASE_URL=https://inboxsweep-api.example.com
```
Upload `mobile/build/app/outputs/bundle/release/app-release.aab` in Google Play Console.
