import SwiftUI
import Playgrounds
import PhotosUI

struct ContentView: View {
    @State var pickerItem: PhotosPickerItem?
    @State var selectedImage: UIImage?
    @State var clusters: [ColorCluster] = []

    var body: some View {
        VStack {
            PhotosPicker("Select a picture", selection: $pickerItem, matching: .images)
                .onChange(of: pickerItem) { _, newValue in
                    Task {
                        do {
                            guard let data = try await newValue?.loadTransferable(type: Data.self),
                                  let image = UIImage(data: data)
                            else {
                                print("No data found, or image could not be loaded")
                                return
                            }
                            selectedImage = image
                            let start1Date = Date.now
                            let rawResults = extractPixels(maxResolution: .init(width: 500, height: 500), image: image)
                            let end1Date = Date.now
                            print("\(rawResults?.1.count ?? -1) pixels extracted in \(end1Date.timeIntervalSince(start1Date))s")

                            guard let (size, pixels) = rawResults else {
                                print("Could not get pixels")
                                return
                            }

                            print("\(size) pixels")

                            let start2Date = Date.now
                            let labPixels = pixels.map { rgbToLab($0) }
                            let clusters = kmeans(pixels: labPixels, k: 5)
                            let end2Date = Date.now
                            print("\(clusters.count) clusters formed in \(end2Date.timeIntervalSince(start2Date))s")
                            self.clusters = clusters

                            for cluster in clusters {
                                print(cluster.center.l, cluster.center.a, cluster.center.b, separator: ",")
                            }
                        } catch {
                            print("Could not load transferrable")
                        }
                    }
                }

            if let selectedImage {
                Image(uiImage: selectedImage)
                    .resizable()
                    .scaledToFit()
            }

            VStack {
                ForEach(clusters.enumerated(), id: \.offset) { (_, cluster) in
                    let rgb = labToRGB(cluster.center)
                    Color(red: rgb.r, green: rgb.b, blue: rgb.b)
                        .overlay {
                            Text("\(cluster.pixels.count)")
                        }
                }
            }
        }
    }
}
