class SafetyCheck {
  static final RegExp _risk = RegExp(
    r'magpakamatay|pagpapakamatay|mamatay na (ako|lang ako)|ayoko nang mabuhay|ayaw ko nang mabuhay|'
    r'saktan ang sarili|saktan ko ang sarili|kill myself|suicide|end my life|want to die|hurt myself',
    caseSensitive: false,
  );

  static bool isHighRisk(String text) => _risk.hasMatch(text);
}
