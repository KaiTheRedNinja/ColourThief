//
//  PhotoClusterView.swift
//  ColourThief
//
//  Created by Kai Quan Tay on 2/12/26.
//

import SwiftUI
import PhotosUI

struct PhotoClusterView: View {
    @State var pickerItem: PhotosPickerItem?
    @State var selectedImage: UIImage?
    @State var clusters: [ColorCluster] = []

    @State var pixels: [[Pixel]] = []

    // images masked only for each cluster
    @State var images: [UIImage] = []
    // which images are shown and which are not
    @State var shown: [Bool] = []

    var body: some View {
        VStack {
            PhotosPicker("Select a picture", selection: $pickerItem, matching: .images)
                .onChange(of: pickerItem) { _, newValue in
                    Task {
                        var timeTracker = TimeTracker()
                        do {
                            guard let data = try await newValue?.loadTransferable(type: Data.self),
                                  let rawImage = UIImage(data: data)
                                    else {
                                print("No data found, or image could not be loaded")
                                return
                            }
                            let maxSize = CGSize(width: 150, height: 150)
                            let image = downscaleImage(maxResolution: maxSize, image: rawImage)
                            selectedImage = image

                            timeTracker.start()
                            let rawPixelExtraction = extractPixels(image: image)
                            timeTracker.end(name: "\(rawPixelExtraction?.1.count ?? -1) pixels extracted", log: true)

                            guard let (size, pixels) = rawPixelExtraction else {
                                print("Could not get pixels")
                                return
                            }
                            self.pixels = (0..<Int(size.height)).map { row in
                                let startIndex = Int(size.width) * row
                                let endIndex = Int(size.width) * (row + 1)
                                return Array(pixels[startIndex..<endIndex])
                            }

                            timeTracker.start()
                            let labPixels = pixels.map { rgbToLab($0) }
                            let dbscan = DBScan(
                                epsilon: 2.0,
                                minPoints: Int(maxSize.width * maxSize.height * 0.002), // at least 0.2% of the image in the neighbourhood
                            )
                            let (rawClusters, rawAssignments) = dbscan.cluster(pixels: labPixels)
                            let (clusters, assignments) = dbscan.simplify(clusters: rawClusters, assignments: rawAssignments, maxClusters: 8)
                            self.clusters = clusters
                            timeTracker.end(name: "\(rawClusters.count) clusters formed, simplified to \(clusters.count)", log: true)

                            for cluster in clusters {
                                print(cluster.center.l, cluster.center.a, cluster.center.b, separator: ",")
                            }

                            // create image masks of each cluster
                            timeTracker.start()
                            images = []
                            for index in clusters.indices {
                                guard let clusterImage = maskImage(image, mask: assignments.map { $0 == index }) else {
                                    print("Uh oh, couldn't create image")
                                    continue
                                }
                                images.append(clusterImage)
                            }
                            shown = .init(repeating: true, count: images.count)
                            timeTracker.end(name: "\(images.count) image masks created", log: true)
                        } catch {
                            print("Could not load transferrable")
                        }
                    }
                }

            ZStack {
                if let selectedImage {
                    Image(uiImage: selectedImage)
                        .resizable()
                        .scaledToFit()
                        .grayscale(1.0)
                        .opacity(0.2)
//                        .overlay { // for debug purposes only
//                            VStack(spacing: 0) {
//                                ForEach(pixels.enumerated(), id: \.offset) { _, row in
//                                    HStack(spacing: 0) {
//                                        ForEach(row.enumerated(), id: \.offset) { _, pixel in
//                                            Color(red: pixel.r, green: pixel.g, blue: pixel.b)
//                                        }
//                                    }
//                                }
//                            }
//                        }
                }

                ForEach(shown.enumerated(), id: \.offset) { (index, shown) in
                    if shown {
                        Image(uiImage: images[index])
                            .resizable()
                            .scaledToFit()
                    }
                }
            }

            VStack {
                ForEach(clusters.enumerated(), id: \.offset) { (index, cluster) in
                    let rgb = labToRGB(cluster.center)
                    Color(red: rgb.r, green: rgb.g, blue: rgb.b)
                        .grayscale(shown[index] ? 0 : 1)
                        .opacity(shown[index] ? 1 : 0.2)
                        .overlay {
                            Text("\(cluster.count)")
                        }
                        .onTapGesture {
                            shown[index].toggle()
                        }
                        .onTapGesture(count: 2) {
                            if shown.count(where: { $0 }) == 1, shown[index] == true {
                                // turn all on
                                shown = .init(repeating: true, count: shown.count)
                            } else {
                                // turn all off but this one
                                shown = .init(repeating: false, count: shown.count)
                                shown[index] = true
                            }
                        }
                }
            }
        }
    }

}
