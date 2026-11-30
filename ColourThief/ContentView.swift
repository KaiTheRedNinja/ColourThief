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
                            let pixels = extractPixels(maxResolution: .init(width: 500, height: 500), image: image)
                            let end1Date = Date.now
                            print("\(pixels?.count ?? -1) pixels extracted in \(end1Date.timeIntervalSince(start1Date))s")

                            guard let pixels else {
                                print("Could not get pixels")
                                return
                            }

                            let start2Date = Date.now
                            let labPixels = pixels.map { rgbToLab($0) }
                            let clusters = kmeans(pixels: labPixels, k: 10)
                            let end2Date = Date.now
                            print("\(clusters.count) clusters formed in \(end2Date.timeIntervalSince(start2Date))s")
                            self.clusters = clusters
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

    func checkPixels(image: UIImage) {

    }

    func extractPixels(maxResolution: CGSize? = nil, image: UIImage) -> [Pixel]? {
        var processedImage = image
        if let maxResolution {
            let factor = min(maxResolution.width / image.size.width, maxResolution.height / image.size.height, 1)
            let size = CGSize(
                width: image.size.width * factor,
                height: image.size.height * factor
            )
            // downscale the image
            processedImage = UIGraphicsImageRenderer(size: size).image { _ in
                image.draw(in: CGRect(origin: .zero, size: size))
            }
        }

        guard let cgImage = processedImage.cgImage,
              let data = cgImage.dataProvider?.data, // NOTE: this is CFData, not Data
              let bytes = CFDataGetBytePtr(data)
                else {
            print("Could not get CG image or data or bytes from image")
            return nil
        }
        guard cgImage.colorSpace?.model == .rgb else {
            print("Image is not in RGB")
            return nil
        }

        var pixels: [Pixel] = []
        pixels.reserveCapacity(cgImage.height * cgImage.width)

        let bytesPerPixel = cgImage.bitsPerPixel / cgImage.bitsPerComponent
        for y in 0 ..< cgImage.height {
            for x in 0 ..< cgImage.width {
                let offset = (y * cgImage.bytesPerRow) + (x * bytesPerPixel)
                let components = (r: bytes[offset], g: bytes[offset + 1], b: bytes[offset + 2])

                // convert the RGB values from 0...255 to 0...1
                pixels.append(.init(
                    r: CGFloat(components.r) / 255,
                    g: CGFloat(components.g) / 255,
                    b: CGFloat(components.b) / 255
                ))
            }
        }
        return pixels
    }

    func rgbToHsv(rgb: (r: CGFloat, g: CGFloat, b: CGFloat)) -> (h: CGFloat, s: CGFloat, v: CGFloat) {
        // from https://gist.github.com/shaps80/e955bd97088e10c40b89c483f7e5b526
        let r = rgb.r
        let g = rgb.g
        let b = rgb.b
        let M = max(max(r, g), b)
        let m = min(min(r, g), b)
        let C = M - m

        var H: CGFloat = 0.0
        if C > 0.0 {
            if M == r {
                H = (g - b) / C
            } else if M == g {
                H = ((b - r) / C) + 2.0
            } else if M == b {
                H = ((r - g) / C) + 4.0
            }
            H = H / 6.0

            if H < 0 { // make sure its positive
                H += 1.0
            }
        }
        let V: CGFloat = M
        var Sv: CGFloat = 0.0
        if V > 0.0 {
            Sv = C / V
        }

        return (H, Sv, V)
    }

    func rgbToLab(_ pixel: Pixel) -> Lab {
        func linearize(_ value: CGFloat) -> CGFloat {
            if value <= 0.04045 {
                return value / 12.92
            }

            return pow((value + 0.055) / 1.055, 2.4)
        }

        let r = linearize(pixel.r)
        let g = linearize(pixel.g)
        let b = linearize(pixel.b)

        let x = (r * 0.4124564 + g * 0.3575761 + b * 0.1804375) / 0.95047
        let y = (r * 0.2126729 + g * 0.7151522 + b * 0.0721750)
        let z = (r * 0.0193339 + g * 0.1191920 + b * 0.9503041) / 1.08883

        func transform(_ value: CGFloat) -> CGFloat {
            if value > 0.008856451679 {
                return pow(value, 1.0 / 3.0)
            }

            return 7.787037 * value + 16.0 / 116.0
        }

        let fx = transform(x)
        let fy = transform(y)
        let fz = transform(z)

        return Lab(
            l: 116.0 * fy - 16.0,
            a: 500.0 * (fx - fy),
            b: 200.0 * (fy - fz)
        )
    }

    func labToRGB(_ lab: Lab) -> Pixel {
        let fy = (lab.l + 16.0) / 116.0
        let fx = lab.a / 500.0 + fy
        let fz = fy - lab.b / 200.0

        func inverseTransform(_ value: CGFloat) -> CGFloat {
            let cube = value * value * value

            if cube > 0.008856451679 {
                return cube
            }

            return (value - 16.0 / 116.0) / 7.787037
        }

        let x = 0.95047 * inverseTransform(fx)
        let y = inverseTransform(fy)
        let z = 1.08883 * inverseTransform(fz)

        // XYZ to linear RGB
        let r = x * 3.2404542 + y * -1.5371385 + z * -0.4985314
        let g = x * -0.9692660 + y * 1.8760108 + z * 0.0415560
        let b = x * 0.0556434 + y * -0.2040259 + z * 1.0572252

        // Linear RGB to sRGB
        func gammaCorrect(_ value: CGFloat) -> CGFloat {
            if value <= 0.0031308 {
                return 12.92 * value
            }

            return 1.055 * pow(value, 1.0 / 2.4) - 0.055
        }

        func clamp(_ value: CGFloat) -> CGFloat {
            min(max(value, 0.0), 1.0)
        }

        return Pixel(
            r: clamp(gammaCorrect(r)),
            g: clamp(gammaCorrect(g)),
            b: clamp(gammaCorrect(b))
        )
    }

    // group pixels into clusters using kmeans
    // kmeans is a ML method that groups data into related groups, im not sure if its meant to be used in this way
    // but i'm going to try anyway.
    func kmeans(
        pixels: [Lab],
        k: Int, // ideal number of clusters
        maxIterations: Int = 50 // max number of iterations
    ) -> [ColorCluster] {
        guard !pixels.isEmpty, k > 0 else {
            print("Pixels must be nonempty and k nonzero")
            return []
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
        for (index, pixel) in pixels.enumerated() {
            let clusterIndex = assignments[index]

            if clusterIndex < 0 {
                print("Somehow a pixel wasnt assigned???")
                continue
            }

            clusters[clusterIndex].pixels.append(pixel)
        }

        // filter out empty
        return clusters.filter { !$0.pixels.isEmpty }
    }
}

struct Pixel {
    let r: CGFloat
    let g: CGFloat
    let b: CGFloat
}

struct Lab {
    let l: CGFloat
    let a: CGFloat
    let b: CGFloat

    func colorDistance(to other: Lab) -> CGFloat {
        let dl = self.l - other.l
        let da = self.a - other.a
        let db = self.b - other.b

        // pythagorean distance, except we just dont sqrt it since we dont need to i think
        return dl*dl + da*da + db*db
    }
}

// we want to cluster pixels into N "buckets" of pixels
// LAB is the colour system that, according to a cursory search, is the best for colour perception
struct ColorCluster {
    var center: Lab
    var pixels: [Lab]
}
