import SwiftUI
import Playgrounds
import PhotosUI

struct ContentView: View {
    @State var pickerItem: PhotosPickerItem?
    @State var selectedImage: UIImage?
    @State var clusters: [ColorCluster] = []

    // images masked only for each cluster
    @State var images: [UIImage] = []

    @State var currentImageIndex: Int = -1

    var body: some View {
        VStack {
            PhotosPicker("Select a picture", selection: $pickerItem, matching: .images)
                .onChange(of: pickerItem) { _, newValue in
                    Task {
                        do {
                            guard let data = try await newValue?.loadTransferable(type: Data.self),
                                  let rawImage = UIImage(data: data)
                            else {
                                print("No data found, or image could not be loaded")
                                return
                            }
                            let image = downscaleImage(maxResolution: .init(width: 500, height: 500), image: rawImage)
                            selectedImage = image
                            let start1Date = Date.now
                            let pixels = extractPixels(image: image)
                            let end1Date = Date.now
                            print("\(pixels?.count ?? -1) pixels extracted in \(end1Date.timeIntervalSince(start1Date))s")

                            guard let pixels else {
                                print("Could not get pixels")
                                return
                            }

                            let start2Date = Date.now
                            let labPixels = pixels.map { rgbToLab($0) }
                            let (clusters, assignments) = kmeans(pixels: labPixels, k: 5)
                            let end2Date = Date.now
                            print("\(clusters.count) clusters formed in \(end2Date.timeIntervalSince(start2Date))s")
                            self.clusters = clusters

                            for cluster in clusters {
                                print(cluster.center.l, cluster.center.a, cluster.center.b, separator: ",")
                            }

                            // create image masks of each cluster
                            let start3Date = Date.now
                            images = []
                            for index in clusters.indices {
                                guard let clusterImage = maskImage(image, mask: assignments.map { $0 == index }) else {
                                    print("Uh oh, couldn't create image")
                                    continue
                                }
                                images.append(clusterImage)
                            }
                            let end3Date = Date.now
                            print("\(images.count) image masks created in \(end3Date.timeIntervalSince(start3Date))s")
                        } catch {
                            print("Could not load transferrable")
                        }
                    }
                }

            let shownImage: UIImage? = if currentImageIndex == -1 {
                selectedImage
            } else if 0 <= currentImageIndex && currentImageIndex < images.count {
                images[currentImageIndex]
            } else { nil }

            if let shownImage {
                Image(uiImage: shownImage)
                    .resizable()
                    .scaledToFit()
            }

            VStack {
                ForEach(clusters.enumerated(), id: \.offset) { (index, cluster) in
                    let rgb = labToRGB(cluster.center)
                    Color(red: rgb.r, green: rgb.b, blue: rgb.b)
                        .overlay {
                            Text("\(cluster.pixels.count)")
                        }
                        .onTapGesture {
                            if currentImageIndex == index {
                                currentImageIndex = -1
                            } else {
                                currentImageIndex = index
                            }
                        }
                }
            }
        }
    }
}
