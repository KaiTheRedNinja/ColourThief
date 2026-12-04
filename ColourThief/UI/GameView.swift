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
    @State var blink: Bool = false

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
                ZStack {
                    // The circle which fills up when the colour matches
                    if let targetedCluster = manager.targetedCluster {
                        let contrastingColor = targetedCluster.colorCluster.center.l > 50 ? Color.black : .white

                        Circle()
                            .stroke(contrastingColor, lineWidth: 12)
                            .stroke(labToRGB(targetedCluster.colorCluster.center).color, lineWidth: 10)
                            .frame(width: 70 + 12*2, height: 70 + 12*2)

                        // backdrop of the center pixel
                        Circle()
                            .stroke(contrastingColor, lineWidth: 10)
                            .frame(width: 70, height: 70)
                    }

                    // TODO: edge of the view "fills up" according to how accurate the colour is
                    let accuracy = manager.target?.accuracyToTarget ?? 1
                    MidpointArc(center: .degrees(90), theta: .degrees(60 + 300 * accuracy)) // min 60 degrees, max 360 degrees
                        .stroke(centerPixel.color, lineWidth: 10)
                        .animation(.interactiveSpring, value: accuracy)
                        .frame(width: 70, height: 70)

                    // TODO: center "fills up" according to how done the progress is
                }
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
        var path = Path()
        let radius = min(rect.width, rect.height)/2
        let centerPoint = CGPoint(x: rect.midX, y: rect.midY)

        path.addArc(center: centerPoint, radius: radius, startAngle: center - theta/2, endAngle: center + theta/2, clockwise: false)
        return path
    }
}
