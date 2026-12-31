import 'daily_question_state.dart';
import '../../today/presentation/providers/today_signal.dart';

class TomorrowQuestion {
  const TomorrowQuestion({required this.text, required this.mine});

  final String text;
  final bool mine;
}

/// The partner already wrote tomorrow's question.
class TomorrowTaken implements Exception {
  const TomorrowTaken();
}

abstract class QuestionRepository {
  Future<TomorrowQuestion?> tomorrowsQuestion(String coupleId);

  /// Reads it once, without staying connected.
  Future<DailyQuestionState> todaysQuestion(String coupleId);

  /// Looks again whenever [again] says so.
  Stream<DailyQuestionState> watchDailyQuestion(
    String coupleId, {
    Stream<LookAgain>? again,
  });

  Future<void> submitAnswer(String connectionId, String answer, String guess);

  Future<void> editAnswer(String connectionId, String answer, String guess);

  Future<void> scheduleQuestionForTomorrow(String coupleId, String newQuestion);
}
