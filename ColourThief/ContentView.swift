import SwiftUI
import Playgrounds
import PhotosUI

struct ContentView: View {
    @State var pickerItem: PhotosPickerItem?
    @State var selectedImage: Image?

    var body: some View {
        VStack {
            PhotosPicker("Select a picture", selection: $pickerItem, matching: .images)
                .onChange(of: pickerItem) { _, newValue in
                    Task {
                        do {
                            selectedImage = try await newValue?.loadTransferable(type: Image.self)
                        } catch {
                            print("Could not load transferrable")
                        }
                    }
                }

            if let selectedImage {
                selectedImage
                    .resizable()
                    .scaledToFit()
            }
        }
    }
}
