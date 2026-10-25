# C Learning

A Duolingo-style app for learning the C programming language, built with
Flutter for Android, iOS, web, macOS and Windows. It is a rebuild of the
original Kotlin Android app ([cw-korn/cLearningApp](https://github.com/cw-korn/cLearningApp))
and uses the same Firebase project and course content.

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

`lib/firebase_options.dart` currently only has the Android app, which reuses
the app ID `com.example.clearningapp` registered for the original Kotlin app
(so its SHA-1 and Google sign-in keep working). To add web, iOS and macOS:

```bash
npm install -g firebase-tools
firebase login
dart pub global activate flutterfire_cli
flutterfire configure --project=senior-project-bec33
```

On iOS and macOS, Google sign-in also needs the reversed client ID URL
scheme from `GoogleService-Info.plist` added to `Info.plist`. Windows has no
Google sign-in for Firebase, so the app runs there but cannot sign in yet.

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

Progress is stored at `userProgress/{uid}`. The original app used a document
named from a hash of the uid, which several users could share; the first time
a learner opens this app, their old progress is copied over if that document
belongs to them.
