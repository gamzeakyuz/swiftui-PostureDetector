//
//  CameraView.swift
//  Posture Detector
//
//  Created by GamzeAkyuz on 8.11.2025.
//

import SwiftUI
import AVFoundation

struct CameraView: UIViewRepresentable {
    
    var session: AVCaptureSession
    
    func makeUIView(context: Context) -> UIVideoPreviewView {
        
        let view = UIVideoPreviewView()
        view.videoPreviewLayer.videoGravity = .resizeAspectFill
        view.videoPreviewLayer.session = session
        
        return view
    }
    func updateUIView(_ uiView: UIVideoPreviewView, context: Context) {
        if uiView.videoPreviewLayer.session != session {
            uiView.videoPreviewLayer.session = session
        }
    }
    
    class UIVideoPreviewView: UIView {
        
        override class var layerClass: AnyClass {
            AVCaptureVideoPreviewLayer.self
        }
        
        var videoPreviewLayer: AVCaptureVideoPreviewLayer {
            return layer as! AVCaptureVideoPreviewLayer
        }
        
        override func layoutSubviews() {
            super.layoutSubviews()
            videoPreviewLayer.frame = self.bounds
        }
    }
}
