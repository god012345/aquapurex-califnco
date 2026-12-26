# AquaPurex — Free-Tier Setup & Deployment Guide (Califnco Round 1)

## 1. Firebase Spark Plan (₹0)
1. Create a project at [console.firebase.google.com](https://console.firebase.google.com) on the **Spark (Free)** plan.
2. Enable **Authentication** -> Sign-in method -> **Email/Password**.
3. Enable **Cloud Firestore** -> Start in production mode -> Deploy `firebase/firestore.rules` and `firebase/firestore.indexes.json`.
4. Download **Android** `google-services.json` -> place in `mobile_app/android/app/google-services.json`.
5. Register a **Web App** in Firebase Console -> copy `apiKey`, `appId`, `messagingSenderId`, `projectId` for Vercel / GitHub Secrets.
6. Generate a **Service Account Key** (`Project Settings -> Service Accounts -> Generate New Private Key`) -> save as `backend/serviceAccountKey.json` (gitignored).

## 2. Seed the 52-Product Catalog & Admin User
```bash
cd backend
.\.venv\Scripts\python.exe ..\automation\seed_catalog.py
```
To promote your Admin account in Firestore Console: open `users/{your_admin_uid}` and set `role: "admin"`.

## 3. Deploy FastAPI Backend on Render (Free Tier)
1. Push this repo to GitHub.
2. Create a **New Web Service** on [render.com](https://render.com) pointing to `backend/` (or use `backend/render.yaml`).
3. Set Environment Variables on Render:
   - `FIREBASE_CREDENTIALS_JSON` = entire contents of `serviceAccountKey.json`
   - `RAZORPAY_KEY_ID` = `rzp_test_...`
   - `RAZORPAY_KEY_SECRET` = Razorpay test secret
   - `EMAILJS_SERVICE_ID`, `EMAILJS_TEMPLATE_ID`, `EMAILJS_PUBLIC_KEY`, `EMAILJS_PRIVATE_KEY`
   - `TEXTBEE_API_KEY`, `TEXTBEE_DEVICE_ID`
4. Keep-alive during demos: Add a free 10-minute monitor on [cron-job.org](https://cron-job.org) pinging `https://<your-render-app>.onrender.com/health`.

## 4. Deploy Admin Dashboard (Flutter Web) on Vercel (Free Hobby)
1. Add these GitHub Repository Secrets:
   - `API_BASE_URL`, `FIREBASE_WEB_API_KEY`, `FIREBASE_WEB_APP_ID`, `FIREBASE_MESSAGING_SENDER_ID`, `FIREBASE_PROJECT_ID`
   - `VERCEL_TOKEN`, `VERCEL_ORG_ID`, `VERCEL_PROJECT_ID`
2. Push to `main` (or trigger `.github/workflows/deploy-admin-vercel.yml` manually) — it builds `flutter build web --release` and deploys `admin_web/build/web` to Vercel.

## 5. Build Android APK
```bash
cd mobile_app
flutter build apk --release --dart-define=API_BASE_URL=https://<your-render-app>.onrender.com
```
Output APK: `mobile_app/build/app/outputs/flutter-apk/app-release.apk`.

## 6. Daily AI Instagram Automation
1. Convert your Instagram account to **Professional (Business/Creator)** and link it to a **Facebook Page**.
2. Create a Meta App at [developers.facebook.com](https://developers.facebook.com) with `instagram_basic` & `instagram_content_publish`.
3. Get free API keys:
   - **Cloudflare Workers AI** (`CLOUDFLARE_ACCOUNT_ID`, `CLOUDFLARE_API_TOKEN`) — 10,000 free Neurons/day
   - **Google Gemini API** (`GEMINI_API_KEY`) via [aistudio.google.com](https://aistudio.google.com)
   - **Cloudinary** (`CLOUDINARY_CLOUD_NAME`, `CLOUDINARY_API_KEY`, `CLOUDINARY_API_SECRET`)
4. Add those secrets to GitHub Secrets (keep repo **public** for free GitHub Actions `schedule` cron in `.github/workflows/daily-instagram.yml`).
5. *(Optional Bonus)* Run `docker compose -f automation/docker-compose.n8n-waha.yml up -d` on a machine with Docker Desktop to use local **n8n** + **WAHA** WhatsApp Status.
