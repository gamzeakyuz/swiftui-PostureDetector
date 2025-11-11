//
//  ContentView.swift
//  Posture Detector
//
//  Created by GamzeAkyuz on 8.11.2025.
//

import SwiftUI
import Vision

struct ContentView: View {
    
    @StateObject private var cameraService = CameraService()
    
    @State private var isMenuOpen: Bool = false
    
    private var mainWarningMessage: String {
        (cameraService.postureWarning.split(separator: "\n").first ?? "")
            .trimmingCharacters(in: .whitespaces)
    }
    
    private var debugInfo: String {
        cameraService.postureWarning.split(separator: "\n", maxSplits: 1)
            .dropFirst()
            .joined(separator: "\n")
    }
    
    var body: some View {
        
        GeometryReader { geometry in
            ZStack { // Ana konteyner
                
                // 1. KATMAN: KAMERA
                if cameraService.isPermissionGranted {
                    CameraView(session: cameraService.session)
                        .background(Color.clear)
                        .ignoresSafeArea()
                } else if let errorMessage = cameraService.errorMessage {
                } else {
                    ProgressView()
                }
                
                // 2. KATMAN: İSKELET
                Canvas { context , size in
                    guard cameraService.isAnalysisActive else { return }
                    drawSkeleton(context: &context,
                                 points: cameraService.detectedPoints,
                                 size: size)
                }
                .ignoresSafeArea()
                .background(Color.clear)
                
                // --- 3. KATMAN: ARAYÜZ
                
                // BÖLGE 1: ALT TARAF (Uyarı ve Kalibrasyon)
                VStack {
                    Spacer()
                    
                    // KALİBRE ET DÜĞMESİ
                    if cameraService.isAnalysisActive {
                        Button {
                            cameraService.calibrate()
                        } label: {
                            switch cameraService.calibrationState {
                            case .notCalibrated:
                                Text("Başlamak için Kalibre Et")
                            case .calibrating:
                                Text("Kalibre Ediliyor..")
                            case .calibrated(_):
                                Text("Yeniden Kalibre Et")
                            }
                        }
                        .padding()
                        .font(.headline)
                        .background(Color.blue)
                        .foregroundColor(.white)
                        .cornerRadius(10)
                        .padding(.bottom, 5)
                        .disabled(cameraService.calibrationState == .calibrating)
                    }
                    
                    // UYARI METNİ
                    HStack(spacing: 12) {
                        Image(systemName: iconForWarning(mainWarningMessage))
                            .font(.title3.weight(.medium))
                            .foregroundColor(.white.opacity(0.8))
                            .padding(.leading, 12)
                        
                        Text(mainWarningMessage)
                            .font(.headline.weight(.semibold))
                            .foregroundColor(.white)
                            .padding(.vertical, 16)
                            .padding(.trailing, 12)
                            .frame(maxWidth: .infinity, alignment: .bottomLeading)
                    }
                    
                    .frame(maxWidth: .infinity)
                    .background(
                        backgroundColorForWarning(mainWarningMessage).opacity(0.6)
                            .background(.ultraThinMaterial)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 20))
                    .overlay(RoundedRectangle(cornerRadius: 20).stroke(Color.white.opacity(0.2),lineWidth: 1))
                    .shadow(color: .black.opacity(0.3), radius: 8, y: 4)
                    .padding(.horizontal)
                    .padding(.bottom, 10)
                }
                .padding()
                
                // BÖLGE 2: SOL ÜST KÖŞE (Debug Bilgisi)
                VStack {
                    if !debugInfo.isEmpty && cameraService.isAnalysisActive {
                        Text(debugInfo)
                            .font(.caption2)
                            .multilineTextAlignment(.leading)
                            .padding(5)
                            .background(Color.black.opacity(0.6))
                            .foregroundColor(.white)
                            .cornerRadius(5)
                    }
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .padding()
                
                // YENİ: BÖLGE 3: SAĞ ÜST KÖŞE (Açılır Menü)
                VStack(alignment: .trailing, spacing: 10) {
                    
                    // 1. Menü Tetikleyici
                    Button {
                        withAnimation(.bouncy) {
                            isMenuOpen.toggle()
                        }
                    } label: {
                        Image(systemName: isMenuOpen ? "xmark.circle.fill" : "gearshape.fill")
                            .font(.system(size: 30))
                            .foregroundColor(.white)
                            .shadow(radius: 3)
                            .padding(5)
                    }
                    
                    // 2. Açılır Menü Kutusu
                    if isMenuOpen {
                        VStack(spacing: 20) {
                            
                            // Başlat/Durdur Düğmesi
                            Button {
                                cameraService.toggleAnalysis()
                            } label: {
                                Image(systemName: cameraService.isAnalysisActive ? "pause.fill" : "play.fill")
                                    .font(.system(size: 24))
                                    .frame(width: 44, height: 44) // Sabit boyut
                                    .background(Circle().fill(Color.black.opacity(0.5)))
                                    .foregroundColor(.white)
                            }
                            
                            // Titreşim Düğmesi
                            Button {
                                cameraService.isHapticFeedbackEnabled.toggle()
                            } label: {
                                Image(systemName: cameraService.isHapticFeedbackEnabled ? "iphone.radiowaves.left.and.right" : "iphone.slash")
                                    .font(.system(size: 24))
                                    .frame(width: 44, height: 44) // Sabit boyut
                                    .background(Circle().fill(Color.black.opacity(0.5)))
                                    .foregroundColor(cameraService.isHapticFeedbackEnabled ? .cyan : .gray)
                            }
                            
                            Button {
                                cameraService.switchCamera()
                            }label: {
                                Image(systemName: "arrow.triangle.2.circlepath.camera.fill")
                                    .font(.system(size: 24))
                                    .frame(width: 24, height: 24)
                                    .background(Circle().fill(Color.black.opacity(0.5)))
                                    .foregroundColor(.white)
                            }
                        }
                        .padding()
                        .background(Color.black.opacity(0.6))
                        .cornerRadius(20)
                        .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                    
                    Spacer()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                .padding()
            }
            .overlay(content: {
                Rectangle()
                    .stroke(LinearGradient(gradient: Gradient(colors: [Color.purple, Color.orange, Color.white, Color.pink]), startPoint: .bottomLeading, endPoint: .top), lineWidth: 6)
                    .ignoresSafeArea(.all)
            })
            .onDisappear {
                cameraService.stopSession()
            }
        }
    }
    
    private func backgroundColorForWarning(_ message: String) -> Color {
        if message.contains("Dikkat") {
            return Color.red.opacity(0.8)
        }
        if message.contains("Kalibre") || message.contains("Lütfen") || message.contains("Durduruldu") {
            return Color.blue.opacity(0.8)
        }
        return Color.green.opacity(0.7)
    }
    
    private func iconForWarning(_ message: String) -> String {
        if message.contains("DİKKAt") {
             return "exclamationmark.triangle.fill"
        }
        if message.contains("Kalibre") || message.contains("Lütfen") || message.contains("Durduruldu") {
            return "info.circle.fill"
        }
        return "checkmark.circle.fill"
    }
    
    private func drawSkeleton(context: inout GraphicsContext, points: [VNHumanBodyPoseObservation.JointName: CGPoint], size: CGSize) {
        
        guard let neck = points[.neck],
              let leftShoulder = points[.leftShoulder],
              let rightShoulder = points[.rightShoulder],
              let root = points[.root],
              let leftHip = points[.leftHip],
              let rightHip = points[.rightHip]
        else {
            if let neck = points[.neck], let  leftShoulder = points[.leftShoulder], let rightShoulder = points[.rightShoulder] {
                drawShoulderLine(context: &context, neck: neck, leftShoulder: leftShoulder, rightShoulder: rightShoulder, size: size)
            }
            return
        }
        
        drawShoulderLine(context: &context, neck: neck, leftShoulder: leftShoulder, rightShoulder: rightShoulder, size: size)
        
        let neckScreen = convert(point: neck, to: size)
        let rootScreen = convert(point: root, to: size)
        
        var spinePath = Path()
        spinePath.move(to: neckScreen)
        spinePath.addLine(to: rootScreen)
        context.stroke(spinePath, with: .color(.cyan), lineWidth: 3)
        
        let leftHipScreen = convert(point: leftHip, to: size)
        let rightHipScreen = convert(point: rightHip, to: size)
        
        var hipPath = Path()
        hipPath.move(to: leftHipScreen)
        hipPath.addLine(to: rootScreen)
        hipPath.addLine(to: rightHipScreen)
        context.stroke(hipPath, with: .color(.cyan), lineWidth: 3)
        
        for point in [neck, leftShoulder, rightShoulder, root, leftHip, rightHip] {
            let screenPoint = convert(point: point, to: size)
            let rect = CGRect(x: screenPoint.x - 5 , y: screenPoint.y - 5, width: 10, height: 10)
            context.fill(Path(ellipseIn: rect), with: .color(.orange))
        }
        
    }
    private func drawShoulderLine(context: inout GraphicsContext, neck: CGPoint, leftShoulder: CGPoint, rightShoulder: CGPoint, size: CGSize) {
        
        let neckScreen = convert(point: neck, to: size)
        let leftShoulderScreen = convert(point: leftShoulder, to: size)
        let rightShoulderScreen = convert(point: rightShoulder, to: size)
        
        var path = Path()
        path.move(to: leftShoulderScreen)
        path.addLine(to: neckScreen)
        path.addLine(to: rightShoulderScreen)
        
        context.stroke(path, with: .color(.cyan), lineWidth: 3)
        
    }
    
    private func convert(point: CGPoint, to size: CGSize) -> CGPoint {
        let screenX = point.x * size.width
        let screenY = (1 - point.y) * size.height
        return CGPoint(x: screenX, y: screenY)
    }
}

#Preview {
    ContentView()
}
