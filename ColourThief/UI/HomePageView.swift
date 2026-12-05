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

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 150, maximum: 300), spacing: 10)], spacing: 10) {
                    // add new photo button
                    PhotosPicker(selection: $pickerItem, matching: .images) {
                        RoundedRectangle(cornerRadius: 30)
                            .fill(.clear)
                            .glassEffect(.regular.interactive(), in: RoundedRectangle(cornerRadius: 30))
                            .aspectRatio(0.8, contentMode: .fit)
                            .overlay {
                                VStack {
                                    Text("Choose a photo to fill up")
                                    Spacer()
                                    Text("Colourful".rainbow() + " ones are best!")
                                }
                                .padding(25)
                            }
                            .overlay {
                                Image(systemName: "plus")
                                    .font(.largeTitle)
                            }
                            .foregroundStyle(.black)
                    }

                    ForEach(storage.completedPhotoIDs, id: \.self) { id in
                        if let photo = storage.photoFor(id: id) {
                            Image(uiImage: photo.completedImage)
                                .resizable()
                                .scaledToFit()
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                        }
                    }
                }
                .padding(.horizontal, 20)
            }
            .navigationTitle("Your Stash")
            .navigationBarTitleDisplayMode(.inline)
        }
        .onAppear {
            storage.loadFromFileSystem()
        }
    }

    enum Page: Hashable {
        case newPhoto(UIImage)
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
