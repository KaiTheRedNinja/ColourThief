//
//  DBScan.swift
//  ColourThief
//
//  Created by Kai Quan Tay on 1/12/26.
//

import Foundation

struct DBScan: ClusteringAlgorithm {
    var epsilon: CGFloat = 8.0 // idk a random value?
    var minPoints: Int = 5 // minimum number of pixels in a cluster

    func cluster(pixels: [Lab]) -> (clusters: [ColorCluster], assignments: [Int]) {
        guard !pixels.isEmpty, epsilon > 0, minPoints > 0 else {
            print("Pixels, epsilon, and minPoints must all be > 0")
            return ([], [])
        }

        let count = pixels.count
        let epsilonSquared = epsilon * epsilon // we use this so we dont need to do an expensive sqrt for distances

        // build the spacial grid

        // find neighbouring pixels, first by using LabCell then looking at individual distances

        // Do the DBScan, with assignments where -2 = unvisited, -1 = noise (not near enough to any cluster), >=0 = cluster index

        // for each pixel...
        // make sure it isnt already processed
        // determine how many neighbours it has, short circuit early if not enough neighbours
        // create a new cluster
        // assign the current pixel to the cluster
        // expand the cluster by finding the neighbours of each pixel, but EXCLUDING ones already found. We only do this for immediate neighbours.

        // create a backup cluster if no clusters were formed (e.g. too many different colours)

        // create actual clusters, one per cluster index

        // add pixels that belong to clusters

        // calculate centers of clusters

        // assign noise to its nearest cluster

        // OPTIONAL: recalculate centers after assigning noise. I'm not sure if we have to do this tho?

        return ([], [])
    }

    // a "cell" is a group of similar pixels, for optimisation reasons
    struct LabCell: Hashable {
        var l: Int
        var a: Int
        var b: Int
    }
}
