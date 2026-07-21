# Photo Cleaner

Free, local-first iOS photo cleaner MVP built with SwiftUI and PhotoKit.

## What works

- Requests read/write Photos access.
- Scans screenshots.
- Finds long/high-impact videos.
- Finds similar photos with a local difference hash.
- Preselects likely duplicates while keeping the best-resolution candidate.
- Deletes only after the user confirms the iOS Photos deletion prompt.
- Uploads nothing.

## Open in Xcode

Open `PhotoCleaner.xcodeproj`, select a real iPhone or simulator, set your development team and bundle identifier, then run.

This workspace currently has only Command Line Tools active, so `xcodebuild` cannot run here until full Xcode is selected with `xcode-select`.

## Next product steps

- Add a cleaner first-run summary: potential screenshots, videos, similar groups.
- Replace the simple icon before App Store submission.
- Add localized App Store positioning: "No ads. No subscription. Photos stay on device."
- Add a cache so repeated scans do not recompute every thumbnail.
- Add blur detection to recommend the weakest photo in each similar group.
