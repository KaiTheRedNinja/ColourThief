//
//  PhotoPickerView.swift
//  ColourThief
//
//  Created by Kai Quan Tay on 4/12/26.
//

//import SwiftUI
//import PhotosUI
//
//struct PhotoPickerView: View {
//    @State var pickerItem: PhotosPickerItem?
//    @State var selectedRawImage: UIImage?
//
//    var body: some View {
//        if let selectedRawImage {
//            GameView(selectedRawImage: selectedRawImage)
//        } else {
//            PhotosPicker("Select a picture. Colourful ones work best!", selection: $pickerItem, matching: .images)
//                .onChange(of: pickerItem) { _, newValue in
//                    Task {
//                        do {
//                            guard let data = try await newValue?.loadTransferable(type: Data.self),
//                                  let rawImage = UIImage(data: data)
//                                    else {
//                                print("No data found, or image could not be loaded")
//                                return
//                            }
//                            self.selectedRawImage = rawImage
//                        } catch {
//                            print("Could not load transferrable")
//                        }
//                    }
//                }
//        }
//    }
//}
