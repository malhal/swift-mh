//
//  RunLoopDelayedTask.swift
//  swift-mh
//
//  Created by Malcolm Hall on 09/11/2026.
//


import Foundation

/// Performs an action after a delay on the main run loop, replacing any action still pending.
@MainActor
public final class RunLoopDelayedTask {
    private var timer: Timer?

    public init() { }

    public func perform(after delay: TimeInterval, action: @escaping @MainActor () -> Void) {
        // 1. Invalidate any existing pending timer (like cancelPreviousPerformRequests)
        timer?.invalidate()

        // 2. Create a non-repeating closure-based timer
        let newTimer = Timer.scheduledTimer(withTimeInterval: delay, repeats: false) { _ in
            // Scheduled on the main run loop, because this class is main actor isolated.
            MainActor.assumeIsolated {
                action()
            }
        }

        // 3. Optional: Add to common run loop modes so it fires correctly 
        // even during UI tracking/scrolling (or omit to pause during scroll)
        RunLoop.current.add(newTimer, forMode: .common)
        
        self.timer = newTimer
    }

    public func cancel() {
        timer?.invalidate()
        timer = nil
    }
    
    isolated deinit {
        // Crucial: Ensure the timer is ripped out of the run loop
        // if this object is deallocated prematurely.
        cancel()
    }
}
