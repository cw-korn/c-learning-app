# C Learning

A Duolingo-style app for learning the C programming language, built with
Flutter for Android, iOS, web, macOS and Windows. It is a rebuild of my
original Kotlin Android app and uses the same Firebase project and course content.

![Three exercise screens: multiple choice, completing code, and fill in the blank](docs/preview.png)

*The app's exercise screens, shown with sample questions.*

## Features

- **Learning path:** units of short exercises laid out as a winding path,
  ending in a unit quiz.
- **Three exercise types:** multiple choice, fill in the blank, and
  drag-and-drop code completion, with C code shown in a syntax-highlighted
  editor view.
- **Mastery:** each answer is worth ±3 points toward a 30-point mastery
  target per exercise. Questions get harder at 11 and 21 points.
- **Unit quizzes:** every answer must be right to pass and unlock the next
  unit. Results include a review of mistakes.
- **Rewards:** XP and levels (100 XP per level), daily streaks, and 12 cat
  achievements.
- **Intro videos** for each unit, a progress dashboard, a leaderboard and a
  profile with light and dark themes.

## Running

```bash
flutter pub get
flutter run            # pick a device
flutter test
```

## Firebase setup

All platforms use the `senior-project-bec33` Firebase project; the
configuration is in `lib/firebase_options.dart`.

- **Android** reuses the app ID `com.example.clearningapp` registered for the
  original Kotlin app, so its SHA-1 and Google sign-in keep working.
- **iOS and macOS** share one Firebase iOS app (`com.cwkorn.cLearning`). The
  Google client ID and URL scheme are already in each `Info.plist`.
- **Web** signs in with a Google popup, falling back to a redirect if the
  browser blocks popups. Add your hosting domain under Firebase console →
  Authentication → Settings → Authorized domains before deploying.
- **Windows** has its own web-type Firebase app, but Firebase has no Google
  sign-in on Windows, so it cannot sign in yet.

To regenerate the configuration after adding apps:

```bash
dart pub global activate flutterfire_cli
flutterfire configure --project=senior-project-bec33
```

## Data model

| Collection | Contents |
| --- | --- |
| `topics` | Units (`topic_01`, …) with title and description |
| `exercises` | Exercises with `title`, `order` and a `topicId` reference |
| `lessons` | Intro videos (`content` is a YouTube URL) per topic |
| `questions` | Base question: `exerciseId`, `questionTypeId`, `difficultyLevel`, `isQuiz` |
| `mcqQuestions`, `fibQuestions`, `ddQuestions` | Question details by type |
| `users` | Profile, XP, level and streak |
| `userProgress` | Current topic, exercise, mastery score and passed quizzes |

Email addresses are not stored in the database, because signed-in users can read
each other's profiles for the leaderboard.

Progress is stored at `userProgress/{uid}`. The original app used a document
named from a hash of the uid, which several users could share; the first time
a learner opens this app, their old progress is copied over if that document
belongs to them.

## License

[MIT](LICENSE) for the code. The cat pictures in [assets/cats](assets/cats/LICENSE.md)
(`cat_level_*.png` and `cat_topic_*.png`) are not covered: all rights reserved, please
do not reuse them elsewhere. The bundled Nunito and JetBrains Mono fonts are under the [SIL Open Font License](assets/fonts/OFL.txt).
