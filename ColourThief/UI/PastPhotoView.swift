//
//  PastPhotoView.swift
//  ColourThief
//
//  Created by Kai Quan Tay on 6/12/26.
//

import SwiftUI

struct PastPhotoView: View {
    @State var photo: Photo
    var namespace: Namespace.ID

    var body: some View {
        VStack {
            Spacer()

            ZStack {
                Image(uiImage: photo.completedImage)
                    .resizable()
                    .scaledToFit()
                    .grayscale(1.0)
                    .opacity(0.2)

                ForEach(photo.clusters) { cluster in
                    if cluster.obtained {
                        Image(uiImage: cluster.maskedImage)
                            .resizable()
                            .scaledToFit()
                            .opacity(0.5)
                    }
                }
            }

            HStack {
                Spacer()
                ForEach($photo.clusters) { $cluster in
                    let renderedSize: CGFloat = 40

                    ClusterBadge(imageCluster: cluster, fillPercent: cluster.obtained ? 1 : 0, wave: 0)
                        .scaleEffect(.init(renderedSize/70.0), anchor: .center)
                        .frame(width: renderedSize, height: renderedSize)
                        .onTapGesture {
                            cluster.obtained.toggle()
                        }

                    Spacer()
                }
            }
            Text("Tap to show/hide a colour")
                .italic()
                .foregroundStyle(.secondary)

            Spacer()

            Text("Colours stolen on \(photo.completionDateDescription)")
        }
        .navigationTransition(.zoom(sourceID: photo.id, in: namespace))
    }
}
