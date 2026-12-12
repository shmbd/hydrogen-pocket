# হাইড্রোজেন পকেট · Hydrogen Pocket

আপনার নিজের অফিশিয়াল **Google Gemini API Key (BYOK)** দিয়ে Android ফোনেই **`gemini-4-hydrogen`**, **`gemini-3.5-flash-lite`**, **`gemini-3.8-flash`**, **`gemini-3.6-flash`** (Free & Paid Tier) এবং **`gemini-4-neon`** / **`gemini-4-carbon`** (Paid Tier) ব্যবহার করার নেটিভ Android AI Studio ক্লায়েন্ট।

---

## প্রধান সুবিধাসমূহ

- **সরাসরি Gemini 4 Hydrogen ও ফ্রি-টিয়ার মডেল:** অফিশিয়াল `generativelanguage.googleapis.com` SSE স্ট্রিমিং (`streamGenerateContent?alt=sse`), লাইভ **Fetch Models** এবং কাস্টম মডেল ID (অসামঞ্জস্যপূর্ণ `*-live` / `*-tts` মডেল গার্ডসহ)।
- **চিন্তা প্রক্রিয়া (Thought Summary) ও টোকেন সাশ্রয়:** কলাপ্সিবল থিংকিং অ্যাকর্ডিয়ন, `low` / `medium` / `high` / `xhigh` (Hydrogen) কন্ট্রোল, স্বয়ংক্রিয় `minimal → low` ম্যাপিং, **`mediaResolution` (`Low` ~280 / `Medium` ~560 / `High` ~1120 tok)** এবং প্রতিটি উত্তরে রিয়েল-টাইম টোকেন কাউন্টার (`tok · think · cached`)।
- **মাল্টিমোডাল অ্যাটাচমেন্ট:** ক্যামেরা, গ্যালারি, PDF, অডিও এবং টেক্সট/কোড ফাইল বিশ্লেষণ (`<= 15 MB` ইনলাইন এবং `15–50 MB` স্বয়ংক্রিয় Gemini Files API আপলোড)।
- **সিস্টেম প্রম্পট ও বাংলা/ইংরেজি UI:** বাংলা টিউটর, অনুবাদক, কোডিং ও PDF বিশ্লেষক প্রিসেট, সার্চযোগ্য চ্যাট হিস্ট্রি, পিন/রিনেম/Markdown শেয়ার, ১-ট্যাপ কোড কপি, এবং Light / Dark / AMOLED Black থিম।
- **১০০% প্রাইভেট:** কোনো ব্যাকএন্ড সার্ভার নেই — আপনার API Key Android Keystore-এ এনক্রিপ্টেড অবস্থায় শুধু আপনার ফোনেই থাকে।

---

## ডাউনলোড ও ইনস্টল (Android)

**[GitHub Releases](https://github.com/shmbd/hydrogen-pocket/releases/latest)** থেকে ডাউনলোড করুন:

- **আধুনিক Android ফোন (প্রস্তাবিত, হালকা):** `HydrogenPocket-*-arm64-v8a.apk`
- **যেকোনো Android ডিভাইস (Universal):** `HydrogenPocket-*-universal.apk`

ইনস্টল করার পর **সেটিংস → API Key** স্ক্রিনে [Google AI Studio](https://aistudio.google.com/apikey) থেকে নেওয়া আপনার API Key বসিয়ে **Key যাচাই ও মডেল লোড করুন** চাপুন।

---

## সোর্স থেকে বিল্ড (ডেভেলপার)

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release --split-per-abi
```

## লাইসেন্স

MIT License — বিস্তারিত [LICENSE](LICENSE) দেখুন।
