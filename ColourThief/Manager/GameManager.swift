//
//  GameManager.swift
//  ColourThief
//
//  Created by Kai Quan Tay on 3/12/26.
//

import SwiftUI
import PhotosUI
import OrderedCollections

@Observable
@MainActor
class GameManager {
    private(set) var photo: Photo!
    private(set) var gameState: GameState = .loading
    private(set) var clusters: OrderedDictionary<UUID, ImageColorCluster> = [:]
    private(set) var target: ClusterTarget?

    var targetedCluster: ImageColorCluster? {
        if let targetId = target?.clusterId {
            clusters[targetId]
        } else { nil }
    }
    var hasWon: Bool { !clusters.values.contains(where: { !$0.obtained }) }

    let minDistance: CGFloat = 400 // the colour distance in LAB space, below which colours are considered matching
    let maxDistance: CGFloat = 5000 // the colour distance in LAB space, above which colours are considered completely not matching

    init() {}

    @concurrent
    func load(rawImage: UIImage) async {
        var timeTracker = TimeTracker()
        let maxSize = CGSize(width: 150, height: 150)
        let image = downscaleImage(maxResolution: maxSize, image: rawImage)
        // update the current photo
        let photoId = UUID()
        Task { @MainActor in
            self.photo = .init(id: photoId, completedImage: image, clusters: [], completionDate: .distantFuture)
        }

        timeTracker.start()
        let rawPixelExtraction = extractPixels(image: image)
        timeTracker.end(name: "\(rawPixelExtraction?.1.count ?? -1) pixels extracted", log: true)

        guard let (_, pixels) = rawPixelExtraction else {
            print("Could not get pixels")
            Task { @MainActor in
                gameState = .loadFailed("Could not get pixels")
            }
            return
        }

        timeTracker.start()
        let labPixels = pixels.map { rgbToLab($0) }
        let dbscan = DBScan(
            epsilon: 2.0,
            minPoints: Int(maxSize.width * maxSize.height * 0.002), // at least 0.2% of the image in the neighbourhood
        )
        let (rawClusters, rawAssignments) = dbscan.cluster(pixels: labPixels)
        let (clusters, assignments) = dbscan.simplify(clusters: rawClusters, assignments: rawAssignments, maxClusters: 8)
        timeTracker.end(name: "\(rawClusters.count) clusters formed, simplified to \(clusters.count)", log: true)

        // create image masks of each cluster
        timeTracker.start()
        var imageClusters: OrderedDictionary<UUID, ImageColorCluster> = [:]
        for (index, cluster) in clusters.enumerated() {
            guard let clusterImage = maskImage(image, mask: assignments.map { $0 == index }) else {
                print("Uh oh, couldn't create image")
                continue
            }
            let newCluster = ImageColorCluster(colorCluster: cluster, maskedImage: clusterImage, obtained: false)
            imageClusters[newCluster.id] = newCluster
        }
        imageClusters.shuffle()
        let finalClusters = imageClusters
        Task { @MainActor in
            self.clusters = finalClusters
            self.photo = .init(id: photoId, completedImage: image, clusters: Array(finalClusters.values), completionDate: .now)
        }
        timeTracker.end(name: "\(imageClusters) image masks created", log: true)

        guard !finalClusters.isEmpty else {
            print("No clusters created")
            Task { @MainActor in
                gameState = .loadFailed("No clusters created")
            }
            return
        }

        // assign a cluster
        Task { @MainActor in
            chooseNewTarget()
            gameState = .playing
        }
    }

    func updateColorHeld(color: Pixel, dt: TimeInterval) {
        // if color is within threshold of the target
        guard let targetedCluster, target != nil else { return }
        let distance = rgbToLab(color).colorDistance(to: targetedCluster.colorCluster.center)
        let accuracy = 1 - (distance - minDistance) / (maxDistance - minDistance)
        print("Current distance: \(distance) - \(accuracy * 100)%")

        if accuracy >= 1 { // accuracy is high enough to consider it a success
            target!.secondsHeld = min(target!.secondsTarget, target!.secondsHeld + dt)
        } else {
            target!.secondsHeld = max(0, target!.secondsHeld - dt) // losing time is exactly the same as gaining
        }
        target!.accuracyToTarget = max(0, min(accuracy, 1))

        if target!.percentHeld >= 1 {
            targetAchieved()
        }
    }

    func targetAchieved() {
        guard let target else { return }
        clusters[target.clusterId]?.obtained = true
        if let photoClusterIndex = photo.clusters.firstIndex(where: { $0.id == target.clusterId }) {
            photo.clusters[photoClusterIndex].obtained = true
        }
        withAnimation {
            chooseNewTarget()
        }
    }

    func chooseNewTarget() {
        guard let unobtained = self.clusters.values.first(where: { !$0.obtained }) else {
            // if none are yet to be obtained, the game has been won!
            target = nil
            gameState = .won
            return
        }
        target = .init(clusterId: unobtained.id, secondsHeld: 0, accuracyToTarget: 0)
    }
}

enum GameState: Hashable {
    case loading
    case playing
    case won

    case loadFailed(String)
}

struct ImageColorCluster: Identifiable, Codable, Hashable {
    var id: UUID = .init()
    var colorCluster: ColorCluster
    var maskedImage: CodableImage
    var obtained: Bool
}

struct ClusterTarget {
    var clusterId: UUID
    /// How many seconds the colour has been held
    var secondsHeld: TimeInterval
    /// The accuracy of the current center pixel to the target colour. 0 is completely off, 1 means that it is at the threshold.
    var accuracyToTarget: CGFloat

    let secondsTarget: TimeInterval = 1.0
    var percentHeld: CGFloat {
        secondsHeld / secondsTarget
    }
}
