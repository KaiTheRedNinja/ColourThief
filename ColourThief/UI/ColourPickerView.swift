//
//  ColourPickerView.swift
//  ColourThief
//
//  Created by Kai Quan Tay on 2/12/26.
//

import SwiftUI
import AVFoundation
import Dispatch

struct CameraPreviewView: UIViewRepresentable {
    let session: AVCaptureSession

    // We create a UIView subclass that is backed by a video layer
    class VideoPreviewView: UIView {
        override class var layerClass: AnyClass {
            AVCaptureVideoPreviewLayer.self
        }

        var videoPreviewLayer: AVCaptureVideoPreviewLayer {
            return layer as! AVCaptureVideoPreviewLayer
        }
    }

    func makeUIView(context: Context) -> VideoPreviewView {
        let view = VideoPreviewView()
        view.videoPreviewLayer.session = session
        view.videoPreviewLayer.videoGravity = .resizeAspectFill
        return view
    }

    func updateUIView(_ uiView: VideoPreviewView, context: Context) {
        // Here we would handle screen rotations if necessary
    }
}

struct ColourPickerView: View {
    @State private var cameraManager = CameraManager()
    var centerPixelChanged: ((Pixel) -> Void)? = nil

    var body: some View {
        ZStack {
            // Dark background for the camera
            Color.black.ignoresSafeArea()

            if cameraManager.isCameraAuthorized {
                // 1. The preview layer in the background
                CameraPreviewView(session: cameraManager.session)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .ignoresSafeArea()
                    .onAppear {
                        cameraManager.startSession()
                    }
                    .onDisappear {
                        cameraManager.stopSession()
                    }

                // 3. Show the captured photo if it exists
                if let capturedImage = cameraManager.capturedImage,
                   let image = UIImage(data: capturedImage) {
                    VStack {
                        HStack {
                            Spacer()
                            Image(uiImage: image)
                                .resizable()
                                .scaledToFill()
                                .frame(width: 100, height: 150)
                                .cornerRadius(10)
                                .shadow(radius: 5)
                                .padding()
                                .onTapGesture {
                                    // Discard the photo
                                    withAnimation {
                                        cameraManager.capturedImage = nil
                                    }
                                }
                        }
                        Spacer()
                    }
                }
            } else {
                // Denied Permissions Screen
                VStack(spacing: 20) {
                    Image(systemName: "camera.slash")
                        .font(.system(size: 50))
                        .foregroundColor(.gray)
                    Text("No camera access")
                        .font(.title3)
                        .foregroundColor(.white)
                    Text("Please enable access in Settings.")
                        .foregroundColor(.gray)
                }
            }
        }
        .overlay {
            // The circle to show where the center of the screen is
            Circle()
                .stroke(Color.white, lineWidth: 12)
                .stroke(cameraManager.currentCenterPixel.color, lineWidth: 10)
                .frame(width: 70, height: 70)
        }
        .onChange(of: cameraManager.currentCenterPixel) { _, newValue in
            centerPixelChanged?(newValue)
        }
    }
}
