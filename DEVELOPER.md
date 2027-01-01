# Developer Notes

CompressAll is organized around SwiftUI screens, view models, and reusable components. The data layer separates photo library access, image and video compression, metadata, saving, progress tracking, and StoreKit donation support.

| Directory | Responsibility |
| --- | --- |
| `CompressAll/Application` | Application lifecycle and constants |
| `CompressAll/Screens` | Media selection, compression, settings, and donations |
| `CompressAll/Components` | Shared UI and utilities |
| `CompressAll/Data/Managers` | Loading, caching, selection, and background tasks |
| `CompressAll/Data/Services` | Compression orchestration, encoding, saving, PhotoKit, and StoreKit |
| `CompressAll/Data/Models` | Media and compression models |
| `CompressAll/Resources` | App icons and localization |
| `CompressAll/SupportingFiles` | App configuration |

Use Xcode to build the project. Test access permissions, metadata retention, compression quality, saving results, cancellation, and large batches on a physical iPhone. Verify optional StoreKit donations in Apple's sandbox when appropriate.

See the [README](README.md) for setup instructions.
