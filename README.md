# LLM Calculator

A native Apple-platform tool that tells you whether a GGUF model will fit on
your Mac, iPhone, iPad, or Vision Pro — and how many concurrent requests you
can serve at a given context window.

Built with SwiftUI for iOS, macOS, and visionOS 26.1+.

## What it does

- **Browses GGUF models on Hugging Face** by popularity and search, with file
  sizes resolved per quant variant.
- **Computes exact KV-cache memory** by parsing the GGUF header
  (`block_count`, `head_count`, `head_count_kv`, `embedding_length`) for
  models you've downloaded — falls back to a calibrated estimate for
  browse-only models.
- **Reports compatibility** against the device you're running on, using
  `ProcessInfo.physicalMemory` and the OS-reported device class. No chip
  lookup tables, no hardcoded device catalog.

## Build it yourself

Clone, then create your local signing config:

```bash
cp Config/Signing.xcconfig.template Config/Signing.xcconfig
# edit Config/Signing.xcconfig and fill in your Apple Developer Team ID
```

Open `SelfHostLLM Calculator.xcodeproj` in Xcode 26+ and build, or:

```bash
xcodebuild -project "SelfHostLLM Calculator.xcodeproj" \
  -scheme "SelfHostLLM Calculator" \
  -destination 'platform=macOS' build
```

To run the unit tests:

```bash
xcodebuild -project "SelfHostLLM Calculator.xcodeproj" \
  -scheme "SelfHostLLM Calculator" \
  -destination 'platform=macOS' test
```

The repo is self-contained — no Swift Package Manager dependencies, no
CocoaPods, no Carthage. Just SwiftUI and Foundation.

## Architecture

`Core/Services/CalculatorEngine.swift` is the pure-struct calculator.
`Core/Services/GGUFHeaderReader.swift` parses GGUF v2/v3 headers without
loading model weights. `Features/Dashboard/` is the unified single screen.
`CLAUDE.md` has the full layout if you're poking around.

## Why I built this

I wanted a tool I'd actually trust before pulling a 30 GB GGUF onto a
laptop, and the answer "it depends on KV-cache" deserves to be a number,
not a vibe. Putting it on GitHub because the audience is devs, the math is
worth peer-reviewing, and the SwiftUI is worth borrowing.

## License

MIT — see [LICENSE](LICENSE).
