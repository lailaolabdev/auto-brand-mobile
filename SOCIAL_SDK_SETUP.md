# Social SDK Setup Guide

This guide explains how to configure Facebook and TikTok SDKs for social media connection.

## 📱 Facebook SDK Setup

### Step 1: Create Facebook App

1. Go to [Facebook Developers](https://developers.facebook.com/apps)
2. Click **Create App**
3. Select **Business** type
4. Enter app name: "Auto Brand" (or your app name)
5. Add your business portfolio

### Step 2: Configure Facebook Login

1. In your app dashboard, go to **Add Products**
2. Find **Facebook Login** and click **Set Up**
3. Select **iOS** and **Android**
4. Note your **App ID** and **Client Token**

### Step 3: Add Required Permissions

In Facebook App Dashboard → **App Review** → **Permissions and Features**, request:

- `pages_manage_posts` - Post to Facebook Pages
- `pages_read_engagement` - Read page engagement
- `pages_show_list` - List user's pages
- `instagram_basic` - Basic Instagram access (if using Instagram)
- `instagram_content_publish` - Post to Instagram (if using Instagram)

### Step 4: Update iOS Configuration

Edit `ios/Runner/Info.plist`:

```xml
<!-- Replace YOUR_FACEBOOK_APP_ID with your actual App ID -->
<key>FacebookAppID</key>
<string>YOUR_FACEBOOK_APP_ID</string>

<key>FacebookClientToken</key>
<string>YOUR_FACEBOOK_CLIENT_TOKEN</string>

<!-- In CFBundleURLSchemes, update: -->
<string>fbYOUR_FACEBOOK_APP_ID</string>
```

**Example:** If your App ID is `123456789`, replace with:
- `YOUR_FACEBOOK_APP_ID` → `123456789`
- `fbYOUR_FACEBOOK_APP_ID` → `fb123456789`

### Step 5: Update Android Configuration

Edit `android/app/src/main/res/values/strings.xml`:

```xml
<string name="facebook_app_id">YOUR_FACEBOOK_APP_ID</string>
<string name="facebook_client_token">YOUR_FACEBOOK_CLIENT_TOKEN</string>
<string name="fb_login_protocol_scheme">fbYOUR_FACEBOOK_APP_ID</string>
```

**Example:** If your App ID is `123456789`:
```xml
<string name="facebook_app_id">123456789</string>
<string name="facebook_client_token">your_client_token_here</string>
<string name="fb_login_protocol_scheme">fb123456789</string>
```

### Step 6: Add Key Hashes (Android)

Generate your key hash:

```bash
# Debug key
keytool -exportcert -alias androiddebugkey -keystore ~/.android/debug.keystore | openssl sha1 -binary | openssl base64

# Release key (use your keystore)
keytool -exportcert -alias your-alias -keystore your-keystore.jks | openssl sha1 -binary | openssl base64
```

Add the key hashes in Facebook App Dashboard → **Settings** → **Basic** → **Key Hashes**

### Step 7: Add Bundle ID (iOS)

In Facebook App Dashboard → **Settings** → **Basic** → **iOS**:
- Add your **Bundle ID** (e.g., `com.yourcompany.autobrand`)

---

## 🎵 TikTok SDK Setup (Optional)

TikTok doesn't have a Flutter SDK, so we use OAuth browser flow.

### Step 1: Create TikTok App

1. Go to [TikTok for Developers](https://developers.tiktok.com/)
2. Create a new app
3. Note your **Client Key** and **Client Secret**

### Step 2: Configure OAuth

In TikTok Developer Portal:
- Add redirect URI: `https://your-api.com/api/v1/oauth/tiktok/callback`
- Add mobile redirect: `autobrand://oauth-callback`

### Step 3: Request Permissions

- `user.info.basic` - Basic user info
- `video.upload` - Upload videos
- `video.publish` - Publish videos

---

## 🔧 Backend Configuration

Make sure your backend has these environment variables:

```bash
# Facebook
FACEBOOK_APP_ID=your_app_id
FACEBOOK_APP_SECRET=your_app_secret

# TikTok
TIKTOK_CLIENT_KEY=your_client_key
TIKTOK_CLIENT_SECRET=your_client_secret

# Mobile Deep Link
MOBILE_APP_SCHEME=autobrand
```

---

## ✅ Testing

### Test Facebook Login

1. Run the app on a device/simulator
2. Go to Settings → Connect Accounts
3. Tap "Connect" on Facebook
4. Facebook app should open (or Safari if app not installed)
5. Authorize the app
6. Should return to app with "Connected" status

### Common Issues

| Issue | Solution |
|-------|----------|
| "App not configured" | Check App ID in Info.plist / strings.xml |
| "Invalid key hash" | Add debug key hash in Facebook Dashboard |
| Login opens then closes | Check URL scheme is correct |
| "Unauthorized" from backend | Verify backend has correct App Secret |

---

## 📚 Resources

- [Flutter Facebook Auth Package](https://pub.dev/packages/flutter_facebook_auth)
- [Facebook Login Documentation](https://developers.facebook.com/docs/facebook-login/)
- [TikTok Developer Documentation](https://developers.tiktok.com/doc/)

---

## 🚀 Quick Checklist

- [ ] Facebook App created
- [ ] App ID and Client Token obtained
- [ ] iOS Info.plist updated
- [ ] Android strings.xml updated
- [ ] Key hashes added (Android)
- [ ] Bundle ID added (iOS)
- [ ] Backend environment variables set
- [ ] Test login works on device

