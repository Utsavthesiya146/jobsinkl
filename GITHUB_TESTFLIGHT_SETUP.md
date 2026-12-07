# GitHub Actions → Direct Apple TestFlight Setup (`Utsavthesiya146/jobsinkl`)

Everything is pre-configured for Apple Team **`VX698YBG86`**, Bundle ID **`com.jobsinkl.app`**, and App Store Connect App ID **`6843907818`**.

## Step 1: Apple Developer Portal — Distribution Certificate & Profile
1. Open **Certificates, Identifiers & Profiles → Certificates → `+`** (`https://developer.apple.com/account/resources/certificates/add`).
2. Select **Apple Distribution** → **Continue**.
3. Upload the CSR file we already generated for you:
   `d:\HB\jobsinkl\ios_signing\apple_distribution.csr`
4. Download the generated `.cer` file and save it as:
   `d:\HB\jobsinkl\ios_signing\distribution.cer`
5. Now go to **Profiles → `+`** (`https://developer.apple.com/account/resources/profiles/add`):
   - Select **Distribution → App Store Connect** → Continue
   - App ID: **`JobsInKL (com.jobsinkl.app)`** → Continue
   - Certificate: Select the **Apple Distribution** certificate you just created → Continue
   - Profile Name: `JobsInKL AppStore` → **Generate → Download**
   - Save the `.mobileprovision` file inside `d:\HB\jobsinkl\ios_signing\`

## Step 2: App Store Connect — API Key (`.p8`)
1. Open **App Store Connect → Users and Access → Integrations → App Store Connect API** (`https://appstoreconnect.apple.com/access/integrations/api`).
2. Click **`+` (Generate API Key)**:
   - Name: `GitHubTestFlight`
   - Access: **App Manager** (or Admin)
3. Note down:
   - **Issuer ID** (UUID at the top of the page)
   - **Key ID** (10-character ID in the key row)
4. Click **Download API Key** (`.p8` file) and save it inside `d:\HB\jobsinkl\ios_signing\`.

## Step 3: Generate Base64 Values on Windows (1 Command)
Open PowerShell in `d:\HB\jobsinkl` and run:
```powershell
.\scripts\make_ios_secrets.ps1
```
This creates `d:\HB\jobsinkl\ios_signing\distribution.p12` and writes all Base64 secret values to `d:\HB\jobsinkl\ios_signing\GITHUB_SECRETS.txt`.

## Step 4: Add 6 Secrets in GitHub
Open: `https://github.com/Utsavthesiya146/jobsinkl/settings/secrets/actions` → **New repository secret** for each:
1. `APPLE_DIST_CERT_BASE64`
2. `APPLE_DIST_CERT_PASSWORD` (default: `JobsInKL#2026iOS`)
3. `APPLE_PROVISIONING_PROFILE_BASE64`
4. `APP_STORE_CONNECT_API_KEY_ID`
5. `APP_STORE_CONNECT_API_ISSUER_ID`
6. `APP_STORE_CONNECT_API_KEY_BASE64`

> **Tip**: Because `Utsavthesiya146/jobsinkl` is a Public repository, consider changing it to **Private** under GitHub **Settings → General → Danger Zone** (optional — `.gitignore` already blocks all private keys and keystores from being pushed).

## Step 5: Push Code to GitHub (Triggers Auto-Build → TestFlight!)
Run in `d:\HB\jobsinkl`:
```powershell
git add .
git commit -m "JobsInKL Android & iOS app with TestFlight CI"
git push -u origin main
```
Then open **GitHub → Actions → Build & Upload iOS to TestFlight**. After ~5–8 minutes, your signed `.ipa` build will automatically appear in **App Store Connect → JobsInKL → TestFlight**!

