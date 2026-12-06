//
//  HomePageView.swift
//  ColourThief
//
//  Created by Kai Quan Tay on 5/12/26.
//

import SwiftUI
import PhotosUI

struct HomePageView: View {
    @State var path: [Page] = []
    @State var storage: PhotoStorageManager = .init()

    @State var pickerItem: PhotosPickerItem?

    @Namespace var namespace

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 150, maximum: 300), spacing: 20)], spacing: 20) {
                    // add new photo button
                    PhotosPicker(selection: $pickerItem, matching: .images) {
                        RoundedRectangle(cornerRadius: 30)
                            .fill(.clear)
                            .glassEffect(.regular.interactive(), in: RoundedRectangle(cornerRadius: 30))
                            .aspectRatio(0.8, contentMode: .fit)
                            .overlay {
                                VStack {
                                    Text("Choose a photo to fill")
                                    Spacer()
                                    Text("Colourful".rainbow() + " ones are best!")
                                }
                                .padding(25)
                            }
                            .overlay {
                                Image(systemName: "plus")
                                    .font(.largeTitle)
                            }
                            .foregroundStyle(.primary)
                            .multilineTextAlignment(.center)
                    }
                    .buttonStyle(.plain)
                    .onChange(of: pickerItem) { _, newValue in
                        guard let newValue else { return }

                        Task {
                            do {
                                guard let data = try await newValue.loadTransferable(type: Data.self),
                                      let rawImage = UIImage(data: data)
                                        else {
                                    print("No data found, or image could not be loaded")
                                    return
                                }
                                self.path.append(.newPhoto(rawImage))
                            } catch {
                                print("Could not load transferrable")
                            }
                        }
                    }

                    ForEach(storage.completedPhotoIDs.reversed(), id: \.self) { id in
                        if let photo = storage.photoFor(id: id) {
                            photoView(photo: photo)
                        }
                    }
                }
                .padding(.horizontal, 20)
            }
            .navigationTitle("Your Stash")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: Page.self) { page in
                switch page {
                case .newPhoto(let rawImage):
                    GameView(selectedRawImage: rawImage, namespace: namespace) { finishedPhoto in
                        storage.add(photo: finishedPhoto)
                        path = []
                    }
                case .previousPhoto(let photo):
                    PastPhotoView(photo: photo, namespace: namespace)
                }
            }
        }
        .onAppear {
            storage.loadFromFileSystem()
        }
    }

    enum Page: Hashable {
        case newPhoto(UIImage)
        case previousPhoto(Photo)
    }

    func photoView(photo: Photo) -> some View {
        VStack {
            Image(uiImage: photo.completedImage)
                .resizable()
                .scaledToFit()
                .matchedTransitionSource(id: photo.id, in: namespace)
                .clipShape(RoundedRectangle(cornerRadius: 20))
                .rotationEffect(.degrees(2))

            let diameter: CGFloat = 30
            let scale = diameter / 70
            let gridSplit = photo.clusters.evenSplit(maxCount: 4)

            VStack(spacing: 10) {
                ForEach(gridSplit.enumerated(), id: \.offset) { (_, row) in
                    HStack(spacing: 10) {
                        ForEach(row) { cluster in
                            ClusterBadge(imageCluster: cluster, fillPercent: 1, wave: 0)
                                .matchedGeometryEffect(id: cluster.id, in: namespace)
                                .scaleEffect(.init(scale), anchor: .center)
                                .frame(width: diameter, height: diameter)
                        }
                    }
                }
            }
        }
        .background {
            Color.white.opacity(0.001)
        }
        .onTapGesture {
            path.append(.previousPhoto(photo))
        }
        .contextMenu {
            Text("Created " + photo.completionDateDescription)
            Button("Open") {
                path.append(.previousPhoto(photo))
            }
            Button("Delete", role: .destructive) {
                withAnimation {
                    storage.delete(id: photo.id)
                }
            }
        }
        .frame(maxHeight: 300)
    }
}

extension StringProtocol {
    func rainbow() -> AttributedString {
        var attr = AttributedString()

        // NOTE: yellow skipped due to poor readability
        let rainbow: [Color] = [.red, .orange, .green, .blue, .purple, .pink]

        for (index, character) in self.enumerated() {
            var attrChar = AttributedString(String(character))
            let color = rainbow[index%rainbow.count]
            attrChar.foregroundColor = color
            attr += attrChar
        }

        let baseFont = (self as? AttributedString)?.font ?? .body
        attr.font = baseFont.bold()

        return attr
    }
}

extension Array {
    /// Splits an array into groups no larger than maxCount, aiming to reduce the number of groups and size difference between groups.
    func evenSplit(maxCount: Int) -> [ArraySlice<Element>] {
        guard !isEmpty else { return [] }
        let groupCount = self.count.div(maxCount, rounded: .up)
        // determine the size that fits the group count
        let bestFitSize = self.count.div(groupCount, rounded: .up)
        // build the resultant array
        var result: [ArraySlice<Element>] = []
        for groupIndex in 0..<groupCount {
            let minIndex = bestFitSize * groupIndex
            let maxIndex = Swift.min(self.count, minIndex + bestFitSize)
            result.append(self[minIndex..<maxIndex])
        }
        return result
    }
}

extension Int {
    func div(_ rhs: Int, rounded roundingMethod: FloatingPointRoundingRule) -> Int {
        Int((CGFloat(self)/CGFloat(rhs)).rounded(roundingMethod))
    }
}
