import SwiftUI

/// Extension on CompressionView to provide alert creation logic
/// for photo library errors encountered during compression.
extension CompressionView {
    
    /// Creates an Alert based on the current error state in the view model.
    /// Called from the `.alert(isPresented:)` modifier in CompressionView.
    func createAlert() -> Alert {
        if let photoError = viewModel.photoErrorForAlert {
            return createPhotoLibraryErrorAlert(for: photoError)
        } else if let genericError = viewModel.genericErrorForAlert {
            return Alert(
                title: Text("Compression Error"),
                message: Text(genericError.localizedDescription),
                dismissButton: .default(Text("OK"))
            )
        } else {
            return Alert(
                title: Text("Error"),
                message: Text("An unknown error occurred during compression."),
                dismissButton: .default(Text("OK"))
            )
        }
    }
    
    /// Creates a specific alert for PhotoLibraryError cases.
    private func createPhotoLibraryErrorAlert(for error: PhotoLibraryError) -> Alert {
        switch error {
        case .limitedAccessRequiresConfirmation:
            return Alert(
                title: Text("Limited Photo Access"),
                message: Text(error.localizedDescription),
                primaryButton: .default(Text("Manage Access")) {
                    presentLimitedLibraryPicker()
                },
                secondaryButton: .cancel()
            )
        case .accessDeniedOrRestricted:
            return Alert(
                title: Text("Photo Access Denied"),
                message: Text("The app needs access to your Photo Library to compress media. Please grant access in Settings."),
                primaryButton: .default(Text("Open Settings")) {
                    openAppSettings()
                },
                secondaryButton: .cancel()
            )
        case .unknownDeletionError:
            return Alert(
                title: Text("Deletion Error"),
                message: Text(error.localizedDescription),
                dismissButton: .default(Text("OK"))
            )
        }
    }
}
