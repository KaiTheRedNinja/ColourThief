//
//  ColourPickerView.swift
//  ColourThief
//
//  Created by Kai Quan Tay on 2/12/26.
//

import SwiftUI
import AVFoundation

// camera capture code from https://swiftprogramming.com/camera-swiftui/
@Observable
class CameraManager: NSObject {
    // 1. The main capture session
    let session = AVCaptureSession()

    // 2. Output for taking photos
    private let photoOutput = AVCapturePhotoOutput()

    // 3. States for the UI
    var isCameraAuthorized = false
    var capturedImage: Data?

    // Dedicated thread to avoid blocking the User Interface
    private let sessionQueue = DispatchQueue(label: "com.yourdomain.cameraQueue")

    override init() {
        super.init()
        checkPermissions()
    }

    // MARK: - Permissions
    private func checkPermissions() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            self.isCameraAuthorized = true
            self.setupCamera()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                DispatchQueue.main.async {
                    self?.isCameraAuthorized = granted
                    if granted { self?.setupCamera() }
                }
            }
        default:
            self.isCameraAuthorized = false
        }
    }

    // MARK: - Camera Setup
    private func setupCamera() {
        sessionQueue.async { [weak self] in
            guard let self = self else { return }

            self.session.beginConfiguration()

            // a. Find the device (Default rear camera)
            guard let videoDevice = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back) else {
                print("No camera was found")
                self.session.commitConfiguration()
                return
            }

            // b. Create the input
            do {
                let videoDeviceInput = try AVCaptureDeviceInput(device: videoDevice)
                if self.session.canAddInput(videoDeviceInput) {
                    self.session.addInput(videoDeviceInput)
                }
            } catch {
                print("Error creating input: \(error.localizedDescription)")
                self.session.commitConfiguration()
                return
            }

            // c. Create the photo output
            if self.session.canAddOutput(self.photoOutput) {
                self.session.addOutput(self.photoOutput)
            }

            self.session.commitConfiguration()
        }
    }

    // MARK: - Session Control
    func startSession() {
        sessionQueue.async {
            if !self.session.isRunning {
                self.session.startRunning()
            }
        }
    }

    func stopSession() {
        sessionQueue.async {
            if self.session.isRunning {
                self.session.stopRunning()
            }
        }
    }

    // MARK: - Photo Capture
    func capturePhoto() {
        let settings = AVCapturePhotoSettings()
        // Here you can configure the flash, high resolution, etc.
        self.photoOutput.capturePhoto(with: settings, delegate: self)
    }
}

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

// Delegate implementation to receive the photo
extension CameraManager: AVCapturePhotoCaptureDelegate {
    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        guard let data = photo.fileDataRepresentation() else { return }

        DispatchQueue.main.async {
            self.capturedImage = data
        }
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
                                    .fill(Color.white)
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
