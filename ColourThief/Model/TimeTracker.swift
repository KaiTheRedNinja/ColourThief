//
//  TimeTracker.swift
//  ColourThief
//
//  Created by Kai Quan Tay on 1/12/26.
//

import Foundation
import OrderedCollections

// poor man's Instruments
struct TimeTracker {
    private var storage: OrderedDictionary<String, TimeInterval> = [:]
    private var startDate: Date? = nil
    private let active: Bool

    init(active: Bool = true) { self.active = active }

    mutating func start(time: Date = .now) {
        guard active else { return }
        guard startDate == nil else {
            print("(!) TimeTracker.start called while time tracker was actively tracking")
            return
        }

        startDate = time
    }

    mutating func end(name: String, log: Bool = false, time: Date = .now) {
        guard active else { return }
        guard let startDate else {
            print("(!) TimeTracker.end called while time tracker was not tracking")
            return
        }
        let duration = time.timeIntervalSince(startDate)

        storage[name, default: 0] += duration

        if log {
            print("[\(name)]: \(duration)s")
        }

        self.startDate = nil
    }

    func logAll() {
        guard active else { return }
        print("\n----------------------")
        for (name, duration) in storage {
            print("[\(name)]: \(duration)s")
        }
        print("----------------------\n")
    }
}
