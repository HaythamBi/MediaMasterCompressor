import Foundation

extension DispatchSemaphore {
    /// Async-compatible wrapper for DispatchSemaphore.wait()
    /// Dispatches to a global background queue to avoid blocking the cooperative thread pool.
    func asyncWait() async {
        await withCheckedContinuation { continuation in
            DispatchQueue.global().async {
                self.wait()
                continuation.resume()
            }
        }
    }
}
