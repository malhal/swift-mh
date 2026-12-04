//
//  CKSyncEngine+ForceFetch.swift
//  swift-mh
//
//  Created by Malcolm Hall on 04/12/2026.
//
import CloudKit

extension CKSyncEngine {
    /// Fetches changes now, even if the engine doesn't know there are any, e.g. for testing on simulators,
    /// which rarely get pushes.
    ///
    /// The engine only fetches on its own when the app comes back from the background, at most once every
    /// 55–77 seconds, and `fetchChanges()` alone only asks the server for database changes once the engine
    /// knows there are some. So this first sets the engine's `needsToFetchDatabaseChanges`, with CloudKit's SPI
    /// `setNeedsToFetchChanges()`, then calls `fetchChanges()`. If the SPI is gone, it only calls
    /// `fetchChanges()`.
    public func forceFetchChanges() async throws {
        if let setNeedsToFetchChangesMethod {
            // A Swift method takes self in the register a closure takes its context in, so a closure made of
            // the method and the engine calls the method on the engine.
            let call = unsafeBitCast((setNeedsToFetchChangesMethod, self), to: (() -> Void).self)
            call()
        }
        try await fetchChanges()
    }
}

/// CloudKit's SPI `CKSyncEngine.setNeedsToFetchChanges()`, or nil if it's gone.
nonisolated(unsafe) private let setNeedsToFetchChangesMethod: UnsafeMutableRawPointer? = {
    let defaultHandle = UnsafeMutableRawPointer(bitPattern: -2)    // RTLD_DEFAULT: every loaded image
    return dlsym(defaultHandle, "$s8CloudKit12CKSyncEngineC22setNeedsToFetchChangesyyF")
}()
