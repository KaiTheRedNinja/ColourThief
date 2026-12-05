//
//  Images.swift
//  ColourThief
//
//  Created by Kai Quan Tay on 1/12/26.
//

import SwiftUI
import CoreGraphics

func downscaleImage(maxResolution: CGSize, image: UIImage) -> CodableImage {
    guard let cgImage = image.cgImage else {
        print("Could not get CGImage")
        return .init()
    }
    let factor = min(
        maxResolution.width / image.size.width,
        maxResolution.height / image.size.height,
        1
    )
    let size = CGSize(
        width: Int(image.size.width * factor),
        height: Int(image.size.height * factor)
    )
    // downscale the image
    let bytesPerPixel = 4
    let bytesPerRow = bytesPerPixel * Int(size.width)
    var bytes = [UInt8](
        repeating: 0,
        count: Int(size.height) * bytesPerRow
    )
    let context = CGContext(
        data: &bytes,
        width: Int(size.width),
        height: Int(size.height),
        bitsPerComponent: 8,
        bytesPerRow: bytesPerRow,
        space: CGColorSpace(name: CGColorSpace.sRGB),
        bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue)
    )
    guard let context else {
        print("Could not create graphics context")
        return .init()
    }
    context.draw(cgImage, in: .init(origin: .zero, size: size))
    guard let output = context.makeImage() else {
        print("Could not create image")
        return .init()
    }

    return CodableImage(cgImage: output, scale: 1, orientation: image.imageOrientation)
}

func extractPixels(image: UIImage) -> (CGSize, [Pixel])? {
    guard let cgImage = image.cgImage else { return nil }
    return extractPixels(cgImage: cgImage)
}

func extractPixels(cgImage: CGImage) -> (CGSize, [Pixel])? {
    guard let data = cgImage.dataProvider?.data, // NOTE: this is CFData, not Data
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
            let components = (r: bytes[offset + 0], g: bytes[offset + 1], b: bytes[offset + 2]) // RGB order

            // convert the RGB values from 0...255 to 0...1
            pixels.append(.init(
                r: CGFloat(components.r) / 255,
                g: CGFloat(components.g) / 255,
                b: CGFloat(components.b) / 255
            ))
        }
    }
    return (CGSize(width: cgImage.width, height: cgImage.height), pixels)
}

func maskImage(_ image: UIImage, mask: [Bool]) -> CodableImage? {
    guard let cgImage = image.cgImage else {
        print("This image doesn't work")
        return nil
    }
    let width = cgImage.width
    let height = cgImage.height

    guard mask.count == width * height else {
        print("Mask must contain exactly the same number of elements as pixels in the image")
        return nil
    }

    // basically we do the inverse of extractPixels
    let bytesPerPixel = 4 // RGBA
    let bytesPerRow = width * bytesPerPixel

    var pixelData = [UInt8](repeating: 0, count: height * bytesPerRow)

    // create a context and use it to draw
    let context = CGContext(
        data: &pixelData,
        width: width,
        height: height,
        bitsPerComponent: 8,
        bytesPerRow: bytesPerRow,
        space: CGColorSpace.init(name: CGColorSpace.sRGB)!,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )
    guard let context else {
        print("Could not create graphics context")
        return nil
    }

    // draw the image
    context.draw(cgImage, in: .init(x: 0, y: 0, width: width, height: height))

    // zero out non selected pixels
    for maskIndex in mask.indices {
        let isZeroed = mask[maskIndex] == false
        guard isZeroed else { continue }

        // image is masked, blot it out
        let offset = bytesPerPixel * maskIndex
        pixelData[offset] = 0
        pixelData[offset + 1] = 0
        pixelData[offset + 2] = 0
        pixelData[offset + 3] = 0
    }

    guard let output = context.makeImage() else {
        print("Could not get output image")
        return nil
    }

    return CodableImage(cgImage: output, scale: image.scale, orientation: image.imageOrientation)
}
