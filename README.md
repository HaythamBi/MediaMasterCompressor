# CompressAll — iOS Photo & Video Compressor

**Free to download · Ad-free · Open source (MIT) · Built with AI-assisted development**

CompressAll is a native iOS app for reclaiming storage by compressing photos and videos directly on the device. I built this personal project using AI-assisted software development, taking it from an idea through implementation, debugging, iteration, and App Store release.

[View on the App Store](https://apps.apple.com/app/id6745790807)

## Why I built CompressAll

One day, I wanted to compress a video so I could share it with my wife. I searched the App Store for a free app that would do the job, but I couldn't find one that met my needs. Instead of settling for a paid app, I decided to build my own.

That small, everyday problem became CompressAll: a free, ad-free iOS app that makes compressing photos and videos simple. I'm sharing the source under the MIT license so anyone can use it, learn from it, or improve it.

## Screenshots

<p align="center">
  <img src="docs/screenshots/media-selection.png" width="30%" alt="Media selection and batch filtering" />
  <img src="docs/screenshots/compression-settings.png" width="30%" alt="Compression quality and advanced settings" />
  <img src="docs/screenshots/compression-results.png" width="30%" alt="Compression results and storage savings" />
</p>

## Features

- Select photos and videos by album, media type, favorites, and minimum file size.
- Compress multiple media items in one batch, with progress and storage-savings summaries.
- Choose high, medium, or low compression quality.
- Compress videos using H.264 or HEVC, subject to device support.
- Optionally preserve metadata and replace originals after compression.
- Process media on-device without ads; optional donations support the app.

## Technical highlights

| Area | Technology |
| --- | --- |
| Native interface | Swift, SwiftUI |
| Media library | PhotoKit |
| Video encoding | AVFoundation |
| Architecture | View models, reusable UI components, dedicated services and managers |
| App support | StoreKit donations, local preferences, background task management |

The app separates media selection, compression orchestration, encoding, progress tracking, metadata handling, and saving to the library. Batch processing is designed to manage resource pressure while working with larger media collections.

## AI-assisted development

This project showcases AI-assisted engineering across the product lifecycle: planning features, iterating on Swift code, troubleshooting build and runtime issues, refining the user experience, and preparing a real application for App Store distribution.

## Build locally

1. Clone the repository and open `CompressAll.xcodeproj` in Xcode.
2. Select your own development team in Signing & Capabilities when building for a physical device.
3. Choose an iOS simulator or iPhone, then build and run.
4. Grant Photo Library access to test compression. A physical device is recommended for video encoding and realistic library performance.

The project targets iOS 15 or later. No private signing credentials or prebuilt archives are required in source control.

## Privacy

Core photo and video compression takes place on-device. See the [privacy policy](PRIVACY.md) for additional information. The app is free and does not display advertisements.

## License

CompressAll is open source under the [MIT License](LICENSE). You are welcome to use, modify, distribute, and contribute to the project. Issues and pull requests are welcome.
