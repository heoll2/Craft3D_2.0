import SwiftUI
import SceneKit

struct BedrockSceneRepresentable: UIViewRepresentable {
    @ObservedObject var controller: BedrockWorldController
    
    func makeUIView(context: Context) -> SCNView {
        let view = SCNView()
        view.scene = controller.scene
        view.pointOfView = controller.cameraNode
        view.antialiasingMode = .none
        view.preferredFramesPerSecond = 60
        return view
    }
    
    func updateUIView(_ uiView: SCNView, context: Context) {}
}

struct ContentView: View {
    @StateObject private var game = BedrockWorldController()
    @State private var lastDrag: CGPoint? = nil
    
    var body: some View {
        ZStack {
            BedrockSceneRepresentable(controller: game)
                .ignoresSafeArea()
                .gesture(
                    DragGesture()
                        .onChanged { val in
                            guard !game.isPaused, !game.isInventoryOpen else { return }
                            if let last = lastDrag {
                                game.rotateCamera(
                                    dx: Float(val.location.x - last.x),
                                    dy: Float(val.location.y - last.y)
                                )
                            }
                            lastDrag = val.location
                        }
                        .onEnded { _ in lastDrag = nil }
                )
            
            BedrockHUDOverlay(game: game)
        }
    }
}
