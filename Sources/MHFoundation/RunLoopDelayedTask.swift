//
//  RunLoopDelayedTask.swift
//  swift-mh
//
//  Created by Malcolm Hall on 09/11/2026.
//


import Foundation

class RunLoopDelayedTask {
    private var timer: Timer?

    func perform(after delay: TimeInterval, action: @escaping () -> Void) {
        // 1. Invalidate any existing pending timer (like cancelPreviousPerformRequests)
        timer?.invalidate()

        // 2. Create a non-repeating closure-based timer
        let newTimer = Timer.scheduledTimer(withTimeInterval: delay, repeats: false) { _ in
            action()
        }

        // 3. Optional: Add to common run loop modes so it fires correctly 
        // even during UI tracking/scrolling (or omit to pause during scroll)
        RunLoop.current.add(newTimer, forMode: .common)
        
        self.timer = newTimer
    }

    func cancel() {
        timer?.invalidate()
        timer = nil
    }
    
    deinit {
        // Crucial: Ensure the timer is ripped out of the run loop
        // if this object is deallocated prematurely.
        cancel()
    }
}
