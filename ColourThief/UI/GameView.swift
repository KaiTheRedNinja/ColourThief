//
//  GameView.swift
//  ColourThief
//
//  Created by Kai Quan Tay on 3/12/26.
//

import SwiftUI
import PhotosUI
import OrderedCollections

struct PhotoPickerView: View {
    @State var pickerItem: PhotosPickerItem?
    @State var selectedRawImage: UIImage?

    var body: some View {
        if let selectedRawImage {
            GameView(selectedRawImage: selectedRawImage)
        } else {
            PhotosPicker("Select a picture. Colourful ones work best!", selection: $pickerItem, matching: .images)
                .onChange(of: pickerItem) { _, newValue in
                    Task {
                        do {
                            guard let data = try await newValue?.loadTransferable(type: Data.self),
                                  let rawImage = UIImage(data: data)
                                    else {
                                print("No data found, or image could not be loaded")
                                return
                            }
                            self.selectedRawImage = rawImage
                        } catch {
                            print("Could not load transferrable")
                        }
                    }
                }
        }
    }
}

struct GameView: View {
    var selectedRawImage: UIImage
    @State var manager: GameManager = .init()
    @State var centerPixel: Pixel = .init(r: 0, g: 0, b: 0)
    @State var lastSnapshot: Date = .now

    // animations
    @State var blink: Bool = false
    @State var wave: CGFloat = 0

    var body: some View {
        ZStack {
            switch manager.loadState {
            case .loaded: loadedView
            case .loading: ProgressView().progressViewStyle(.circular)
            case .failed(let string): Text("Failed: \(string)")
            }
        }
        .onAppear {
            manager.load(rawImage: selectedRawImage)

            withAnimation(.easeInOut.repeatForever(autoreverses: true)) {
                blink = true
            }
            withAnimation(.linear(duration: 3).repeatForever(autoreverses: false)) {
                wave = 1
            }
        }
    }

    var loadedView: some View {
        VStack {
            ZStack {
                Image(uiImage: manager.photo)
                    .resizable()
                    .scaledToFit()
                    .grayscale(1.0)
                    .opacity(0.2)

                ForEach(manager.clusters.values, id: \.id) { cluster in
                    if cluster.obtained {
                        Image(uiImage: cluster.maskedImage)
                            .resizable()
                            .scaledToFit()
                            .opacity(0.5)
                    } else if manager.target?.clusterId == cluster.id {
                        // TODO: shimmer animation?
                        Image(uiImage: cluster.maskedImage)
                            .resizable()
                            .scaledToFit()
                            .shadow(color: .white, radius: blink ? 10.0 : 0.0)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            ColourPickerView(centerPixelChanged: { newValue in
                let now = Date.now
                let dt = now.timeIntervalSince(lastSnapshot)
                lastSnapshot = now
                centerPixel = newValue
                manager.updateColorHeld(color: newValue, dt: min(0.1, dt))
            })
            .overlay {
                if let targetedCluster = manager.targetedCluster, let target = manager.target { ZStack {
                    let contrastingColor = targetedCluster.colorCluster.center.l > 50 ? Color.black : .white

                    // reference colour
                    let refColor = labToRGB(targetedCluster.colorCluster.center).color
                    Circle()
                        .stroke(contrastingColor, lineWidth: 12) // effective ID of 58, OD of 82
                        .stroke(refColor, lineWidth: 10)
                        .frame(width: 70, height: 70)

                    // edge of the view "fills up" according to how accurate the colour is
                    let accuracy = target.accuracyToTarget
                    MidpointArc(center: .degrees(90), theta: .degrees(60 + 300 * accuracy)) // min 60 degrees, max 360 degrees
                        .stroke(contrastingColor, style: .init(lineWidth: 12, lineCap: .round)) // effective ID of 82
                        .stroke(centerPixel.color, style: .init(lineWidth: 10, lineCap: .round))
                        .animation(.interactiveSpring, value: accuracy)
                        .frame(width: 94, height: 94)

                    // a cursor in the middle
                    Image(systemName: "plus")
                        .resizable()
                        .scaledToFit()
                        .foregroundStyle(centerPixel.color)
                        .frame(width: 30, height: 30)

                    // center "fills up" according to how done the progress is
                    WaveShape(wavelength: 10, amplitude: 3, offset: wave * 10, fillPercent: target.percentHeld)
                        .fill(refColor)
                        .stroke(contrastingColor, lineWidth: 1)
                        .animation(.interactiveSpring, value: target.percentHeld)
                        .clipShape(Circle())
                        .frame(width: 70 - 12, height: 70 - 12) // OD of 58
                }}
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

@Animatable
struct MidpointArc: Shape {
    /// The center of the arc, ACW from the right
    var center: Angle
    /// The degrees that the arc swings
    var theta: Angle

    func path(in rect: CGRect) -> Path {
        if theta >= .degrees(360) {
            return Circle().path(in: rect)
        }

        var path = Path()
        let radius = min(rect.width, rect.height)/2
        let centerPoint = CGPoint(x: rect.midX, y: rect.midY)

        path.addArc(center: centerPoint, radius: radius, startAngle: center - theta/2, endAngle: center + theta/2, clockwise: false)
        return path
    }
}

@Animatable
struct WaveShape: Shape {
    var wavelength: CGFloat
    var amplitude: CGFloat
    var offset: CGFloat
    var fillPercent: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path()
        // exclude the amplitude from the centerline
        let centerLine = rect.maxY + amplitude - fillPercent * (rect.height + amplitude * 2)
        // move to bottom left corner
        path.move(to: .init(x: rect.minX, y: rect.maxY))

        // add line to top left corner, make the sine wave
        let sampleWidth = wavelength / 6
        let sampleCount = Int((rect.width / sampleWidth).rounded(.up)) + 2
        for sampleIndex in 0..<sampleCount {
            let xPos = min(rect.maxX, rect.minX + CGFloat(sampleIndex) * sampleWidth)
            let yPos = centerLine + amplitude * sin(2 * .pi * (xPos + offset) / wavelength)
            path.addLine(to: .init(x: xPos, y: yPos))
        }

        // add line to bottom right corner
        path.addLine(to: .init(x: rect.maxX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}
