/// रिकॉर्डिंग में बच्चे की आवाज़ (निदेशक, 27 दिसं 2026): केवल उसी की जाए जिसने ख़ुद "हाँ" दबाया।
/// जवाब न देना = नहीं। "नहीं" वाला क्लास में बोल सकता है, केवल रिकॉर्डिंग में उसकी आवाज़ नहीं।
class VoiceConsent {
  bool recording = false;
  final Map<String, bool> _said = {};

  /// नई रिकॉर्डिंग = सबसे नया सवाल; पिछली बार की "हाँ" अपने-आप नहीं चलती
  void start() {
    recording = true;
    _said.clear();
  }

  void stop() => recording = false;

  /// बच्चा बीच में फ़ैसला बदल सकता है: आख़िरी जवाब चलता है
  void answer(String uid, bool yes) => _said[uid] = yes;

  /// null = अभी जवाब नहीं
  bool? of(String uid) => _said[uid];
  bool allowed(String uid) => _said[uid] == true;

  /// बच्चों की मिली-जुली आवाज़ रिकॉर्डिंग में तभी मिले जब अभी जिनके माइक खुले हैं, सबने हाँ की हो
  bool mixNow(Iterable<String> openMics) => recording && openMics.every(allowed);
}
