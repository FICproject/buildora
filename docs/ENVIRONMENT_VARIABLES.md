# BUILDORA 60 — Environment Variables Reference

> Structure & variable descriptions only. **Never commit actual secrets, private keys, or `.env` files to Git.**

---

## 1. NestJS Backend API (`services/backend/api`)

| Variable Name | Category | Required | Description |
|---|---|---|---|
| `NODE_ENV` | Runtime | Yes | `development`, `staging`, or `production` |
| `PORT` | Runtime | No (`3000`) | HTTP port (`10000` on Render) |
| `MONGODB_URI` | Database | Prod Yes | MongoDB Atlas connection string |
| `MONGODB_DATABASE` | Database | Yes | Target database name (e.g. `buildora60`) |
| `DEFAULT_TENANT_ID` | Tenancy | Yes | Fallback tenant identifier (`tenant-buildora-blr`) |
| `JWT_SECRET` | Security | Prod Yes | Secret used to sign/verify JWT tokens |
| `CORS_ALLOWED_ORIGINS` | Security | Yes | Comma-separated allowed web origins |
| `RAZORPAY_KEY_ID` | Payments | Prod Yes | Razorpay public key (`rzp_test_...` / `rzp_live_...`) |
| `RAZORPAY_KEY_SECRET` | Payments | Prod Yes | Razorpay server secret for payment verification |
| `RAZORPAY_WEBHOOK_SECRET` | Payments | Prod Yes | HMAC-SHA256 webhook verification secret |
| `SENDGRID_API_KEY` / `RESEND_API_KEY` | Email | Optional | Transactional email provider API key |
| `EMAIL_FROM` | Email | Optional | Verified sender email address |
| `TWILIO_ACCOUNT_SID` / `TWILIO_AUTH_TOKEN` / `TWILIO_PHONE_NUMBER` | SMS OTP | Optional | Twilio SMS gateway credentials |
| `MSG91_AUTH_KEY` / `MSG91_TEMPLATE_ID` | SMS OTP | Optional | MSG91 SMS gateway credentials |
| `ALLOW_DEV_OTP_FALLBACK` / `CUSTOMER_OTP_MODE` | Auth | No | Set `false` in production; `true`/`development` strictly for staging without SMS gateway |
| `AWS_REGION` / `AWS_ACCESS_KEY_ID` / `AWS_SECRET_ACCESS_KEY` / `AWS_S3_BUCKET` | Storage | Optional | Object storage credentials (future CloudFront/S3 migration) |
| `FIREBASE_SERVICE_ACCOUNT_JSON` | Push | Optional | Firebase Admin service account JSON (not yet wired in `package.json`) |
| `REDIS_HOST` / `REDIS_PORT` / `REDIS_PASSWORD` | Queue/Cache | Optional | Reserved in `.env.example`; not yet active in `package.json` |

---

## 2. Customer Website (`apps/customer-web`)

| Variable Name | Description |
|---|---|
| `VITE_API_URL` | Public backend API base URL (e.g. `https://buildora-vl8k.onrender.com/api/v1`) |
| `VITE_DEFAULT_TENANT_ID` | Default tenant ID header (`tenant-buildora-blr`) |

---

## 3. Customer Mobile Application (`mobile/customer-app`, via `--dart-define`)

| Flag Name | Default Behavior | Description |
|---|---|---|
| `ENV` | `production` (release) / `staging` (debug default) | `development`, `staging`, or `production` |
| `API_URL` | Env-resolved URL | Explicit API base URL override (use with `ENV=development` for local `localhost:3000`) |
| `STAGING_API_URL` | `https://buildora-vl8k.onrender.com/api/v1` | Optional custom staging backend URL |
| `TENANT_ID` | `tenant-buildora-blr` | Tenant isolation identifier |
| `FIREBASE_CONFIGURED` | `false` | Set `true` only when `google-services.json` / `GoogleService-Info.plist` are bundled |
