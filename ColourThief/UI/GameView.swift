//
//  GameView.swift
//  ColourThief
//
//  Created by Kai Quan Tay on 3/12/26.
//

import SwiftUI
import PhotosUI
import OrderedCollections

struct GameView: View {
    var selectedRawImage: UIImage
    @State var manager: GameManager = .init()
    @State var centerPixel: Pixel = .init(r: 0, g: 0, b: 0)
    @State var lastSnapshot: Date = .now

    @AppStorage("showTutorial") var showTutorial: Bool = true

    // animations
    var namespace: Namespace.ID
    @State var blink: Bool = false
    @State var wave: CGFloat = 0

    var onComplete: ((Photo) -> Void)? = nil

    var body: some View {
        ZStack {
            switch manager.gameState {
            case .loading:
                VStack {
                    ProgressView().progressViewStyle(.circular)

                    if let photo = manager.photo {
                        Image(uiImage: photo.completedImage)
                            .resizable()
                            .scaledToFit()
                            .matchedGeometryEffect(id: photo.id, in: namespace)
                            .clipShape(RoundedRectangle(cornerRadius: 30))
                            .padding(10)
                    }

                    Text("Loading your photo...")
                }
            case .playing:
                playingView
            case .won:
                wonView
            case .loadFailed(let string):
                Text("Failed to load image: \(string)")
            }
        }
        .animation(.default, value: manager.gameState)
        .toolbar {
            Button {
                showTutorial = true
            } label: {
                Image(systemName: "questionmark")
            }
        }
        .sheet(isPresented: $showTutorial) {
            instructionsView
        }
        .onAppear {
            Task {
                await manager.load(rawImage: selectedRawImage)
            }

            withAnimation(.easeInOut.repeatForever(autoreverses: true)) {
                blink = true
            }
            withAnimation(.linear(duration: 3).repeatForever(autoreverses: false)) {
                wave = 1
            }
        }
    }

    var playingView: some View {
        VStack {
            ZStack {
                Image(uiImage: manager.photo.completedImage)
                    .resizable()
                    .scaledToFit()
                    .matchedGeometryEffect(id: manager.photo.id, in: namespace)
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
                            .shadow(color: .white, radius: blink ? 5.0 : 0.0)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            colourMatchSection
        }
    }

    var colourMatchSection: some View {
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

                ClusterBadge(imageCluster: targetedCluster, fillPercent: target.percentHeld, wave: wave)
                    .matchedGeometryEffect(id: targetedCluster.id, in: namespace)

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
            }}
        }
        .overlay(alignment: .topLeading) {
            HStack {
                Spacer()
                ForEach(manager.clusters.values, id: \.id) { cluster in
                    let renderedSize: CGFloat = 40
                    let badge = ClusterBadge(imageCluster: cluster, fillPercent: cluster.obtained ? 1 : 0, wave: wave)

                    if manager.target?.clusterId != cluster.id {
                        badge
                            .matchedGeometryEffect(id: cluster.id, in: namespace)
                            .scaleEffect(.init(renderedSize/70.0), anchor: .center)
                            .frame(width: renderedSize, height: renderedSize)
                    } else {
                        badge
                            .scaleEffect(.init(renderedSize/70.0), anchor: .center)
                            .frame(width: renderedSize, height: renderedSize)
                            .opacity(0.001)
                    }

                    Spacer()
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    var wonView: some View {
        VStack {
            Spacer()

            Image(uiImage: manager.photo.completedImage)
                .resizable()
                .scaledToFit()
                .matchedGeometryEffect(id: manager.photo.id, in: namespace)
                .clipShape(RoundedRectangle(cornerRadius: 30))
                .padding(10)

            HStack {
                Spacer()
                ForEach(manager.clusters.values, id: \.id) { cluster in
                    let renderedSize: CGFloat = 40

                    ClusterBadge(imageCluster: cluster, fillPercent: 1, wave: wave)
                        .matchedGeometryEffect(id: cluster.id, in: namespace)
                        .scaleEffect(.init(renderedSize/70.0), anchor: .center)
                        .frame(width: renderedSize, height: renderedSize)

                    Spacer()
                }
            }

            Spacer()

            Button {
                onComplete?(manager.photo)
            } label: {
                Text("Save and Close")
                    .padding(20)
            }
            .buttonStyle(.borderedProminent)
        }
    }

    var instructionsView: some View {
        List {
            Section {
                Text("How to Play")
                    .font(.title)
                    .listRowBackground(Color.clear)
            }

            Section {
                let samplePixels: [Pixel] = [
                    .init(r: 47/255, g: 136/255, b: 255/255),
                    .init(r: 254/255, g: 230/255, b: 219/255),
                    .init(r: 36/255, g: 78/255, b: 78/255),
                    .init(r: 57/255, g: 32/255, b: 78/255),
                    .init(r: 242/255, g: 230/255, b: 217/255),
                    .init(r: 156/255, g: 74/255, b: 120/255)
                ]

                VStack(alignment: .leading) {
                    Text("**1.** Your image will be split into several colours")

                    HStack {
                        Spacer()
                        ForEach(samplePixels.enumerated(), id: \.offset) { (_, pixel) in
                            let renderedSize: CGFloat = 40

                            ClusterBadge(center: rgbToLab(pixel), fillPercent: 0, wave: wave)
                                .scaleEffect(.init(renderedSize/70.0), anchor: .center)
                                .frame(width: renderedSize, height: renderedSize)

                            Spacer()
                        }
                    }
                }
                VStack(alignment: .leading) {
                    Text("**2.** Point your camera at a similarly-coloured object to steal its colour for yourself")

                    HStack(spacing: 0) {
                        Spacer()

                        let sample = rgbToLab(samplePixels[0])
                        let renderedSize: CGFloat = 40

                        ClusterBadge(center: sample, fillPercent: 0, wave: wave)
                            .scaleEffect(.init(renderedSize/70.0), anchor: .center)
                            .frame(width: renderedSize, height: renderedSize)

                        Spacer()
                        Image(systemName: "arrow.right")
                        Spacer()

                        ClusterBadge(center: sample, fillPercent: 0.33, wave: wave)
                            .scaleEffect(.init(renderedSize/70.0), anchor: .center)
                            .frame(width: renderedSize, height: renderedSize)

                        Spacer()
                        Image(systemName: "arrow.right")
                        Spacer()

                        ClusterBadge(center: sample, fillPercent: 0.66, wave: wave)
                            .scaleEffect(.init(renderedSize/70.0), anchor: .center)
                            .frame(width: renderedSize, height: renderedSize)

                        Spacer()
                        Image(systemName: "arrow.right")
                        Spacer()

                        ClusterBadge(center: sample, fillPercent: 1, wave: wave)
                            .scaleEffect(.init(renderedSize/70.0), anchor: .center)
                            .frame(width: renderedSize, height: renderedSize)

                        Spacer()
                    }
                }
                VStack(alignment: .leading) {
                    Text("**3.** Steal all the colours for your photo!")

                    HStack {
                        Spacer()
                        ForEach(samplePixels.enumerated(), id: \.offset) { (_, pixel) in
                            let renderedSize: CGFloat = 40

                            ClusterBadge(center: rgbToLab(pixel), fillPercent: 1, wave: wave)
                                .scaleEffect(.init(renderedSize/70.0), anchor: .center)
                                .frame(width: renderedSize, height: renderedSize)

                            Spacer()
                        }
                    }
                }
            }

            Section {
                Button {
                    showTutorial = false
                } label: {
                    Text("Got it!")
                        .padding(20)
                }
                .buttonStyle(.borderedProminent)
                .frame(maxWidth: .infinity)
                .listRowBackground(Color.clear)
            }
        }
    }
}

@Animatable
struct ClusterBadge: View {
    @AnimatableIgnored var center: Lab
    @AnimatableIgnored var fillPercent: CGFloat
    var wave: CGFloat

    init(center: Lab, fillPercent: CGFloat, wave: CGFloat) {
        self.center = center
        self.fillPercent = fillPercent
        self.wave = wave
    }

    init(imageCluster: ImageColorCluster, fillPercent: CGFloat, wave: CGFloat) {
        self.center = imageCluster.colorCluster.center
        self.fillPercent = fillPercent
        self.wave = wave
    }

    var body: some View {
        ZStack {
            let contrastingColor = center.l > 50 ? Color.black : .white
            // reference colour
            let refColor = labToRGB(center).color

            // center "fills up" according to how done the progress is
            WaveShape(wavelength: 10, amplitude: 3, offset: wave * 10, fillPercent: fillPercent)
                .fill(refColor)
                .stroke(contrastingColor, lineWidth: 1)
                .animation(.interactiveSpring, value: fillPercent)
                .clipShape(Circle())
                .frame(width: 70 - 12 + 2, height: 70 - 12 + 2) // OD of 60

            Circle()
                .stroke(contrastingColor, lineWidth: 12) // effective ID of 58, OD of 82
                .stroke(refColor, lineWidth: 10)
                .frame(width: 70, height: 70)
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
