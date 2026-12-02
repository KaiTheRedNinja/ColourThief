//
//  DBScan.swift
//  ColourThief
//
//  Created by Kai Quan Tay on 1/12/26.
//

import Foundation

struct DBScan: ClusteringAlgorithm {
    var epsilon: CGFloat = 8.0 // idk a random value?
    var minPoints: Int = 5 // minimum number of pixels in the immediate neighbourhood

    var groupNoise: Bool = true // if noise should be grouped. If set to false, noise is not assigned a cluster.

    func cluster(pixels: [Lab]) -> (clusters: [ColorCluster], assignments: [Int]) {
        guard !pixels.isEmpty, epsilon > 0, minPoints > 0 else {
            print("Pixels, epsilon, and minPoints must all be > 0")
            return ([], [])
        }

        let count = pixels.count
        let epsilonSquared = epsilon * epsilon // we use this so we dont need to do an expensive sqrt for distances

        // build the spacial grid
        var grid: [LabCell: [Int]] = [:]

        for (index, pixel) in pixels.enumerated() {
            let cell = makeCell(forLab: pixel)
            grid[cell, default: []].append(index)
        }

        var tracker = TimeTracker()

//        var neighbourTracker = TimeTracker()
        // find neighbouring pixels, first by using LabCell then looking at individual distances
        func neighbours(ofIndex pixelIndex: Int) -> [Int] {
//            neighbourTracker.start()
            let pixel = pixels[pixelIndex]
            let cell = makeCell(forLab: pixel)

            var results: [Int] = []

            for dl in -1...1 { for da in -1...1 { for db in -1...1 {
                let adjacent = LabCell(
                    l: cell.l + dl,
                    a: cell.a + da,
                    b: cell.b + db
                )

                guard let cellCandidates = grid[adjacent] else {
                    // no candidates in this adjacent cell
                    continue
                }

                // do a better index check to make sure they're no more than `epsilon` away
                for candidateIndex in cellCandidates {
                    let candidate = pixels[candidateIndex]
                    let distanceSquared = candidate.colorDistance(to: pixel)
                    if distanceSquared <= epsilonSquared { // NOTE: we use epsilon squared here bc colorDistance is not sqrt-ed
                        // it works! Add to results
                        results.append(candidateIndex)
                    }
                }
            }}}

//            neighbourTracker.end(name: "Neighbours")

            return results
        }

        // Do the DBScan, with assignments where -2 = unvisited, -1 = noise (not near enough to any cluster), >=0 = cluster index
        var assignments: [Int] = .init(repeating: -2, count: count)
        var clusterCount: Int = 0

        // for each pixel...
        tracker.start()
        for pixelIndex in 0..<count {
//            if pixelIndex%100 == 0 {
                print("Pixel \(pixelIndex) / \(count) - \(100 * CGFloat(pixelIndex) / CGFloat(count))%")
//            }

            // make sure it isnt already processed
            guard assignments[pixelIndex] == -2 else { continue }

            // determine how many neighbours it has, short circuit early if not enough neighbours
            let seedNeighbours = neighbours(ofIndex: pixelIndex)
            guard seedNeighbours.count >= minPoints else {
                // assign this pixel as noise
                assignments[pixelIndex] = -1
                continue
            }

            // create a new cluster
            let currentClusterIndex = clusterCount
            clusterCount += 1

            // assign the current pixel to the cluster
            assignments[pixelIndex] = currentClusterIndex

            // expand the cluster by finding the neighbours of each pixel, but EXCLUDING ones already found.
            var queue = seedNeighbours
            var queued = Set(seedNeighbours)
            var cursor = 0 // instead of deleting from the queue, we just move the cursor up

            while cursor < queue.count {
                let queuePixelIndex = queue[cursor]
                defer { cursor += 1 }

                let assignment = assignments[queuePixelIndex]

                // point must be unassigned
                guard assignment == -2 else {
                    if assignment == -1 {
                        // border point, we add but then continue, since border points cannot add to the cluster
                        assignments[queuePixelIndex] = currentClusterIndex
                    }

                    // already assigned, ignore
                    continue
                }

                // assign the point, add its neighbours to queue
                assignments[queuePixelIndex] = currentClusterIndex
                let leafNeighbours = neighbours(ofIndex: queuePixelIndex)
                guard leafNeighbours.count >= minPoints else { continue } // point must be able to contribute
                for leafNeighbour in leafNeighbours where queued.insert(leafNeighbour).inserted {
                    // add to queue if not already in
                    queue.append(leafNeighbour)
                }
            }
        }
        tracker.end(name: "Assigning points to clusters")

        tracker.start()
        // create a backup cluster if no clusters were formed (e.g. too many different colours)
        if clusterCount == 0 {
            print("Huh somehow we don't have any clusters????")
            let centerOfAll = Lab(
                l: pixels.reduce(0.0, { $0 + $1.l }) / CGFloat(count),
                a: pixels.reduce(0.0, { $0 + $1.a }) / CGFloat(count),
                b: pixels.reduce(0.0, { $0 + $1.b }) / CGFloat(count)
            )

            return (
                [ColorCluster(center: centerOfAll, count: count)],
                Array(repeating: 0, count: count)
            )
        }

        // create actual blank clusters, one per cluster index
        var clusters: [ColorCluster] = []

        // add pixels that belong to clusters
        func calculateCenters() {
            clusters = (0..<clusterCount).map { _ in
                ColorCluster(center: .init(l: 0, a: 0, b: 0), count: 0)
            }
            var workingCenters = Array(repeating: (l: CGFloat.zero, a: CGFloat.zero, b: CGFloat.zero, num: 0), count: clusterCount)
            for (pixelIndex, pixel) in pixels.enumerated() {
                let clusterIndex = assignments[pixelIndex]
                if clusterIndex >= 0 {
                    clusters[clusterIndex].count += 1
                    workingCenters[clusterIndex].l += pixel.l
                    workingCenters[clusterIndex].a += pixel.a
                    workingCenters[clusterIndex].b += pixel.b
                    workingCenters[clusterIndex].num += 1
                }
            }

            // calculate centers of clusters
            for clusterIndex in 0..<clusterCount {
                let workingCenter = workingCenters[clusterIndex]
                clusters[clusterIndex] = ColorCluster(
                    center: Lab(
                        l: workingCenter.l / CGFloat(workingCenter.num),
                        a: workingCenter.a / CGFloat(workingCenter.num),
                        b: workingCenter.b / CGFloat(workingCenter.num)
                    ),
                    count: workingCenter.num
                )
            }
        }
        calculateCenters()
        tracker.end(name: "Creating clusters and centers")

        // assign noise to its nearest cluster
        if groupNoise {
            tracker.start()
            for (pixelIndex, pixel) in pixels.enumerated() where assignments[pixelIndex] == -1 {
                var bestClusterIndex = -1 // we will eventually assign one so we just use -1 as a placeholder
                var bestDist = CGFloat.infinity

                for clusterIndex in 0..<clusterCount {
                    let dist = pixel.colorDistance(to: clusters[clusterIndex].center)
                    if dist < bestDist {
                        bestDist = dist
                        bestClusterIndex = clusterIndex
                    }
                }

                assignments[pixelIndex] = bestClusterIndex
                clusters[bestClusterIndex].count += 1
            }
            tracker.end(name: "Assigning noise to a cluster")

            // recalculate centers after assigning noise.
            calculateCenters()
        }

        tracker.logAll()

        return (clusters, assignments)
    }

    func simplify(
        clusters: [ColorCluster],
        assignments: [Int],
        maxClusters: Int
    ) -> (clusters: [ColorCluster], assignments: [Int]) {
        var mutableClusters = clusters
        var mutableAssignments = assignments

        var removedClusters: Set<Int> = []
        while clusters.count - removedClusters.count > maxClusters {
            // determine which two clusters have the closest centers
            var bestClusterPair = (-1, -1)
            var bestDistance = CGFloat.infinity
            for i in 0..<(clusters.count - 1) {
                guard !removedClusters.contains(i) else { continue }
                for j in (i+1)..<clusters.count {
                    guard !removedClusters.contains(j) else { continue }

                    let distance = mutableClusters[i].center.colorDistance(to: mutableClusters[j].center)
                    if distance < bestDistance {
                        bestDistance = distance
                        bestClusterPair = (i, j)
                    }
                }
            }

            guard bestClusterPair.0 != -1 else {
                // could not optimise further, break
                break
            }

            let (i, j) = bestClusterPair

            // unify the two, take weighted average
            func weightedAverage(part: KeyPath<Lab, CGFloat>) -> CGFloat {
                (
                    mutableClusters[i].center[keyPath: part]*CGFloat(mutableClusters[i].count)
                  + mutableClusters[j].center[keyPath: part]*CGFloat(mutableClusters[j].count)
                ) / (
                    CGFloat(mutableClusters[i].count + mutableClusters[j].count)
                )
            }
            let newCenter = Lab(
                l: weightedAverage(part: \.l),
                a: weightedAverage(part: \.a),
                b: weightedAverage(part: \.b)
            )
            // remove j, replace i
            removedClusters.insert(j)
            mutableClusters[i] = .init(center: newCenter, count: clusters[i].count + clusters[j].count)
            mutableClusters[j] = .init(center: .init(l: 0, a: 0, b: 0), count: 0)
            for (pixelIndex, assignment) in mutableAssignments.enumerated() where assignment == j {
                mutableAssignments[pixelIndex] = i
            }
        }

        // remove empty clusters from assignments
        var newIndex = 0
        for (oldIndex, cluster) in mutableClusters.enumerated() {
            guard cluster.count != 0 else { continue }
            // cluster has stuff, move it to the new index
            for (pixelIndex, assignment) in mutableAssignments.enumerated() where assignment == oldIndex {
                mutableAssignments[pixelIndex] = newIndex
            }
            mutableClusters[newIndex] = cluster
            newIndex += 1
        }
        // remove them from the array
        mutableClusters = mutableClusters.dropLast(mutableClusters.count - newIndex)

        // check colours
        for (index, cluster) in mutableClusters.enumerated() {
            let lab = cluster.center
            let rgb = labToRGB(lab)
            print("Cluster \(index): [R: \(rgb.r)  G: \(rgb.g)  B: \(rgb.b)] [L: \(lab.l)  A: \(lab.a)  B: \(lab.b)]")
        }

        return (mutableClusters, mutableAssignments)
    }


    func makeCell(forLab lab: Lab) -> LabCell {
        .init(
            l: Int(lab.l / epsilon),
            a: Int(lab.a / epsilon),
            b: Int(lab.b / epsilon)
        )
    }

    // a "cell" is a group of similar pixels, for optimisation reasons
    struct LabCell: Hashable {
        var l: Int
        var a: Int
        var b: Int
    }
}
