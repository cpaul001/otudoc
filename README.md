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

## Firebase and external services

Firebase Authentication handles email/password registration, sign-in, and the saved authentication session. Android Firebase configuration is included in android/app/google-services.json and lib/firebase_options.dart, and the Android build applies the Google Services plugin.

For the included Firebase project, the team must keep the Firebase project available and Email/Password sign-in enabled for evaluation. The evaluator can use the supplied test account without creating a separate Firebase project.

Supabase stores course memberships, document details and bookmarks in PostgreSQL and PDF files in a private bucket. The current discussion repository keeps messages in memory. Cloud Firestore and Firebase Storage are not dependencies of the current version.

The checked code does not require a separate paid API key or service-account credential. Keep private credentials and paid API keys out of the submission. If the team changes the backend or adds a service before submission, update these instructions with its setup requirements.

## Evaluation walkthrough

1. Sign in with the test account.
2. On Courses, search for CSCI 3101U. Join the course and choose Open course.
3. In Resources, select Upload resource. Choose a PDF already available on the Android device, enter a title, choose its type, semester, and material date, then upload it. A small team-created PDF is suitable. A PDF on the laptop must first be copied to the emulator, for example by dragging it onto the running emulator.
4. Confirm that the resource appears in the course list. Select it and choose Open to view the PDF.
5. Stop and relaunch the app. Reopen the course and check that the uploaded resource and PDF remain available. Sign in on another device with a different account, join the same course, and open the PDF. Use Save to bookmark it or Download PDF to choose a destination on the device.
6. Exercise search and the resource type filter. Delete an owned resource through its confirmation dialog and test Undo while the snackbar is visible.
7. Open the course's Discussion tab. Send a message and test the available delete/report actions. Discussion changes last for the current app session.
8. Open Settings from the drawer. Change dark mode and minimum text size, visit other screens, and restart the app to check that these preferences persist.

Seeded example resources have metadata but no attached PDF. Upload a real PDF in step 3 to evaluate the preview.

## Current limitations and final verification

These notes describe the locally inspected version. Recheck them against the final submitted code.

- Course membership is self-selected. Signed-in students can join a listed course to access its shared resources.
- Discussion messages and report flags are held in memory and reset when the app process restarts.
- Seeded resources cannot open a PDF because no file is attached.
- No notification or reminder implementation was found in the inspected source.
- The test account, complete Android workflow, and final build still require a team verification run.

Evaluate notifications and cloud data requests against the final submission guide and record results in the final report.

## Tests

From the Flutter project directory:

```bash
flutter analyze
flutter test
```

Automated test files are present in test/. These commands have not been run as part of this README update. Record actual device/emulator details, manual scenarios, results, and remaining issues in the final report.

## AI-use acknowledgement

OpenAI ChatGPT/Codex supported Flutter setup and troubleshooting, document preview implementation and styling, Git workflow guidance, and README editing. AI assistance also informed project structure, demo screenshots, and early UML design. Details of the tools used are documented in the final report.

## Final submission package

Place a copy of this README at the top level of the final ZIP. The Flutter project belongs under code/. Replace XX with the assigned group number.

```text
GroupXX_OTUDOC_Final.zip
├── README.md
├── report/
│   └── GroupXX_FinalReport.pdf
├── video/
│   └── GroupXX_FinalDemo.mp4
└── code/
    ├── lib/
    ├── android/
    ├── test/
    ├── pubspec.yaml
    └── pubspec.lock
```

Include any assets and other required Flutter project files with code/. The final report must cover the overview, feature mapping, architecture, changes since Part 2, testing and limitations, and a statement written by each member explaining their contribution.

The demo must show the submitted Android version, last at most 5 minutes, and be an MP4 no larger than 200 MB. Before packaging, run flutter clean and exclude build/, .dart_tool/, .git/, and IDE folders. Extract the ZIP on another computer and verify that the documented setup works. One group member submits the complete ZIP through Canvas by December 6, 2026, at the time shown on Canvas.

## Supabase course storage

Open this project in Android Studio, choose an Android device and run lib/main.dart. The Flutter configuration includes the OTUDOC project URL and publishable key. A standard run uses Firebase sign-in and Supabase without additional arguments.

Join a course to upload a PDF up to 10 MiB. Classmates can refresh the course hub to see new documents. Open a PDF and choose Save to add it to the Saved list, accessible from Courses. Download PDF writes a separate copy to a destination on the device. Author deletion hides the cloud resource and bookmarks immediately. A brief Undo restores them. A scheduled job removes the file and bookmarks after the Undo window. Earlier local uploads are visible to their original account on the original device.

### Backend deployment

The OTUDOC Supabase project uses Firebase third-party authentication for otudocs-f6b57. The SQL migrations in supabase/migrations are applied once in filename order. The November migration created the private course-pdfs bucket. Existing deployments with that bucket and its two owner-folder policies start with the December migrations.

Deploy the course-pdf Edge Function with the configuration in supabase/config.toml. Each Open checks the caller’s Firebase token and course membership through the Data API before streaming the PDF. The scheduled cleanup uses the public project key and a Storage policy limited to expired deletions. The course policies validate the Firebase issuer, audience, school email, user ID and membership. These checks also apply to valid Firebase tokens without a custom database role.

On Android, use **Take photo** in the course upload form, review the capture,
and submit it as a standalone JPEG. The camera-photo migration and updated
`course-pdf` Edge Function must both be deployed to the same Supabase project.
The function serves PDFs and camera JPEGs through the same membership check.

Verify a fresh author account, a second course member and a nonmember before release. Check upload, preview, bookmark, download, leave/rejoin, owner-only deletion, Undo, and permanent cleanup after the scheduled job runs.
