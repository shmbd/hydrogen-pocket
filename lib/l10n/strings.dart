class AppStrings {
  final String lang;
  const AppStrings(this.lang);

  bool get isBn => lang == 'bn';

  String get appTitle => isBn ? 'হাইড্রোজেন পকেট' : 'Hydrogen Pocket';
  String get appSubtitle => isBn
      ? 'Gemini 4 Hydrogen ও ফ্রি-টিয়ার AI Studio মোবাইল ক্লায়েন্ট'
      : 'AI Studio Client for Gemini 4 Hydrogen & Free-Tier Models';

  String get newChat => isBn ? 'নতুন চ্যাট' : 'New Chat';
  String get searchChats => isBn ? 'চ্যাট খুঁজুন…' : 'Search chats…';
  String get settings => isBn ? 'সেটিংস' : 'Settings';
  String get parameters => isBn ? 'মডেল সেটিংস' : 'Parameters';
  String get noChatsYet => isBn ? 'এখনো কোনো চ্যাট নেই' : 'No chats yet';
  String get pinned => isBn ? 'পিন করা' : 'Pinned';
  String get recent => isBn ? 'সাম্প্রতিক' : 'Recent';
  String get pinChat => isBn ? 'পিন করুন' : 'Pin';
  String get unpinChat => isBn ? 'আনপিন করুন' : 'Unpin';
  String get exportMarkdown =>
      isBn ? 'Markdown শেয়ার করুন' : 'Share as Markdown';
  String get deleteChat => isBn ? 'মুছে ফেলুন' : 'Delete';
  String get renameChat => isBn ? 'নাম পরিবর্তন' : 'Rename';
  String get cancel => isBn ? 'বাতিল' : 'Cancel';
  String get save => isBn ? 'সেভ করুন' : 'Save';
  String get apply => isBn ? 'প্রয়োগ করুন' : 'Apply';
  String get retry => isBn ? 'আবার চেষ্টা করুন' : 'Retry';
  String get copied => isBn ? 'ক্লিপবোর্ডে কপি হয়েছে' : 'Copied to clipboard';
  String get copy => isBn ? 'কপি' : 'Copy';
  String get share => isBn ? 'শেয়ার' : 'Share';
  String get regenerate => isBn ? 'পুনরায় উত্তর' : 'Regenerate';
  String get editAndResend => isBn ? 'সম্পাদনা করুন' : 'Edit & resend';
  String get stopGenerating => isBn ? 'থামান' : 'Stop';

  String get apiKeyMissingTitle =>
      isBn ? 'শুরু করতে আপনার Gemini API Key দিন' : 'Add your Gemini API Key to begin';
  String get apiKeyMissingDesc => isBn
      ? 'আপনার API key শুধু এই ফোনের এনক্রিপ্টেড Keystore-এ থাকবে এবং সরাসরি Google-এর অফিশিয়াল API-তে যুক্ত হবে।'
      : 'Your API key stays encrypted in Android Keystore on this device and connects directly to Google’s official API.';
  String get openSettings => isBn ? 'API Key সেট করুন' : 'Set API Key';
  String get getApiKey => isBn ? 'AI Studio থেকে Key নিন' : 'Get Key from AI Studio';

  String get composerHint => isBn
      ? 'যেকোনো প্রশ্ন লিখুন, অথবা ছবি / PDF যুক্ত করুন…'
      : 'Ask anything, or attach an image or PDF…';
  String get attachTitle => isBn ? 'ফাইল বা ছবি যুক্ত করুন' : 'Attach File or Image';
  String get attachCamera => isBn ? 'ক্যামেরা দিয়ে ছবি তুলুন' : 'Take Photo (Camera)';
  String get attachGallery => isBn ? 'গ্যালারি থেকে ছবি নির্বাচন করুন' : 'Select Photos (Gallery)';
  String get attachPdfOrFile =>
      isBn ? 'PDF, অডিও বা টেক্সট ফাইল সিলেক্ট করুন' : 'Select PDF, Audio, or Text File';
  String get uploadingFile =>
      isBn ? 'বড় ফাইল Gemini Files API-তে আপলোড হচ্ছে…' : 'Uploading large file via Files API…';
  String get thinkingInProgress => isBn ? 'চিন্তা করছে…' : 'Thinking…';
  String get thoughtProcess => isBn ? 'চিন্তা প্রক্রিয়া (Thinking)' : 'Thought Process';

  String get selectModel => isBn ? 'মডেল নির্বাচন করুন' : 'Select Model';
  String get freeModelsHeading =>
      isBn ? 'ফ্রি ও পেইড টিয়ার মডেল' : 'Free & Paid Tier Models';
  String get paidModelsHeading =>
      isBn ? 'পেইড টিয়ার ফ্ল্যাগশিপ' : 'Paid Tier Flagship';
  String get liveModelsHeading =>
      isBn ? 'আপনার API Key-এর সক্রিয় মডেল' : 'Live Models for Your Key';
  String get fetchModels => isBn ? 'লাইভ মডেল লোড' : 'Fetch Live Models';
  String get fetchingModels => isBn ? 'লোড হচ্ছে…' : 'Fetching…';
  String get customModelLabel => isBn ? 'কাস্টম মডেল ID' : 'Custom Model ID';
  String get customModelHint => 'e.g. gemini-4-hydrogen';
  String get useCustomModel => isBn ? 'ব্যবহার করুন' : 'Use';
  String get badgeFree => 'FREE';
  String get badgePaid => 'PAID';

  String get thinkingLevel => isBn ? 'থিংকিং লেভেল (Reasoning)' : 'Thinking Level';
  String get thinkingG4Hint => isBn
      ? 'Gemini 4 মডেলে Minimal স্বয়ংক্রিয়ভাবে Low হিসেবে চলে (সর্বনিম্ন টোকেন খরচ)।'
      : 'On Gemini 4 models, Minimal automatically maps to Low (lowest token burn).';
  String get showThoughtsLabel =>
      isBn ? 'চিন্তা প্রক্রিয়া দেখান (Thought Summary)' : 'Show Thought Summaries';
  String get mediaResolutionLabel =>
      isBn ? 'ছবি ও PDF ডিটেইল (Token সাশ্রয়)' : 'Image & PDF Detail (Token Saver)';
  String get resLow => isBn ? 'Low (~280 tok · সাশ্রয়ী)' : 'Low (~280 tok · Saver)';
  String get resMedium => isBn ? 'Medium (~560 · ডিফল্ট)' : 'Medium (~560 · Balanced)';
  String get resHigh => isBn ? 'High (~1120 · সূক্ষ্ম)' : 'High (~1120 · Crisp)';
  String get googleSearchLabel =>
      isBn ? 'Google Search গ্রাউন্ডিং' : 'Google Search Grounding';
  String get googleSearchNote => isBn
      ? 'Paid টিয়ারে প্রতি মাসে ৫,০০০ সার্চ ফ্রি (ফ্রি টিয়ারে সাপোর্ট না করলে স্বয়ংক্রিয়ভাবে বাদ দেবে)।'
      : 'Paid tier includes 5,000 free searches/mo (auto-disabled if unsupported on Free tier).';
  String get systemPromptLabel =>
      isBn ? 'সিস্টেম ইনস্ট্রাকশন (AI-এর ভূমিকা)' : 'System Instruction';
  String get systemPromptHint => isBn
      ? 'যেমন: সংক্ষেপে বাংলায় উত্তর দিন…'
      : 'e.g. Answer concisely in Bangla…';
  String get presetLabel => isBn ? 'প্রিসেট সিলেক্ট করুন' : 'Select Preset';
  String get sourcesHeading => isBn ? 'উৎসসমূহ' : 'Sources';

  String get switchToFlashLite => isBn
      ? 'gemini-3.5-flash-lite দিয়ে চেষ্টা করুন'
      : 'Switch to gemini-3.5-flash-lite & Retry';
  String get dailyQuotaHint => isBn
      ? 'এই মডেলের দৈনিক ফ্রি কোটা শেষ হয়েছে। একই API key দিয়ে gemini-3.5-flash-lite-এ চালাতে পারেন।'
      : 'Daily quota reached on this model. You can switch to gemini-3.5-flash-lite on the same API key.';

  // Settings screen
  String get apiKeySection => isBn ? 'Google Gemini API Key' : 'Google Gemini API Key';
  String get apiKeySaved =>
      isBn ? 'API key এনক্রিপ্টেড Keystore-এ সেভ হয়েছে।' : 'API key saved securely in Keystore.';
  String get testKeyAndFetch =>
      isBn ? 'Key যাচাই ও মডেল লোড করুন' : 'Verify Key & Fetch Models';
  String get clearKey => isBn ? 'Key মুছুন' : 'Clear Key';
  String get defaultsSection => isBn ? 'ডিফল্ট মডেল ও টোকেন সেটিংস' : 'Default Model & Token Settings';
  String get appearanceSection => isBn ? 'ভাষা ও থিম' : 'Language & Theme';
  String get languageLabel => isBn ? 'অ্যাপের ভাষা' : 'App Language';
  String get themeLabel => isBn ? 'থিম নির্বাচন করুন' : 'Select Theme';
  String get themeSystem => isBn ? 'সিস্টেম' : 'System';
  String get themeLight => isBn ? 'লাইট' : 'Light';
  String get themeDark => isBn ? 'ডার্ক' : 'Dark';
  String get themeAmoled => 'AMOLED';
  String get dataSection => isBn ? 'ডাটা ও স্টোরেজ' : 'Data & Storage';
  String get clearAllChats => isBn ? 'সব চ্যাট হিস্ট্রি মুছুন' : 'Clear All Chat History';
  String get clearAllConfirm => isBn
      ? 'সব সংরক্ষিত চ্যাট স্থায়ীভাবে মুছে ফেলতে চান?'
      : 'Permanently delete all saved conversations?';
  String get chatsCleared => isBn ? 'সব চ্যাট মুছে ফেলা হয়েছে।' : 'All chats cleared.';
  String get aboutSection => isBn ? 'অ্যাপ সম্পর্কে' : 'About';
  String get privacyFooter => isBn
      ? 'কোনো ব্যাকএন্ড সার্ভার নেই — আপনার API key ও চ্যাট শুধুমাত্র আপনার ফোনেই থাকে।'
      : 'Zero backend servers — your API key and chats stay strictly on your device.';

  // Starter cards
  List<({String title, String subtitle, String prompt})> get starterPrompts => isBn
      ? const [
          (
            title: 'PDF বা বইয়ের পাতা বিশ্লেষণ',
            subtitle: 'নিচে + চেপে PDF বা ছবি যুক্ত করে সারসংক্ষেপ নিন',
            prompt: 'আমার সংযুক্ত ডকুমেন্টটির মূল বিষয়বস্তু সহজ বাংলায় পয়েন্ট আকারে ব্যাখ্যা করুন।',
          ),
          (
            title: 'কঠিন বিষয়ের সহজ ব্যাখ্যা',
            subtitle: 'Hydrogen-এর গভীর রিজনিং দিয়ে বুঝে নিন',
            prompt: 'কোয়ান্টাম কম্পিউটিং কীভাবে কাজ করে? বাস্তব উদাহরণসহ সহজ বাংলায় বুঝিয়ে দিন।',
          ),
          (
            title: 'ইংরেজি ↔ বাংলা অনুবাদ',
            subtitle: 'স্বাভাবিক ও প্রাঞ্জল অনুবাদ তৈরি করুন',
            prompt: 'নিচের অনুচ্ছেদটি প্রাঞ্জল বাংলায় অনুবাদ করুন এবং কঠিন শব্দগুলোর অর্থ ব্যাখ্যা করুন:\n\n',
          ),
          (
            title: 'কোডিং ও ডিবাগিং সহায়তা',
            subtitle: 'Python, Dart, JS বা যেকোনো কোড সমাধান',
            prompt: 'একটি পরিষ্কার ও দ্রুত Python স্ক্রিপ্ট লিখে দিন যা একটি ফোল্ডারের সব ছবি রিসাইজ করবে।',
          ),
        ]
      : const [
          (
            title: 'Analyze a PDF or Photo',
            subtitle: 'Tap + below to attach a PDF or snap a page',
            prompt: 'Summarize the key points of my attached document clearly with bullet points.',
          ),
          (
            title: 'Deep Reasoning with Hydrogen',
            subtitle: 'Step-by-step explanation with thought summary',
            prompt: 'Explain how transformer attention works intuitively with a concrete example.',
          ),
          (
            title: 'Translate Bangla ↔ English',
            subtitle: 'Natural, context-aware translation',
            prompt: 'Translate the following text naturally while preserving tone and nuance:\n\n',
          ),
          (
            title: 'Code & Debug Helper',
            subtitle: 'Clean snippets with 1-tap copy',
            prompt: 'Write a clean, well-structured Python script to batch-resize images in a folder.',
          ),
        ];
}
