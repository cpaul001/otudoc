
# OTUDOC

## How to build and run the app

OTUDOC is a Flutter app for Android. You need the Flutter SDK (stable channel), Android Studio with the Flutter plugin, and an Android emulator or phone. Clone the repository with git clone https://github.com/cpaul001/otudoc.git, open the otudoc folder in Android Studio, and run flutter pub get in its terminal to download the packages. The project uses Firebase Authentication, sqflite, shared_preferences, path_provider and file_picker. Firebase is already configured (google-services.json and firebase_options.dart are included), so no extra setup is needed. Start an Android emulator, select it in the device dropdown (not Chrome or Windows, since local storage only works on Android), and press Run, or run flutter run. Sign in with the test account [email / password], or create a new account on the sign-up screen. On Windows, Developer Mode must be turned on (Settings → For developers) for Flutter to build projects that use plugins.


## Shared PDF uploads with Supabase

1. In the team's Supabase project, add Firebase as a third-party auth provider
   and register Firebase project `otudocs-f6b57`.
   See the [Supabase Firebase Auth guide](https://supabase.com/docs/guides/auth/third-party/firebase-auth).
2. Apply the SQL files in `supabase/migrations/` in filename order through the
   team's migration workflow or in the Supabase SQL Editor. The first migration
   creates the resource table and private bucket if needed. The second migration
   allows signed-in OTUDoc Firebase users to access cloud resources immediately,
   including accounts without manually assigned role claims.
3. Use the Supabase project URL and publishable key when launching Android.

   ```sh
   flutter run --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co \
     --dart-define=SUPABASE_PUBLISHABLE_KEY=YOUR_PUBLISHABLE_KEY
   ```

   In Android Studio, the same two flags go in the Flutter run configuration's
   Additional run args field. Use the publishable key for the app.

With both settings configured, upload a PDF under Resources and reopen the same
course on another device signed in with a second authorized Firebase account.
The second account should see and preview the shared PDF. PDFs are limited to
10 MB in cloud mode. Currently, signed-in OTUDoc users can see resources for any
listed course because Join and Leave are local. With both settings omitted,
the app uses local storage. Existing local PDFs stay on the device and can be
uploaded again when cloud mode is configured.

## Test account
Email: test@ontariotechu.net
Password: TESTER123
#### Please use this test account to sign in and evaluate the OTUDOC application.
## AI-Use Acknowledgement
Helped with deciding on project structure and demo screenshots, and early UML creation
# OTUDOC

## Project goal

OTUDOC is a Flutter app that gives students one place to organize their courses, share course materials, and discuss coursework with classmates.

## Group members

- Abinesh Jeevamohan (100923212)
- Raqeeb Akber (100980113)
- Clinton Paul-Chinka (100965438)
- Bisayo Awude
- Andy Donghakia (100989635)
- Derrin Manoj

