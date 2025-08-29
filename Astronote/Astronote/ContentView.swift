//
//  ContentView.swift
//  Astronote
//
//  Created by Deivson Pereira da Silva on 29/08/25.
//

import SwiftUI
import AudioKit
import AudioKitEX
import AudioKitUI
import AudioToolbox
import SoundpipeAudioKit

struct TunerData {
    var pitch: Float = 0.0
    var amplitude: Float = 0.0
    var noteNameWithSharps = "-"
    var noteNameWithFlats = "-"
}

class TunerConductor: ObservableObject, HasAudioEngine {
    @Published var data = TunerData()
    
    let engine = AudioEngine()
    let initialDevice: Device
    
    let mic: AudioEngine.InputNode
    let tappableNodeA: Fader
    let tappableNodeB: Fader
    let tappableNodeC: Fader
    let silence: Fader
    
    var tracker: PitchTap!
    
    let noteFrequencies = [16.35, 17.32, 18.35, 19.45, 20.6, 21.83, 23.12, 24.5, 25.96, 27.5, 29.14, 30.87]
    let noteNamesWithSharps = ["C", "C♯", "D", "D♯", "E", "F", "F♯", "G", "G♯", "A", "A♯", "B"]
    let noteNamesWithFlats = ["C", "D♭", "D", "E♭", "E", "F", "G♭", "G", "A♭", "A", "B♭", "B"]
    
    init() {
        guard let input = engine.input else { fatalError("No input node") }
        guard let device = engine.inputDevice else { fatalError("No input device") }
        
        initialDevice = device
        mic = input
        tappableNodeA = Fader(mic)
        tappableNodeB = Fader(tappableNodeA)
        tappableNodeC = Fader(tappableNodeB)
        silence = Fader(tappableNodeC, gain: 0)
        engine.output = silence
        
        tracker = PitchTap(mic) { pitch, amp in
            DispatchQueue.main.async {
                self.update(pitch[0], amp[0])
            }
        }
        
        do {
            try engine.start()
            tracker.start()
        } catch {
            print("AudioKit engine start failed:", error)
        }
    }
    
    func update(_ pitch: AUValue, _ amp: AUValue) {
        // Ignora ruídos muito baixos
        guard amp > 0.1 else { return }
        
        data.pitch = pitch
        data.amplitude = amp
        
        // Converte as frequências das notas para Float apenas uma vez
        let noteFreqs: [Float] = noteFrequencies.map { Float($0) }
        
        // Normaliza a frequência dentro do alcance das notas
        var frequency = pitch
        while frequency > noteFreqs.last! { frequency /= 2.0 }
        while frequency < noteFreqs.first! { frequency *= 2.0 }
        
        // Encontra a nota mais próxima
        var minDistance: Float = 10000
        var index = 0
        for i in 0..<noteFreqs.count {
            let distance = abs(noteFreqs[i] - frequency)
            if distance < minDistance {
                minDistance = distance
                index = i
            }
        }
        
        // Calcula a oitava
        let octave = Int(log2f(pitch / frequency))
        
        // Atualiza os nomes das notas
        data.noteNameWithSharps = "\(noteNamesWithSharps[index])\(octave)"
        data.noteNameWithFlats = "\(noteNamesWithFlats[index])\(octave)"
    }
}
struct ContentView: View {
    @StateObject var conductor = TunerConductor()
    
    // Range vertical do astronauta
    let minY: CGFloat = 200
    let maxY: CGFloat = -200
    
    // Estados de rotação contínua dos planetas
    @State private var spinA = false
    @State private var spinB = false
    @State private var spinC = false
    
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            
            VStack {
                ZStack {
                    // Lua central
                    Image("moon")
                        .resizable()
                        .frame(width: 60, height: 60)
                    
                    // Arcos (órbitas)
                    Circle().stroke(Color.white.opacity(0.6), lineWidth: 1).frame(width: 140, height: 140)
                    Circle().stroke(Color.white.opacity(0.6), lineWidth: 1).frame(width: 240, height: 240)
                    Circle().stroke(Color.white.opacity(0.6), lineWidth: 1).frame(width: 340, height: 340)
                    
                    // Planetas girando continuamente
                    Image("mercurio")
                        .resizable()
                        .frame(width: 30, height: 30)
                        .offset(x: 0, y: -70)
                        .rotationEffect(.degrees(spinA ? 360 : 0))
                        .animation(Animation.linear(duration: 6).repeatForever(autoreverses: false), value: spinA)
                    
                    Image("mercurio")
                        .resizable()
                        .frame(width: 30, height: 30)
                        .offset(x: 0, y: -120)
                        .rotationEffect(.degrees(spinB ? 360 : 0))
                        .animation(Animation.linear(duration: 7).repeatForever(autoreverses: false), value: spinB)
                    
                    Image("mercurio")
                        .resizable()
                        .frame(width: 30, height: 30)
                        .offset(x: 0, y: -170)
                        .rotationEffect(.degrees(spinC ? 360 : 0))
                        .animation(Animation.linear(duration: 8).repeatForever(autoreverses: false), value: spinC)
                }
                .padding(.bottom, 10)
                .onAppear {
                    spinA = true
                    spinB = true
                    spinC = true
                }
                
                // Astronauta
                Image("astroflag")
                    .resizable()
                    .frame(width: 80, height: 60)
                    .offset(y: mapPitchToOffset(pitch: conductor.data.pitch))
                    .animation(.easeOut(duration: 0.2), value: conductor.data.pitch)
                
//                // Botão opcional
//                Button(action: {}) {
//                    Circle()
//                        .frame(width: 80, height: 60)
//                        .foregroundStyle(Color.red)
//                }
//                .padding(.top, 62)
            }
        }
    }
    
    // Converte pitch em posição vertical do astronauta
    func mapPitchToOffset(pitch: AUValue) -> CGFloat {
        guard pitch > 0 else { return 0 }
        
        // Notas de referência: C4 (261Hz) até C6 (1046Hz)
        let minFreq: AUValue = 261
        let maxFreq: AUValue = 1046
        
        // Garante que o pitch fique dentro do intervalo esperado
        let clampedPitch = min(max(pitch, minFreq), maxFreq)
        
        // Normaliza o pitch entre 0 e 1
        let normalized = (clampedPitch - minFreq) / (maxFreq - minFreq)
        
        // Calcula offset vertical: minY = mais baixo, maxY = mais alto
        let offset = minY + (maxY - minY) * CGFloat(normalized)
        
        return offset
    }
}

#Preview {
    ContentView()
}
