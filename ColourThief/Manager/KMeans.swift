//
//  KMeans.swift
//  ColourThief
//
//  Created by Kai Quan Tay on 1/12/26.
//

import Foundation

protocol ClusteringAlgorithm {
    func cluster(pixels: [Lab]) -> (clusters: [ColorCluster], assignments: [Int])
}

struct KMeansClusteringAlgorithm: ClusteringAlgorithm {
    var k: Int // ideal number of clusters
    var maxIterations: Int = 50 // max number of iterations

    // group pixels into clusters using kmeans
    // kmeans is a ML method that groups data into related groups, im not sure if its meant to be used in this way
    // but i'm going to try anyway.
    func cluster(
        pixels: [Lab]
    ) -> (clusters: [ColorCluster], assignments: [Int]) {
        guard !pixels.isEmpty, k > 0 else {
            print("Pixels must be nonempty and k nonzero")
            return ([], [])
        }

        // if k is larger than the number of pixels, we reduce it
        let clusterCount = min(k, pixels.count)
        // get a few random seed centers
        var centers = Array(pixels.shuffled().prefix(clusterCount))

        // keep track of what pixels have been assigned where
        var assignments: [Int] = .init(repeating: -1, count: pixels.count)

        // in each iteration...
        for iteration in 0..<maxIterations {
            print("Iteration \(iteration)")
            var changed: Int = 0

            // keep track of the average colour of the cluster, and the number of items in the cluster
            var averageColors = Array(repeating: (l: CGFloat.zero, a: CGFloat.zero, b: CGFloat.zero, num: 0), count: clusterCount)

            // add each pixel to its closest cluster. If the closest cluster has changed, mark it
            print("Adding pixels...")
            for (index, pixel) in pixels.enumerated() {
                var bestClusterIndex = -1 // we will eventually assign one so we just use -1 as a placeholder
                var bestDist = CGFloat.infinity

                for clusterIndex in 0..<clusterCount {
                    let dist = pixel.colorDistance(to: centers[clusterIndex])
                    if dist < bestDist {
                        bestDist = dist
                        bestClusterIndex = clusterIndex
                    }
                }
                // update the assignments
                if assignments[index] != bestClusterIndex {
                    assignments[index] = bestClusterIndex
                    changed += 1
                }

                // keep track of averages
                averageColors[bestClusterIndex].l += pixel.l
                averageColors[bestClusterIndex].a += pixel.a
                averageColors[bestClusterIndex].b += pixel.b
                averageColors[bestClusterIndex].num += 1
            }

            print("Updating centers...")
            // update the center of each cluster
            for index in 0..<clusterCount {
                let numOfPixels = averageColors[index].num
                guard numOfPixels > 0 else { continue } // keep previous center if empty

                centers[index] = Lab(
                    l: averageColors[index].l / CGFloat(numOfPixels),
                    a: averageColors[index].a / CGFloat(numOfPixels),
                    b: averageColors[index].b / CGFloat(numOfPixels)
                )
            }

            print("\(changed) / \(pixels.count) changed - \(100 * CGFloat(changed) / CGFloat(pixels.count))%")
            if CGFloat(changed) / CGFloat(pixels.count) <= 0.02 { // less than 2% changed
                // groups have pretty much stabalised, quit
                break
            }
        }

        print("Exited iterations")

        // add each pixel to its assigned cluster
        var clusters = centers.map {
            ColorCluster(center: $0, pixels: [])
        }

        print("Building clusters")
        for index in pixels.indices {
            let clusterIndex = assignments[index]

            if clusterIndex < 0 {
                print("Somehow a pixel wasnt assigned???")
                continue
            }

            clusters[clusterIndex].pixels.append(index)
        }

        // filter out empty
        return (clusters.filter { !$0.pixels.isEmpty }, assignments)
    }
}
