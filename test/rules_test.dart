import 'package:c_learning/data/models.dart';
import 'package:c_learning/data/rules.dart';
import 'package:c_learning/widgets/code.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('legacy progress document id', () {
    test('matches Java String.hashCode', () {
      // Values from the JVM: "hello".hashCode() == 99162322,
      // "polygenelubricants".hashCode() == Int.MIN_VALUE.
      expect(javaStringHash('hello'), 99162322);
      expect(javaStringHash(''), 0);
      expect(javaStringHash('polygenelubricants'), -2147483648);
    });

    test('mirrors Kotlin absoluteValue % 100', () {
      expect(legacyProgressDocId('hello'), 'progress_22');
      expect(legacyProgressDocId('polygenelubricants'), 'progress_-48');
    });
  });

  group('streak', () {
    final now = DateTime(2026, 10, 26, 9);
    test('starts at 1', () => expect(nextStreak(current: 0, lastSignIn: null, now: now), 1));
    test('same day keeps it', () => expect(nextStreak(current: 4, lastSignIn: DateTime(2026, 10, 26, 1), now: now), 4));
    test(
      'yesterday extends it',
      () => expect(nextStreak(current: 4, lastSignIn: DateTime(2026, 10, 25, 23), now: now), 5),
    );
    test('a gap resets it', () => expect(nextStreak(current: 4, lastSignIn: DateTime(2026, 10, 23), now: now), 1));
  });

  test('levels every 100 XP', () {
    expect(levelForXp(0), 1);
    expect(levelForXp(99), 1);
    expect(levelForXp(100), 2);
    expect(levelFraction(250), 0.5);
  });

  test('difficulty follows mastery score', () {
    expect(Difficulty.forScore(0), Difficulty.easy);
    expect(Difficulty.forScore(11), Difficulty.medium);
    expect(Difficulty.forScore(21), Difficulty.hard);
    expect(difficultyMix('hard', 4), {'hard': 3, 'medium': 1});
    expect(difficultyMix('easy', 4), {'easy': 4});
  });

  group('progress', () {
    const p = UserProgress(topicIndex: 2, exerciseIndex: 1, score: 15, completedQuizzes: [1]);
    test('unlocks', () {
      expect(p.isTopicUnlocked(2), isTrue);
      expect(p.isTopicUnlocked(3), isFalse);
      expect(p.isExerciseUnlocked(2, 1), isTrue);
      expect(p.isExerciseUnlocked(2, 2), isFalse);
      expect(p.isExerciseCompleted(1, 9), isTrue);
      expect(p.isCurrentExercise(2, 1), isTrue);
    });
    test('topic fraction', () {
      expect(p.topicFraction(1, 5), 1);
      expect(p.topicFraction(2, 4), closeTo((1 + 0.5) / 4, 1e-9));
      expect(p.topicFraction(3, 4), 0);
    });
  });

  group('questions', () {
    test('blank parsing', () {
      final parts = parseBlanks('int [BLANK] = [BLANK];');
      expect(parts.whereType<BlankPart>().map((b) => b.position), [0, 1]);
      final numbered = parseBlanks('a [BLANK_2] b');
      expect(numbered.whereType<BlankPart>().single.position, 2);
    });

    test('fill in the blank ignores case and spaces by default', () {
      const q = FillInBlankQuestion(id: 'q', difficulty: Difficulty.easy, text: '', answers: ['printf']);
      expect(q.check('  PrintF '), isTrue);
      expect(q.check('scanf'), isFalse);
    });

    test('drag and drop answer formats', () {
      const options = ['int', 'char', 'main'];
      expect(DragDropQuestion.parseCorrectAnswers({'0': 'int', '1': 2}, options), {0: 0, 1: 2});
      expect(DragDropQuestion.parseCorrectAnswers(['main', 'char'], options), {0: 2, 1: 1});
      expect(DragDropQuestion.parseCorrectAnswers('char', options), {0: 1});
    });

    test('shuffling keeps answers correct', () {
      const mc = MultipleChoiceQuestion(
        id: 'm',
        difficulty: Difficulty.easy,
        text: '',
        choices: ['a', 'b', 'c', 'd'],
        correctIndex: 2,
      );
      for (var i = 0; i < 20; i++) {
        expect(mc.shuffled().correctChoice, 'c');
      }
      const dd = DragDropQuestion(
        id: 'd',
        difficulty: Difficulty.easy,
        text: '',
        options: ['x', 'y', 'z'],
        correctAnswers: {0: 2, 1: 0},
      );
      for (var i = 0; i < 20; i++) {
        final s = dd.shuffled();
        expect(s.options[s.correctAnswers[0]!], 'z');
        expect(s.options[s.correctAnswers[1]!], 'x');
      }
    });

    test('youtube ids', () {
      expect(extractYoutubeId('https://youtu.be/R0nFgio4Abs'), 'R0nFgio4Abs');
      expect(extractYoutubeId('https://www.youtube.com/watch?v=h-HBipu_1P0&t=3'), 'h-HBipu_1P0');
      expect(extractYoutubeId('R0nFgio4Abs'), 'R0nFgio4Abs');
      expect(extractYoutubeId('not a video'), isNull);
    });
  });

  group('prompt splitting', () {
    test('prose stays prose', () {
      final r = splitPrompt('How does the code in main() run?');
      expect(r.code, isNull);
    });
    test('code after a prompt line', () {
      final r = splitPrompt('What does this print?\nint x = 5;\nprintf("%d", x);');
      expect(r.prompt, 'What does this print?');
      expect(r.code, 'int x = 5;\nprintf("%d", x);');
    });
    test('lines split with blanks kept in place', () {
      final lines = splitIntoLines(parseBlanks('int [BLANK];\nreturn [BLANK];'));
      expect(lines.length, 2);
      expect(lines[1].whereType<BlankPart>().single.position, 1);
    });
  });
}
