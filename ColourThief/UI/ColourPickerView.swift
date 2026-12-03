//
//  ColourPickerView.swift
//  ColourThief
//
//  Created by Kai Quan Tay on 2/12/26.
//

import SwiftUI
import AVFoundation
import Dispatch

// camera capture code from https://swiftprogramming.com/camera-swiftui/
@Observable
class CameraManager: NSObject {
    // 1. The main capture session
    let session = AVCaptureSession()

    // 2. Output for taking photos
    private let photoOutput = AVCapturePhotoOutput()
    private let videoOutput = AVCaptureVideoDataOutput()

    // 3. States for the UI
    var isCameraAuthorized = false
    var capturedImage: Data?

    var currentCenterPixel: Pixel = .init(r: 0, g: 0, b: 0)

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
            if self.session.canAddOutput(self.videoOutput) {
                self.videoOutput.alwaysDiscardsLateVideoFrames = true
                self.videoOutput.videoSettings = [
                    kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA
                ]
                self.videoOutput.setSampleBufferDelegate(self, queue: .init(label: "cameraQueue", qos: .background))
                self.session.addOutput(self.videoOutput)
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
nonisolated extension CameraManager: AVCapturePhotoCaptureDelegate, AVCaptureVideoDataOutputSampleBufferDelegate {
    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        guard let data = photo.fileDataRepresentation() else { return }

        DispatchQueue.main.async {
            self.capturedImage = data
        }
    }
    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        // from https://stackoverflow.com/questions/15726761/make-an-uiimage-from-a-cmsamplebuffer
        let imageBuffer = CMSampleBufferGetImageBuffer(sampleBuffer)

        // Lock the base address of the pixel buffer
        CVPixelBufferLockBaseAddress(imageBuffer!, CVPixelBufferLockFlags.readOnly);

        // Get the number of bytes per row for the pixel buffer
        let baseAddress = CVPixelBufferGetBaseAddress(imageBuffer!);

        // Get the number of bytes per row for the pixel buffer
        let bytesPerRow = CVPixelBufferGetBytesPerRow(imageBuffer!);
        // Get the pixel buffer width and height
        let width = CVPixelBufferGetWidth(imageBuffer!);
        let height = CVPixelBufferGetHeight(imageBuffer!);

        // Create a device-dependent RGB color space
        let colorSpace = CGColorSpaceCreateDeviceRGB();

        // Create a bitmap graphics context with the sample buffer data
        var bitmapInfo: UInt32 = CGBitmapInfo.byteOrder32Little.rawValue
        bitmapInfo |= CGImageAlphaInfo.premultipliedFirst.rawValue & CGBitmapInfo.alphaInfoMask.rawValue
        //let bitmapInfo: UInt32 = CGBitmapInfo.alphaInfoMask.rawValue
        let context = CGContext.init(
            data: baseAddress,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: bytesPerRow,
            space: colorSpace,
            bitmapInfo: bitmapInfo
        )
        // Create a Quartz image from the pixel data in the bitmap graphics context
        let quartzImage = context?.makeImage();
        // Unlock the pixel buffer
        CVPixelBufferUnlockBaseAddress(imageBuffer!, CVPixelBufferLockFlags.readOnly);

        // process the bytes from the image
        guard let cgImage = quartzImage,
              let data = cgImage.dataProvider?.data, // NOTE: this is CFData, not Data
              let bytes = CFDataGetBytePtr(data)
        else {
            print("Could not get bytes")
            return
        }

        let centerPixelY = cgImage.height / 2
        let centerPixelX = cgImage.width / 2
        let bytesPerPixel = cgImage.bitsPerPixel / cgImage.bitsPerComponent
        let offset = (centerPixelY * cgImage.bytesPerRow) + (centerPixelX * bytesPerPixel)

        let components = (r: bytes[offset + 2], g: bytes[offset + 1], b: bytes[offset + 0]) // BGR order
        // convert the RGB values from 0...255 to 0...1
        let pixel = Pixel(
            r: CGFloat(components.r) / 255,
            g: CGFloat(components.g) / 255,
            b: CGFloat(components.b) / 255
        )
        Task { @MainActor in
            self.currentCenterPixel = pixel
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
