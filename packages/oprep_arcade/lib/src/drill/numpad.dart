/// Number-pad answer entry (the arithmetic variant): type digits on a big 0–9 pad.
///
/// Instant reward: the answer is accepted the moment the typed value equals it; it is
/// judged wrong once as many digits as the answer has were typed and they differ.
enum NumPadStatus { typing, correct, wrong }

class NumPadInput {
  NumPadInput(this.answer) : assert(answer >= 0);

  final int answer;
  String typed = '';
  NumPadStatus status = NumPadStatus.typing;

  int get maxLen => '$answer'.length;
  bool get done => status != NumPadStatus.typing;

  /// Adds digit [d] (0–9). A leading zero is ignored unless the answer is 0.
  NumPadStatus type(int d) {
    if (done || d < 0 || d > 9) return status;
    if (typed.isEmpty && d == 0 && answer != 0) return status;
    typed += '$d';
    if (int.parse(typed) == answer) {
      status = NumPadStatus.correct;
    } else if (typed.length >= maxLen) {
      status = NumPadStatus.wrong;
    }
    return status;
  }

  void back() {
    if (done || typed.isEmpty) return;
    typed = typed.substring(0, typed.length - 1);
  }

  void clear() {
    if (done) return;
    typed = '';
  }
}
