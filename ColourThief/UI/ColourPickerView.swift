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

    var body: some View {
        // Dark background for the camera
        Color.black.ignoresSafeArea()

        if cameraManager.isCameraAuthorized {
            // 1. The preview layer in the background
            CameraPreviewView(session: cameraManager.session)
                .ignoresSafeArea()
                .onAppear {
                    cameraManager.startSession()
                }
                .onDisappear {
                    cameraManager.stopSession()
                }

            // 2. Overlaid User Interface elements
            VStack {
                Spacer()

                // Camera controls
                HStack {
                    Spacer()

                    // Capture Button
                    Button(action: {
                        cameraManager.capturePhoto()
                    }) {
                        Circle()
                            .stroke(Color.white, lineWidth: 3)
                            .frame(width: 70, height: 70)
                            .overlay(
                                Circle()
                                    .fill(cameraManager.currentCenterPixel.color)
                                    .frame(width: 60, height: 60)
                            )
                    }
                    .padding(.bottom, 30)

                    Spacer()
                }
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
}
