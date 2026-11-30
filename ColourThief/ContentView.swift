import SwiftUI
import Playgrounds
import PhotosUI

struct ContentView: View {
    @State var pickerItem: PhotosPickerItem?
    @State var selectedImage: UIImage?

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
                            checkPixels(image: image)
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
        }
    }

    func checkPixels(image: UIImage) {
        var hues: [Int] = .init(repeating: 0, count: 360)

        guard let cgImage = image.cgImage,
              let data = cgImage.dataProvider?.data, // NOTE: this is CFData, not Data
              let bytes = CFDataGetBytePtr(data)
        else {
            print("Could not get CG image or data or bytes from image")
            return
        }
        guard cgImage.colorSpace?.model == .rgb else {
            print("Image is not in RGB")
            return
        }

        let bytesPerPixel = cgImage.bitsPerPixel / cgImage.bitsPerComponent
        for y in 0 ..< cgImage.height {
            for x in 0 ..< cgImage.width {
                let offset = (y * cgImage.bytesPerRow) + (x * bytesPerPixel)
                let components = (r: bytes[offset], g: bytes[offset + 1], b: bytes[offset + 2])

                // convert the RGB values from 0...255 to 0...1
                let rgb = (r: CGFloat(components.r) / 255, g: CGFloat(components.g) / 255, b: CGFloat(components.b) / 255)
                // convert to HSV
                let hsv = rgbToHsv(rgb: rgb)

                // take the hue value and multiply by 255, then bucket into `hues`
                let hueDegrees = Int(max(0, min(hsv.h, 1)) * 360) % 360 // 360 becomse 1
                hues[hueDegrees] += 1

//                print("[x:\(x), y:\(y)] \(hsv)")
            }
            print("Row \(y) complete")
        }

        for (index, count) in hues.enumerated() {
            print("\(index), \(count)")
        }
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
}
