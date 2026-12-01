//
//  TimeTracker.swift
//  ColourThief
//
//  Created by Kai Quan Tay on 1/12/26.
//

import Foundation

// poor man's Instruments
struct TimeTracker {
    private var storage: [(name: String, duration: TimeInterval)] = []
    private var startDate: Date? = nil

    init() {}

    mutating func start(time: Date = .now) {
        guard startDate == nil else {
            print("(!) TimeTracker.start called while time tracker was actively tracking")
            return
        }

        startDate = time
    }

    mutating func end(name: String, log: Bool = false, time: Date = .now) {
        guard let startDate else {
            print("(!) TimeTracker.end called while time tracker was not tracking")
            return
        }
        let duration = time.timeIntervalSince(startDate)

        // search for an existing storage
        if let existingIndex = storage.firstIndex(where: { $0.name == name }) {
            storage[existingIndex].duration += duration
        } else {
            storage.append((name, duration))
        }

        if log {
            print("[\(name)]: \(duration)s")
        }

        self.startDate = nil
    }

    func logAll() {
        for (name, duration) in storage {
            print("[\(name)]: \(duration)s")
        }
    }
}
