class SafetyCheck {
  static final RegExp _risk = RegExp(
    // Tagalog / Taglish
    r'magpakamatay|magpapakamatay|pagpapakamatay|mamatay na (ako|lang ako)|'
    r'gusto kong mamatay|gusto ko nang mamatay|ayoko nang mabuhay|'
    r'ayaw ko nang mabuhay|ayoko na mabuhay|wala nang saysay (ang )?buhay|'
    r'tapusin ang buhay|tapusin ko na (ang )?buhay|wakasan ang buhay|'
    r'saktan ang sarili|saktan ko ang sarili|sasaktan ko ang sarili|'
    r'mas mabuti pang mawala na ako|mas mabuti pang patay na lang|'
    r'magbibigti|magbigti|tumalon (ako )?(sa|mula)|uminom ng maraming gamot|'
    // English
    r"kill myself|killing myself|suicid|end my life|ending my life|take my own life|"
    r"want to die|wanna die|better off dead|don'?t want to (live|be alive)|"
    r"no reason to live|hurt myself|harm myself|cut myself|self[- ]harm|"
    r"end it all|not be here anymore|overdose on",
    caseSensitive: false,
  );

  static bool isHighRisk(String text) => _risk.hasMatch(text);
}
