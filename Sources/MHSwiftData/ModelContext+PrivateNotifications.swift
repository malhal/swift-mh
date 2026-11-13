//
//  ModelContext+Notifications.swift
//  swift-mh
//
//  Created by Malcolm Hall on 16/10/2026.
//


import MHFoundation
import SwiftData

public extension ModelContext {
    static let mh_didChange =  Notification.Name("_SwiftDataModelsChangedInContextNotificationPrivate")
    
}

