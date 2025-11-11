//
//  CameraService.swift
//  Posture Detector
//
//  Created by GamzeAkyuz on 8.11.2025.
//

import Foundation
import AVFoundation
import Combine
import Vision
import UIKit

class CameraService: NSObject, ObservableObject, AVCaptureVideoDataOutputSampleBufferDelegate {
    
    let session = AVCaptureSession()
    
    @Published var errorMessage: String?
    @Published var isPermissionGranted = false
    @Published var isAnalysisActive: Bool = false
    
    @Published var isHapticFeedbackEnabled: Bool = false
    private var hapticGenerator: UINotificationFeedbackGenerator?
    
    @Published var postureWarning: String = "Analizi başlatmak için menüyü (⚙️) açın ve play (▶️) basın."
    
    @Published var detectedPoints: [VNHumanBodyPoseObservation.JointName: CGPoint] = [:]
    
    @Published private var slouchBaseline: CGFloat = 0.0
    @Published private var techNeckBaseline: CGFloat = 0.0
    @Published private var tiltBaseline: CGFloat = 0.0
    
    private let slouchTolerance: CGFloat = 0.05
    private let techNeckToTolerance: CGFloat = 0.04
    private let tiltTolerance: CGFloat = 0.05
    
    @Published var calibrationState: CalibrationState = .notCalibrated
    
    private enum PostureAlertState { case neutral, alertTriggered }
    private var alertState: PostureAlertState = .neutral
    
    enum CalibrationState: Equatable {
        case notCalibrated
        case calibrating
        case calibrated(Date)
    }
    
    
    @Published var currentCameraPosition: AVCaptureDevice.Position = .front
    
    override init(){
        super.init()
        checkCameraPermission()
    }
    //kamera iznini ayarla
    private func checkCameraPermission() {
        
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            self.isPermissionGranted = true
            DispatchQueue.global(qos: .userInitiated).async {
                self.setupCameraSession()
            }
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { granted in
                DispatchQueue.main.async {
                    self.isPermissionGranted = granted
                    if granted {
                        DispatchQueue.global(qos: .userInitiated).async {
                            self.setupCameraSession()
                        }
                    } else {
                        self.errorMessage = "Kamera izni verilmedi."
                    }
                }
            }
        case .denied, .restricted:
            self.isPermissionGranted = false
            self.errorMessage = "Kamera izni reddedildi."
        @unknown default:
            fatalError("Bilinmeyen kamera yetki durumu.")
        }
        
    }
    
    //Kamera oturumunu ayarla
    private func setupCameraSession(){
        guard isPermissionGranted else { return }
        
        DispatchQueue.main.async {
            self.hapticGenerator = UINotificationFeedbackGenerator()
            self.hapticGenerator?.prepare()
        }
        
        session.beginConfiguration()
        
        guard let videoDevice = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front) else {
            
            DispatchQueue.main.async {
                self.errorMessage = "Ön kamera bulunamadı."
            }
            session.commitConfiguration()
            return
            
        }
        
        do {
            
            let videoDeviceInput = try AVCaptureDeviceInput(device: videoDevice)
            if session.canAddInput(videoDeviceInput) {
                session.addInput(videoDeviceInput)
            } else {
                DispatchQueue.main.async {
                    self.errorMessage = "Kamera girişi (input) eklenmedi"
                }
                
                session.commitConfiguration()
                return
            }
            
        } catch {
            
            DispatchQueue.main.async {
                self.errorMessage = "Kamera girişi oluşturulamadı: \(error.localizedDescription)"
            }
            session.commitConfiguration()
            return
            
        }
        
        session.sessionPreset = .high
        
        let  videoOutput = AVCaptureVideoDataOutput()
        
        videoOutput.setSampleBufferDelegate(self, queue: DispatchQueue(label: "videoOutputQueue", qos: .userInitiated))
        
        if session.canAddOutput(videoOutput){
            session.addOutput(videoOutput)
        } else {
            DispatchQueue.main.async {
                self.errorMessage = "Video çıkışı (output) eklenmedi"
            }
            session.commitConfiguration()
            return
        }
        
        session.commitConfiguration()
        
        DispatchQueue.global(qos: .userInitiated).async {
            self.session.startRunning()
        }
        
    }
    //kamera oturumunu kapat
    public func stopSession(){
        if session.isRunning {
            DispatchQueue.global(qos: .userInitiated).async {
                self.session.stopRunning()
            }
        }
    }
    
    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        
        analyzerFrame(sampleBuffer: sampleBuffer)
    }
    
    private func analyzerFrame(sampleBuffer: CMSampleBuffer) {
        
        guard self.isAnalysisActive else {
            return
        }
        
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else {
            return
        }
        
        
        // 1) Create the request; the completion only processes results.
        let bodyPoseRequest = VNDetectHumanBodyPoseRequest { [weak self] (request, error) in
            guard let self = self else { return }
            
            guard error == nil, let results = request.results as? [VNHumanBodyPoseObservation] else {
                print("Vision isteği başarısız oldu: \(error?.localizedDescription ?? "Bilinmeyen hata")")
                return
            }
            
            if let firstPerson = results.first {
                self.processBodyPose(observation: firstPerson)
            } else {
                DispatchQueue.main.async {
                    if self.calibrationState == .calibrating {
                        self.postureWarning = "Kalibre edilemiyor. \nKullanıcı algılanamadı."
                        self.calibrationState = .notCalibrated // Sadece Enum'u sıfırla
                    }else {
                        self.postureWarning = "Kullanıcı algılanmadı.."
                    }
                    self.detectedPoints = [:]
                }
            }
        }
        
        let visionOrientation: CGImagePropertyOrientation
        
        switch self.currentCameraPosition {
        case .front:
            visionOrientation = .leftMirrored
        case .back:
            visionOrientation = .right
        case .unspecified:
            visionOrientation = .leftMirrored
        @unknown default:
            visionOrientation = .leftMirrored
        }
        
        // 2) Perform the request after it has been fully created.
        do {
            let requestHandler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: visionOrientation, options: [:])
            try requestHandler.perform([bodyPoseRequest])
        } catch {
            print("Vision isteği gerçekleştirilemedi: \(error.localizedDescription)")
        }
    }
    
    private func processBodyPose(observation: VNHumanBodyPoseObservation) {
        
        var pointsToPublish: [VNHumanBodyPoseObservation.JointName: CGPoint] = [:]
        
        let relevantJoints: [VNHumanBodyPoseObservation.JointName] = [
            .neck, .leftShoulder, .rightShoulder, .leftHip, .rightHip, .root
        ]
        
        do {
            for jointName in relevantJoints {
                let point = try observation.recognizedPoint(jointName)
                if point.confidence > 0.1 {
                    pointsToPublish[jointName] = point.location
                }
            }
            
            
            guard let neckPoint = pointsToPublish[.neck],
                  let leftShoulderPoint = pointsToPublish[.leftShoulder],
                  let rightShoulderPoint = pointsToPublish[.rightShoulder] else {
                DispatchQueue.main.async {
                    if self.calibrationState == .calibrating {
                        self.postureWarning = "Kalibre edilemiyor. \n Lütfen kamerada tam görünün."
                        self.calibrationState = .notCalibrated
                    } else {
                        self.postureWarning = "Kullanıcı tam görünmüyor"
                    }
                    self.detectedPoints = [:]
                }
                return
            }
            
            let shoulderWidth = abs(rightShoulderPoint.x - leftShoulderPoint.x)
            
            guard shoulderWidth > 0.01 else {
                DispatchQueue.main.async {
                    
                    if self.calibrationState == .calibrating {
                        self.postureWarning = "Kalibre edilemiyor. \nOmuz genişliği hesaplanamıyor."
                        self.calibrationState = .notCalibrated
                    }else {
                        self.postureWarning = "Omuzlar algılanmıyor"
                    }
                    self.detectedPoints = pointsToPublish
                }
                return
            }
            
            let shoulderMidPointY = (leftShoulderPoint.y + rightShoulderPoint.y) / 2
            let verticalDifference = shoulderMidPointY - neckPoint.y
            
            let slouchRatio = verticalDifference / shoulderWidth
            
            let shoulderMidPointX = (leftShoulderPoint.x + rightShoulderPoint.x) / 2
            
            let horizontalDifference = neckPoint.x - shoulderMidPointX
            
            let techNeckRatio = horizontalDifference / shoulderWidth
            
            let verticalShoulderDifference = abs(leftShoulderPoint.y - rightShoulderPoint.y)
            let tiltRatio = verticalShoulderDifference / shoulderWidth
            
            if self.calibrationState == .calibrating {
                
                DispatchQueue.main.async {
                    self.slouchBaseline = slouchRatio
                    self.techNeckBaseline = abs(techNeckRatio)
                    self.tiltBaseline = tiltRatio
                    
                    
                    self.calibrationState = .calibrated(Date())
                    self.postureWarning = "Kalibrasyon Tamamlandı."
                    self.detectedPoints = pointsToPublish
                    
                    self.alertState = .neutral
                }
                return
            }
            
            guard case .calibrated = self.calibrationState else {
                DispatchQueue.main.async {
                    self.postureWarning = "Lütfen Kalibre Et' düğmesine basarak başlayınız"
                    self.detectedPoints = pointsToPublish
                }
                return
            }
            
            var warningMessage = "Duruşunuz iyi görünüyor"
            
            let slouchThreshold = self.slouchBaseline + self.slouchTolerance
            let techNeckThreshold = self.techNeckBaseline + self.techNeckToTolerance
            let tiltThreshold = self.tiltBaseline + self.tiltTolerance
            
            var warnings: [String] = []
            
            if slouchRatio > slouchThreshold {
                warnings.append("Kambur Durma!")
            }
            
            if abs(techNeckRatio) > techNeckThreshold{
                warnings.append("Başın Önde!")
            }
            
            if tiltRatio > tiltThreshold {
                warnings.append("Yamuk Duruyorsun.")
            }
            
            if !warnings.isEmpty {
                warningMessage = "Dikkat " + warnings.joined(separator: ", ")
            }
            
            let debugInfo = String(format: "\nKamburluk: %.2f (İdeal: %.2f, Eşik: %.2f) \nBaş Öne: %.2f (İdeal: %.2f, Eşik: %.2f) \nYatıklık: %.2f (İdeal: %.2f, Eşik: %.2f)",slouchRatio, self.slouchBaseline, slouchThreshold,
                                               abs(techNeckRatio), self.techNeckBaseline, techNeckThreshold,
                                               tiltRatio, self.tiltBaseline, tiltThreshold)
            
            DispatchQueue.main.async {
                
                let currentWarningState: PostureAlertState = warningMessage.contains("DİKKAT") ? .alertTriggered : .neutral
                
                if currentWarningState == .alertTriggered && self.alertState == .neutral {
                    self.triggerHapticFeedback()
                }
                
                self.alertState = currentWarningState
                
                self.detectedPoints = pointsToPublish
                self.postureWarning = warningMessage + debugInfo
            }
            
        } catch {
            
            DispatchQueue.main.async {
                self.postureWarning = "Analiz için eklemler algılanmıyor."
                self.detectedPoints = [:]
            }
            
        }
        
    }
    
    private func resetAnalysisState(message: String) {
        DispatchQueue.main.async {
            self.detectedPoints = [:]
            self.postureWarning = message
            self.calibrationState = .notCalibrated
            self.alertState = .neutral
        }
    }
    
    public func calibrate(){
        
        resetAnalysisState(message: "Kalibre Ediliyor.. \nLütfen 3 saniye dik durun.")
        
        DispatchQueue.main.async {
            self.calibrationState = .calibrating
        }
        
        
    }
    
    public func toggleAnalysis(){
        self.isAnalysisActive.toggle()
        
        if !self.isAnalysisActive {
            resetAnalysisState(message: "Analiz Durduruldu. \nBaşlamak için menüyü (⚙️) açın.")
        } else {
            DispatchQueue.main.async {
                self.hapticGenerator?.prepare()
            }
        }
    }
    
    public func switchCamera() {
        let newPosition: AVCaptureDevice.Position = (self.currentCameraPosition == .front) ? .back : .front
        
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self = self else { return }
            
            if self.session.isRunning {
                self.session.stopRunning()
            }
            
            self.session.beginConfiguration()
            
            guard let currentInput = self.session.inputs.first(where: { $0 is AVCaptureDeviceInput }) as? AVCaptureDeviceInput else {
                print("Hata: Mevcut kamera girişi bulunamadı.")
                self.session.commitConfiguration()
                self.session.startRunning()
                return
            }
            self.session.removeInput(currentInput)
            
            var success = false
            do {
                guard let newVideoDevice = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: newPosition) else {
                    throw NSError(domain: "CameraService", code: 404, userInfo: [NSLocalizedDescriptionKey: "Yeni kamera cihazı bulunamadı."])
                }
                
                let newVideoInput = try AVCaptureDeviceInput(device: newVideoDevice)
                
                if self.session.canAddInput(newVideoInput) {
                    self.session.addInput(newVideoInput)
                    success = true
                } else {
                    print("Hata: Yeni kamera girişi eklenemedi.")
                    self.session.addInput(currentInput)
                }
            } catch {
                print("Hata: Kamera değiştirilemedi: \(error.localizedDescription)")
                self.session.addInput(currentInput)
            }
            
            self.session.commitConfiguration()
            
            self.session.startRunning()
            
            if success {
                DispatchQueue.main.async {
                    self.currentCameraPosition = newPosition
                    if self.isAnalysisActive {
                        self.resetAnalysisState(message: "Kamera Değişti.\nYeniden Kalibre Edin.")
                    }
                }
            }
        }
    }
    
    private func triggerHapticFeedback(){
        
        guard self.isHapticFeedbackEnabled else { return }
        
        DispatchQueue.main.async {
            self.hapticGenerator?.notificationOccurred(.warning)
            self.hapticGenerator?.prepare()
        }
        
    }
        
}

