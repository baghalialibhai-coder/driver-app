# Changelog — v1.1.0

## Admin Panel & Backend

* [Added] Driver subscription system with 0% commission plans (weekly, monthly, yearly and custom).
* [Added] Admin can assign free plans, cancel active subscriptions and set payment methods and expiry reminders.
* [Added] Subscription purchase via Wallet, Razorpay, Stripe and Paytm with history and auto expiry reminders.
* [Added] Phone and password login, forgot password with OTP for customers and drivers.
* [Added] Setting to enable or disable Mobile, Email, Google and Apple login.
* [Added] Route, places search and place details APIs for customer and driver apps.
* [Added] City wise banner filtering.
* [Added] Rich text editor and multi-language content for Privacy Policy, Terms & Conditions and About Us.
* [Added] New translations for admin panel and apps.
* [Improved] Duplicate payment protection for subscription purchase.
* [Fixed] Customer change password issue and language dropdown position in header.

## Customer App & Driver App

* [Added] Driver subscription plans with purchase, plan details, history and expiry reminder notification.
* [Added] Login with phone and password, forgot password with OTP and change password.
* [Added] Safety toolkit with share trip, emergency contact and verify your ride.
* [Added] Recent places, "Pay with" sheet, hold-to-confirm booking, quick chat replies and "Fastest" ride badge.
* [Added] Route, ETA and distance on driver navigation screen.
* [Improved] Redesigned customer UI: home, booking flow, ride selection, driver arriving, on-trip, chat and rating screens.
* [Improved] Route, places search and banners now load from backend APIs instead of Google APIs in the app.
* [Improved] App languages follow the backend list, with RTL support for Arabic.
* [Improved] Faster app startup, Outfit font, SVG assets and updated splash and launcher icons.
* [Improved] Better connection handling and Android toolchain upgraded.
* [Security] Removed Google Places key, .env file and logs that printed passwords and tokens.
* [Fixed] Crashes on logout, booking, wallet and profile update, plus chat, OTP, filter and location permission issues.
