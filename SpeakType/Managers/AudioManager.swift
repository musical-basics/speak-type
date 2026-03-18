//
//  AudioManager.swift
//  SpeakType
//
//  Created by Lionel Yu on 3/18/26.
//

import AVFoundation

final class AudioManager {
    
    // MARK: - Properties
    
    private let audioEngine = AVAudioEngine()
    private var audioConverter: AVAudioConverter?
    
    /// Thread-safe audio buffer collection
    private let bufferLock = NSLock()
    private var audioFrames: [Float] = []
    
    /// Target format: 16 kHz, mono, 32-bit Float PCM (WhisperKit requirement)
    private let targetSampleRate: Double = 16000.0
    private lazy var targetFormat: AVAudioFormat = {
        AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: targetSampleRate,
            channels: 1,
            interleaved: false
        )!
    }()
    
    /// Noise floor threshold (RMS below this = silence)
    private let silenceThreshold: Float = 0.005
    
    // MARK: - Recording
    
    /// Start recording from the microphone. Installs a tap that converts to 16kHz mono float.
    func startRecording() throws {
        // Clear any previous buffer
        bufferLock.lock()
        audioFrames.removeAll()
        bufferLock.unlock()
        
        let inputNode = audioEngine.inputNode
        let inputFormat = inputNode.outputFormat(forBus: 0)
        
        guard inputFormat.sampleRate > 0 else {
            throw AudioManagerError.noMicrophoneInput
        }
        
        // Create converter from mic format -> 16kHz mono float
        guard let converter = AVAudioConverter(from: inputFormat, to: targetFormat) else {
            throw AudioManagerError.converterCreationFailed
        }
        self.audioConverter = converter
        
        // Calculate the buffer size ratio for conversion
        let ratio = targetSampleRate / inputFormat.sampleRate
        
        // Install tap on input node
        inputNode.installTap(onBus: 0, bufferSize: 4096, format: inputFormat) { [weak self] buffer, _ in
            guard let self = self, let converter = self.audioConverter else { return }
            
            let frameCount = AVAudioFrameCount(Double(buffer.frameLength) * ratio)
            guard frameCount > 0 else { return }
            
            guard let convertedBuffer = AVAudioPCMBuffer(
                pcmFormat: self.targetFormat,
                frameCapacity: frameCount
            ) else { return }
            
            var error: NSError?
            let status = converter.convert(to: convertedBuffer, error: &error) { inNumPackets, outStatus in
                outStatus.pointee = .haveData
                return buffer
            }
            
            guard status != .error, error == nil else {
                print("[AudioManager] Conversion error: \(error?.localizedDescription ?? "unknown")")
                return
            }
            
            // Append converted frames to our buffer
            if let channelData = convertedBuffer.floatChannelData?[0] {
                let frames = Array(UnsafeBufferPointer(start: channelData, count: Int(convertedBuffer.frameLength)))
                self.bufferLock.lock()
                self.audioFrames.append(contentsOf: frames)
                self.bufferLock.unlock()
            }
        }
        
        audioEngine.prepare()
        try audioEngine.start()
        print("[AudioManager] Recording started (input: \(inputFormat.sampleRate)Hz → \(targetSampleRate)Hz)")
    }
    
    /// Stop recording, remove the tap, and return the audio frames.
    /// Returns nil if the audio is pure silence (below noise floor).
    func stopRecording() -> [Float]? {
        // Remove tap and stop engine
        audioEngine.inputNode.removeTap(onBus: 0)
        audioEngine.stop()
        audioConverter = nil
        
        // Grab the buffer
        bufferLock.lock()
        let frames = audioFrames
        audioFrames.removeAll()
        bufferLock.unlock()
        
        guard !frames.isEmpty else {
            print("[AudioManager] No audio frames captured")
            return nil
        }
        
        // Calculate RMS to detect silence
        let rms = calculateRMS(frames)
        print("[AudioManager] Captured \(frames.count) frames, RMS: \(rms)")
        
        if rms < silenceThreshold {
            print("[AudioManager] Audio below silence threshold (\(silenceThreshold)), discarding to prevent hallucinations")
            return nil
        }
        
        return frames
    }
    
    // MARK: - Helpers
    
    private func calculateRMS(_ buffer: [Float]) -> Float {
        guard !buffer.isEmpty else { return 0 }
        let sumOfSquares = buffer.reduce(Float(0)) { $0 + $1 * $1 }
        return sqrt(sumOfSquares / Float(buffer.count))
    }
}

// MARK: - Errors

enum AudioManagerError: LocalizedError {
    case noMicrophoneInput
    case converterCreationFailed
    
    var errorDescription: String? {
        switch self {
        case .noMicrophoneInput:
            return "No microphone input detected. Please check your audio settings."
        case .converterCreationFailed:
            return "Failed to create audio format converter."
        }
    }
}
