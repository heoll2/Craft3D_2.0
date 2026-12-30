import SwiftUI
import SceneKit
import AudioToolbox
import AVFoundation

enum ToolOrItem: String, CaseIterable, Identifiable {
    case grass, dirt, stone, oakLog, oakPlanks, sand, packedIce, brittleIce, tnt
    case diamondSword, diamondPickaxe, cookedBeef
    
    var id: String { rawValue }
    
    var title: String {
        switch self {
        case .grass: return "Дёрн"
        case .dirt: return "Земля"
        case .stone: return "Камень"
        case .oakLog: return "Бревно"
        case .oakPlanks: return "Доски"
        case .sand: return "Песок"
        case .packedIce: return "Плотный лёд"
        case .brittleIce: return "Хрупкий лёд"
        case .tnt: return "TNT"
        case .diamondSword: return "Алм. меч"
        case .diamondPickaxe: return "Алм. кирка"
        case .cookedBeef: return "Стейк"
        }
    }
    
    var blockID: BlockID? {
        switch self {
        case .grass: return .grass
        case .dirt: return .dirt
        case .stone: return .stone
        case .oakLog: return .oakLog
        case .oakPlanks: return .oakPlanks
        case .sand: return .sand
        case .packedIce: return .packedIce
        case .brittleIce: return .brittleIce
        case .tnt: return .tnt
        default: return nil
        }
    }
    
    var icon: String {
        switch self {
        case .grass: return "leaf.fill"
        case .dirt: return "square.fill"
        case .stone: return "cube.fill"
        case .oakLog: return "cylinder.fill"
        case .oakPlanks: return "rectangle.split.3x1.fill"
        case .sand: return "circle.grid.3x3.fill"
        case .packedIce: return "snowflake"
        case .brittleIce: return "sparkles"
        case .tnt: return "flame.fill"
        case .diamondSword: return "bolt.fill"
        case .diamondPickaxe: return "hammer.fill"
        case .cookedBeef: return "fork.knife"
        }
    }
    
    var swatchColor: Color {
        switch self {
        case .grass: return .green
        case .dirt: return .brown
        case .stone: return .gray
        case .oakLog: return Color(red: 0.4, green: 0.28, blue: 0.15)
        case .oakPlanks: return Color(red: 0.72, green: 0.56, blue: 0.32)
        case .sand: return .yellow
        case .packedIce: return .cyan
        case .brittleIce: return Color(red: 0.75, green: 0.92, blue: 1.0)
        case .tnt: return .red
        case .diamondSword: return .cyan
        case .diamondPickaxe: return .teal
        case .cookedBeef: return .orange
        }
    }
}

class BedrockWorldController: ObservableObject {
    let scene = SCNScene()
    let cameraNode = SCNNode()
    let handNode = SCNNode()
    let worldMeshNode = SCNNode()
    let sunNode = SCNNode()
    let cloudsNode = SCNNode()
    
    @Published var hotbar: [ToolOrItem] = [
        .diamondSword, .diamondPickaxe, .grass, .oakPlanks, .stone, .packedIce, .brittleIce, .tnt, .cookedBeef
    ]
    @Published var selectedSlot: Int = 0
    @Published var counts: [ToolOrItem: Int] = [
        .diamondSword: 1, .diamondPickaxe: 1,
        .grass: 32, .oakPlanks: 32, .stone: 32,
        .packedIce: 16, .brittleIce: 16, .tnt: 8, .cookedBeef: 8
    ]
    
    @Published var isCreative: Bool = false
    @Published var isNight: Bool = false
    @Published var isPaused: Bool = false
    @Published var isInventoryOpen: Bool = false
    
    @Published var health: Int = 20
    @Published var hunger: Int = 20
    @Published var xpLevel: Int = 5
    @Published var fps: Int = 60
    @Published var toastText: String = ""
    
    var selectedItem: ToolOrItem { hotbar[selectedSlot] }
    
    private var blocks: [BlockCoord: BlockID] = [:]
    private var mobs: [(id: UUID, name: String, node: SCNNode, hp: Int)] = []
    private var musicPlayer: AVAudioPlayer?
    
    private var playerPos = SCNVector3(0, 4.5, 8)
    private var yaw: Float = 0
    private var pitch: Float = -0.15
    private var velocityY: Float = 0
    private var isGrounded = false
    
    var moveForward: Float = 0
    var moveRight: Float = 0
    
    private var timer: Timer?
    private var lastTime: CFTimeInterval = CACurrentMediaTime()
    private var frames = 0
    private var hungerTick = 0
    
    init() {
        _ = ExternalResourceManager.shared
        setupScene()
        generateTerrain()
        rebuildWorldMesh()
        spawnMobs()
        updateHandVisual()
        playMusicFromDocuments()
        startLoop()
    }
    
    func playMusicFromDocuments() {
        let folder = ExternalResourceManager.shared.soundsURL
        if let files = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil),
           let mp3 = files.first(where: { $0.pathExtension.lowercased() == "mp3" || $0.pathExtension.lowercased() == "m4a" }) {
            musicPlayer = try? AVAudioPlayer(contentsOf: mp3)
            musicPlayer?.numberOfLoops = -1
            musicPlayer?.volume = 0.5
            musicPlayer?.play()
        }
    }
    
    func reloadExternalTextures() {
        TextureAtlasBuilder.shared.rebuildAtlas()
        rebuildWorldMesh()
        updateHandVisual()
        playMusicFromDocuments()
        showToast("Внешние текстуры и музыка обновлены!")
    }
    
    func setupScene() {
        updateSkyColor()
        
        cameraNode.camera = SCNCamera()
        cameraNode.camera?.fieldOfView = 70
        cameraNode.camera?.zNear = 0.08
        cameraNode.camera?.zFar = 110
        cameraNode.position = playerPos
        scene.rootNode.addChildNode(cameraNode)
        
        handNode.position = SCNVector3(0.42, -0.36, -0.65)
        handNode.eulerAngles = SCNVector3(0.1, -0.3, 0.05)
        cameraNode.addChildNode(handNode)
        
        sunNode.light = SCNLight()
        sunNode.light?.type = .directional
        sunNode.light?.intensity = 1150
        sunNode.eulerAngles = SCNVector3(-Float.pi / 3, Float.pi / 4, 0)
        scene.rootNode.addChildNode(sunNode)
        
        let ambient = SCNNode()
        ambient.light = SCNLight()
        ambient.light?.type = .ambient
        ambient.light?.intensity = 450
        scene.rootNode.addChildNode(ambient)
        
        scene.rootNode.addChildNode(worldMeshNode)
        buildBlockyClouds()
    }
    
    func buildBlockyClouds() {
        cloudsNode.childNodes.forEach { $0.removeFromParentNode() }
        for i in 0..<14 {
            let cloud = SCNBox(width: CGFloat.random(in: 4...9), height: 0.6, length: CGFloat.random(in: 3...7), chamferRadius: 0)
            cloud.firstMaterial?.diffuse.contents = UIColor.white.withAlphaComponent(0.85)
            cloud.firstMaterial?.emission.contents = UIColor.white.withAlphaComponent(0.25)
            let node = SCNNode(geometry: cloud)
            node.position = SCNVector3(Float.random(in: -25...25), 18, Float(-25 + i * 4))
            cloudsNode.addChildNode(node)
        }
        scene.rootNode.addChildNode(cloudsNode)
    }
    
    func updateHandVisual() {
        handNode.childNodes.forEach { $0.removeFromParentNode() }
        if let blockID = selectedItem.blockID {
            let box = SCNBox(width: 0.24, height: 0.24, length: 0.24, chamferRadius: 0)
            let tile = TextureAtlasBuilder.shared.tileFor(block: blockID, face: 2)
            let uv = TextureAtlasBuilder.shared.uvRect(for: tile)
            let mat = SCNMaterial()
            mat.diffuse.contents = TextureAtlasBuilder.shared.atlasImage
            mat.diffuse.magnificationFilter = .nearest
            mat.diffuse.contentsTransform = SCNMatrix4MakeScale(uv.u1 - uv.u0, uv.v1 - uv.v0, 1)
            mat.diffuse.contentsTransform.m41 = uv.u0
            mat.diffuse.contentsTransform.m42 = uv.v0
            box.materials = [mat]
            handNode.addChildNode(SCNNode(geometry: box))
        } else {
            let arm = SCNBox(width: 0.11, height: 0.11, length: 0.42, chamferRadius: 0)
            arm.firstMaterial?.diffuse.contents = UIColor(selectedItem.swatchColor)
            handNode.addChildNode(SCNNode(geometry: arm))
        }
    }
    
    func swingHand() {
        let swing = SCNAction.sequence([
            SCNAction.rotateBy(x: -0.65, y: 0.2, z: 0, duration: 0.08),
            SCNAction.rotateBy(x: 0.65, y: -0.2, z: 0, duration: 0.1)
        ])
        handNode.runAction(swing)
    }
    
    func generateTerrain() {
        blocks.removeAll()
        
        for x in -14...14 {
            for z in -14...14 {
                blocks[BlockCoord(x: x, y: -4, z: z)] = .bedrock
                
                if x >= -2 && x <= 0 {
                    blocks[BlockCoord(x: x, y: -3, z: z)] = .stone
                    blocks[BlockCoord(x: x, y: -2, z: z)] = .sand
                    blocks[BlockCoord(x: x, y: -1, z: z)] = .water
                    blocks[BlockCoord(x: x, y: 0, z: z)] = .water
                    continue
                }
                
                if x == -3 || x == 1 {
                    blocks[BlockCoord(x: x, y: -3, z: z)] = .stone
                    blocks[BlockCoord(x: x, y: -2, z: z)] = .dirt
                    blocks[BlockCoord(x: x, y: -1, z: z)] = .sand
                    blocks[BlockCoord(x: x, y: 0, z: z)] = .sand
                    continue
                }
                
                let isIceBiome = x >= 4
                let hill = Int(sin(Float(x) * 0.35) * 1.5 + cos(Float(z) * 0.35) * 1.5)
                
                for y in -3...hill {
                    if y <= -2 {
                        blocks[BlockCoord(x: x, y: y, z: z)] = ((x + z) % 7 == 0) ? .diamondOre : .stone
                    } else if y < hill {
                        blocks[BlockCoord(x: x, y: y, z: z)] = isIceBiome ? .packedIce : .dirt
                    } else {
                        blocks[BlockCoord(x: x, y: y, z: z)] = isIceBiome ? .brittleIce : .grass
                    }
                }
            }
        }
        
        let treeSpots = [(-7, -5), (-10, 4), (-6, 7)]
