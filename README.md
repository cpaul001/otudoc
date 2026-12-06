# OTUDOC

OTUDOC is a Flutter Android application for Ontario Tech students to browse courses, organize PDF study resources, and discuss coursework. It was developed for CSCI 3101U Mobile Devices, Fall 2026.

## Group members

- Abinesh Jeevamohan (100923212)
- Raqeeb Akber (100980113)
- Clinton Paul-Chinka (100965438)
- Bisayo Awude (100871551)
- Andy Donghakia (100989635)
- Derrin Manoj (100926997)

## Requirements

- Flutter stable with bundled Dart 3.13.3 or a compatible newer Dart 3.x version, as required by pubspec.yaml.
- Android Studio with the Android SDK, Android SDK Command-line Tools, and Android Emulator installed.
- A standard Android emulator or Android phone with USB debugging enabled.
- Internet access to install dependencies and register or sign in through Firebase Authentication.
- VS Code with the Flutter extension or Android Studio can be used to edit and run the project.

Run the following to inspect your environment and review any outstanding Android SDK licenses:

```bash
flutter --version
flutter doctor
flutter doctor --android-licenses
```

Use the Android target for evaluation. New course PDFs use Supabase Storage. Android also retains earlier PDFs stored on the device.

## Build and run

### From the submitted ZIP

Extract the complete ZIP. Open a terminal in its code/ directory, which contains pubspec.yaml and pubspec.lock.

### From GitHub

```bash
git clone https://github.com/cpaul001/otudoc.git
cd otudoc
```

### Install dependencies and launch

1. Run flutter pub get in the Flutter project directory. Keep the submitted pubspec.lock to use the team's resolved package versions.
2. In Android Studio, open Tools > Device Manager, or More Actions > Virtual Device Manager from the welcome screen. Start an existing virtual phone and wait for its home screen.
3. Check that Flutter sees the Android device, then launch the app:

```bash
flutter devices
flutter run
```

If several devices are listed, select the Android emulator or phone. A specific device can be selected with flutter run -d DEVICE_ID, replacing DEVICE_ID with an ID from flutter devices.

To produce a debug APK:

```bash
flutter build apk --debug
```

The APK is generated at build/app/outputs/flutter-apk/app-debug.apk.

## Test account

Use the dedicated evaluation account:

- Email: test@ontariotechu.net
- Password: TESTER123

The first screen for a signed-out user is Sign Up. Follow the sign-in link to use the test account. A new account can also be created through Sign Up.

The team must verify this account against Firebase immediately before submission. Its credentials are carried over from the existing project README and have not been independently tested during this documentation update.

## **Evaluation walkthrough**

* **Authenticate:** Log in with an `@ontariotechu.net` test account or create a new school account.
* **Browse & join a course:** Use the bottom navigation bar to open **Courses**, search by course code or name (and/or toggle **All** / **Joined**), tap **Join course**, and tap **Open course** to enter the course hub.
* **Upload a resource:** In **Resources**, tap **Upload resource**, pick a PDF (or photo on shared storage) from the Android device, enter a title, select the resource type, semester, and material date, and tap **Upload**.
* **View/filter resources:** Confirm the uploaded resource appears in the list, open its details or tap it to view the PDF (or photo), and test the search box and resource **Type** dropdown filter.
* **Delete a resource:** Delete an owned resource from its details sheet or by long-pressing it (when available), confirm in the dialog, and verify the **UNDO** snackbar behaviour.
* **Use course discussion:** Still inside the course hub, switch to the **Discussion** tab, send a message, and long-press a message to test **Delete message** (for your own message) or **Report message** (for another user's message).
* **Adjust accessibility settings:** Open the navigation drawer from **Courses**, go to **Settings**, toggle **Dark mode** and select a minimum **Text size**, navigate across screens, and restart the app to verify the settings persist.
* **View the news feed:** Switch to the **Home** tab in the bottom bar to view the **Latest Ontario Tech** articles and tap a card to open it externally.

## Firebase and external services

Firebase Authentication handles email/password registration, sign-in, and the saved authentication session. Android Firebase configuration is included in android/app/google-services.json and lib/firebase_options.dart, and the Android build applies the Google Services plugin.

For the included Firebase project, the team must keep the Firebase project available and Email/Password sign-in enabled for evaluation. The evaluator can use the supplied test account without creating a separate Firebase project.

Supabase stores course memberships, document details and bookmarks in PostgreSQL and PDF files in a private bucket. The current discussion repository keeps messages in memory. Cloud Firestore and Firebase Storage are not dependencies of the current version.

The checked code does not require a separate paid API key or service-account credential. Keep private credentials and paid API keys out of the submission. If the team changes the backend or adds a service before submission, update these instructions with its setup requirements.


## AI-use acknowledgement

ChatGPT Codex supported Flutter setup and troubleshooting, document preview implementation and styling, Git workflow guidance, and README editing.

Google Gemini (Auto) was used to plan and generate the automated news-fee data pipeline (scrape.py and .github/workflows/update_news.yml), which scrapes up to 20 Ontario Tech news archive articles using requests and BeautifulSoup, exports them to a JSON file and publishes it to GitHub branch every three hours via GitHub Actions.


Prompt: “Write a Python script to scrape articles with title, url and image from https://news.ontariotechu.ca/, to a JSON file. Also, create a GitHub Actions workflow that runs periodically to update the contents of the file”
 
AI assistance also informed project structure, demo screenshots, and early UML design. 

