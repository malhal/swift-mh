//
//  ModelContext+PrivateNotifications.swift
//  swift-mh
//
//  Created by Malcolm Hall on 16/10/2026.
//

import MHFoundation
import SwiftData

public extension ModelContext {
    /// SwiftData's private notification, which `@Query` observes, posted when a context's models
    /// change, before they're saved. Read its `userInfo` with `ModelContextChanges`.
    ///
    /// - Warning: It isn't public API. Apple could rename or remove it in any release.
    static let mh_didChange = Notification.Name("_SwiftDataModelsChangedInContextNotificationPrivate")
}
