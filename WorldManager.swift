import SwiftUI
import SceneKit
import AudioToolbox
import AVFoundation
import Darwin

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
        for (tx, tz) in treeSpots {
            let surface = highestSolidY(x: tx, z: tz)
            if surface >= -3 {
                for y in 1...4 {
                    blocks[BlockCoord(x: tx, y: surface + y, z: tz)] = .oakLog
                }
                for dx in -2...2 {
                    for dy in 3...5 {
                        for dz in -2...2 {
                            if abs(dx) + abs(dz) < 4 {
                                let coord = BlockCoord(x: tx + dx, y: surface + dy, z: tz + dz)
                                if blocks[coord] == nil {
                                    blocks[coord] = .leaves
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    private func highestSolidY(x: Int, z: Int) -> Int {
        var highest = -5
        for (coord, block) in blocks where coord.x == x && coord.z == z {
            if block.isSolid && coord.y > highest {
                highest = coord.y
            }
        }
        return highest
    }

    func rebuildWorldMesh() {
        worldMeshNode.childNodes.forEach { $0.removeFromParentNode() }

        let faceDefinitions: [(normal: SCNVector3, corners: [SCNVector3], faceIndex: Int)] = [
            (SCNVector3(0, 1, 0), [
                SCNVector3(-0.5, 0.5, -0.5), SCNVector3(-0.5, 0.5, 0.5),
                SCNVector3(0.5, 0.5, 0.5), SCNVector3(0.5, 0.5, -0.5)
            ], 0),
            (SCNVector3(0, -1, 0), [
                SCNVector3(-0.5, -0.5, 0.5), SCNVector3(-0.5, -0.5, -0.5),
                SCNVector3(0.5, -0.5, -0.5), SCNVector3(0.5, -0.5, 0.5)
            ], 1),
            (SCNVector3(0, 0, 1), [
                SCNVector3(-0.5, -0.5, 0.5), SCNVector3(0.5, -0.5, 0.5),
                SCNVector3(0.5, 0.5, 0.5), SCNVector3(-0.5, 0.5, 0.5)
            ], 2),
            (SCNVector3(0, 0, -1), [
                SCNVector3(0.5, -0.5, -0.5), SCNVector3(-0.5, -0.5, -0.5),
                SCNVector3(-0.5, 0.5, -0.5), SCNVector3(0.5, 0.5, -0.5)
            ], 2),
            (SCNVector3(1, 0, 0), [
                SCNVector3(0.5, -0.5, 0.5), SCNVector3(0.5, -0.5, -0.5),
                SCNVector3(0.5, 0.5, -0.5), SCNVector3(0.5, 0.5, 0.5)
            ], 2),
            (SCNVector3(-1, 0, 0), [
                SCNVector3(-0.5, -0.5, -0.5), SCNVector3(-0.5, -0.5, 0.5),
                SCNVector3(-0.5, 0.5, 0.5), SCNVector3(-0.5, 0.5, -0.5)
            ], 2)
        ]

        for block in BlockID.allCases where block != .air {
            var vertices: [SCNVector3] = []
            var normals: [SCNVector3] = []
            var texcoords: [Float] = []
            var indices: [UInt32] = []

            for (coord, coordBlock) in blocks where coordBlock == block {
                for face in faceDefinitions {
                    let neighbor = BlockCoord(
                        x: coord.x + Int(face.normal.x),
                        y: coord.y + Int(face.normal.y),
                        z: coord.z + Int(face.normal.z)
                    )
                    if let neighborBlock = blocks[neighbor], !neighborBlock.isTransparent {
                        continue
                    }

                    let base = UInt32(vertices.count)
                    for corner in face.corners {
                        vertices.append(SCNVector3(
                            corner.x + Float(coord.x),
                            corner.y + Float(coord.y),
                            corner.z + Float(coord.z)
                        ))
                        normals.append(face.normal)
                    }
                    let tile = TextureAtlasBuilder.shared.tileFor(block: block, face: face.faceIndex)
                    let uv = TextureAtlasBuilder.shared.uvRect(for: tile)
                    texcoords.append(contentsOf: [
                        uv.u0, uv.v0,
                        uv.u1, uv.v0,
                        uv.u1, uv.v1,
                        uv.u0, uv.v1
                    ])
                    indices.append(contentsOf: [base, base + 1, base + 2, base, base + 2, base + 3])
                }
            }

            guard !vertices.isEmpty else { continue }
            let vertexData = vertices.withUnsafeBytes {
                Data(bytes: $0.baseAddress!, count: $0.count)
            }
            let normalData = normals.withUnsafeBytes {
                Data(bytes: $0.baseAddress!, count: $0.count)
            }
            let texData = texcoords.withUnsafeBytes {
                Data(bytes: $0.baseAddress!, count: $0.count)
            }
            let indexData = indices.withUnsafeBytes {
                Data(bytes: $0.baseAddress!, count: $0.count)
            }

            let vertexSource = SCNGeometrySource(
                data: vertexData,
                semantic: .vertex,
                vectorCount: vertices.count,
                usesFloatComponents: true,
                componentsPerVector: 3,
                bytesPerComponent: MemoryLayout<Float>.size,
                dataOffset: 0,
                dataStride: MemoryLayout<SCNVector3>.stride
            )
            let normalSource = SCNGeometrySource(
                data: normalData,
                semantic: .normal,
                vectorCount: normals.count,
                usesFloatComponents: true,
                componentsPerVector: 3,
                bytesPerComponent: MemoryLayout<Float>.size,
                dataOffset: 0,
                dataStride: MemoryLayout<SCNVector3>.stride
            )
            let texSource = SCNGeometrySource(
                data: texData,
                semantic: .texcoord,
                vectorCount: texcoords.count / 2,
                usesFloatComponents: true,
                componentsPerVector: 2,
                bytesPerComponent: MemoryLayout<Float>.size,
                dataOffset: 0,
                dataStride: MemoryLayout<Float>.size * 2
            )
            let element = SCNGeometryElement(
                data: indexData,
                primitiveType: .triangles,
                primitiveCount: indices.count / 3,
                bytesPerIndex: MemoryLayout<UInt32>.size
            )
            let geometry = SCNGeometry(sources: [vertexSource, normalSource, texSource], elements: [element])
            let material = SCNMaterial()
            material.diffuse.contents = TextureAtlasBuilder.shared.atlasImage
            material.diffuse.magnificationFilter = .nearest
            material.diffuse.minificationFilter = .nearest
            material.isDoubleSided = block == .water || block == .leaves
            material.transparency = block == .water ? 0.72 : (block == .leaves ? 0.92 : 1)
            geometry.materials = [material]
            worldMeshNode.addChildNode(SCNNode(geometry: geometry))
        }
    }

    func spawnMobs() {
        mobs.removeAll()
        let mobNames = ["Свинья", "Корова", "Овца"]
        for (index, name) in mobNames.enumerated() {
            let mob = SCNNode(geometry: SCNBox(width: 0.8, height: 0.8, length: 0.8, chamferRadius: 0.05))
            mob.geometry?.firstMaterial?.diffuse.contents =
                [UIColor.systemPink, UIColor.brown, UIColor.white][index]
            let surface = highestSolidY(x: -8 + index * 5, z: 7)
            mob.position = SCNVector3(Float(-8 + index * 5), Float(surface + 1), 7)
            scene.rootNode.addChildNode(mob)
            mobs.append((UUID(), name, mob, 10))
        }
    }

    func startLoop() {
        timer = Timer.scheduledTimer(withTimeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
            self?.update()
        }
    }

    private func update() {
        let now = CACurrentMediaTime()
        let dt = Float(min(now - lastTime, 0.05))
        lastTime = now
        frames += 1

        if frames % 60 == 0 {
            fps = max(1, Int(round(60.0 / max(1.0, now - (lastTime - 1.0)))))
            if !isCreative {
                hungerTick += 1
                if hungerTick >= 120 {
                    hungerTick = 0
                    hunger = max(0, hunger - 1)
                }
            }
        }

        if isPaused || isInventoryOpen { return }

        let forward = -Float(moveForward)
        let right = Float(moveRight)
        let sinYaw = sin(yaw)
        let cosYaw = cos(yaw)
        let dx = (sinYaw * forward + cosYaw * right) * dt * 4.5
        let dz = (cosYaw * forward - sinYaw * right) * dt * 4.5
        movePlayer(dx: dx, dz: dz)

        velocityY -= 14.0 * dt
        playerPos.y += velocityY * dt
        resolveVerticalCollision()
        cameraNode.position = playerPos
        updateCameraRotation()

        cloudsNode.position.x += dt * 0.35
        if cloudsNode.position.x > 25 { cloudsNode.position.x = -25 }
    }

    private func movePlayer(dx: Float, dz: Float) {
        let candidate = SCNVector3(playerPos.x + dx, playerPos.y, playerPos.z + dz)
        if !collides(at: candidate) {
            playerPos = candidate
        } else {
            let xCandidate = SCNVector3(playerPos.x + dx, playerPos.y, playerPos.z)
            if !collides(at: xCandidate) { playerPos.x = xCandidate.x }
            let zCandidate = SCNVector3(playerPos.x, playerPos.y, playerPos.z + dz)
            if !collides(at: zCandidate) { playerPos.z = zCandidate.z }
        }
    }

    private func collides(at position: SCNVector3) -> Bool {
        let foot = position.y - 1.5
        let head = position.y + 0.25
        for x in Int(floor(position.x - 0.25))...Int(floor(position.x + 0.25)) {
            for z in Int(floor(position.z - 0.25))...Int(floor(position.z + 0.25)) {
                for y in Int(floor(foot))...Int(floor(head)) {
                    if let block = blocks[BlockCoord(x: x, y: y, z: z)], block.isSolid {
                        return true
                    }
                }
            }
        }
        return false
    }

    private func resolveVerticalCollision() {
        let footY = Int(floor(playerPos.y - 1.5))
        var groundY: Float = -100
        for x in Int(floor(playerPos.x - 0.25))...Int(floor(playerPos.x + 0.25)) {
            for z in Int(floor(playerPos.z - 0.25))...Int(floor(playerPos.z + 0.25)) {
                if let block = blocks[BlockCoord(x: x, y: footY, z: z)], block.isSolid {
                    groundY = Float(footY + 1) + 1.5
                }
            }
        }
        if playerPos.y <= groundY && velocityY <= 0 {
            playerPos.y = groundY
            velocityY = 0
            isGrounded = true
        } else {
            isGrounded = false
        }
    }

    func jump() {
        guard !isPaused, !isInventoryOpen, isGrounded else { return }
        velocityY = 7
        isGrounded = false
    }

    func rotateCamera(dx: Float, dy: Float) {
        yaw += dx * 0.006
        pitch = max(-1.25, min(1.25, pitch - dy * 0.006))
        updateCameraRotation()
    }

    private func updateCameraRotation() {
        cameraNode.eulerAngles = SCNVector3(pitch, yaw, 0)
    }

    private func rayTarget(maxDistance: Float = 5) -> (coord: BlockCoord, adjacent: BlockCoord)? {
        let direction = cameraNode.worldFront
        var previous = cameraNode.worldPosition
        for step in 1...Int(maxDistance * 4) {
            let distance = Float(step) / 4.0
            let point = SCNVector3(
                previous.x + direction.x * distance,
                previous.y + direction.y * distance,
                previous.z + direction.z * distance
            )
            let coord = BlockCoord(
                x: Int(floor(point.x)),
                y: Int(floor(point.y)),
                z: Int(floor(point.z))
            )
            if let block = blocks[coord], block.isSolid {
                let adjacent = BlockCoord(
                    x: Int(floor(previous.x)),
                    y: Int(floor(previous.y)),
                    z: Int(floor(previous.z))
                )
                return (coord, adjacent)
            }
            previous = point
        }
        return nil
    }

    func actionBreakOrAttack() {
        guard !isPaused, !isInventoryOpen else { return }
        swingHand()
        if let mob = mobs.first(where: { distance(cameraNode.worldPosition, $0.node.worldPosition) < 2.5 }),
           let index = mobs.firstIndex(where: { $0.id == mob.id }) {
            mobs[index].hp -= selectedItem == .diamondSword ? 5 : 2
            if mobs[index].hp <= 0 {
                mobs[index].node.removeFromParentNode()
                mobs.remove(at: index)
            }
            showToast("Сущность атакована")
            return
        }
        guard let target = rayTarget()?.coord, let block = blocks[target], block != .bedrock else { return }
        blocks.removeValue(forKey: target)
        if let item = itemFor(block: block), let count = counts[item] {
            counts[item] = count + 1
        }
        rebuildWorldMesh()
    }

    func actionPlaceOrUse() {
        guard !isPaused, !isInventoryOpen, let block = selectedItem.blockID else { return }
        guard let target = rayTarget()?.adjacent,
              blocks[target] == nil,
              !collides(at: SCNVector3(Float(target.x), Float(target.y), Float(target.z))) else { return }

        if !isCreative {
            guard let available = counts[selectedItem], available > 0 else {
                showToast("Предмет закончился")
                return
            }
            counts[selectedItem] = available - 1
        }

        if block == .tnt {
            blocks[target] = .tnt
            rebuildWorldMesh()
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
                self?.explode(center: target)
            }
        } else {
            blocks[target] = block
            rebuildWorldMesh()
        }
    }

    private func explode(center: BlockCoord) {
        for dx in -2...2 {
            for dy in -2...2 {
                for dz in -2...2 {
                    if abs(dx) + abs(dy) + abs(dz) <= 4 {
                        let coord = BlockCoord(x: center.x + dx, y: center.y + dy, z: center.z + dz)
                        if blocks[coord] != .bedrock {
                            blocks.removeValue(forKey: coord)
                        }
                    }
                }
            }
        }
        rebuildWorldMesh()
        AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
    }

    private func itemFor(block: BlockID) -> ToolOrItem? {
        switch block {
        case .grass: return .grass
        case .dirt: return nil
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

    func craftPlanks() {
        guard let logCount = counts[.oakLog], logCount > 0 else {
            showToast("Нет брёвен")
            return
        }
        counts[.oakLog] = logCount - 1
        counts[.oakPlanks, default: 0] += 4
        showToast("Получено 4 доски")
    }

    private func distance(_ lhs: SCNVector3, _ rhs: SCNVector3) -> Float {
        let dx = lhs.x - rhs.x
        let dy = lhs.y - rhs.y
        let dz = lhs.z - rhs.z
        return sqrt(dx * dx + dy * dy + dz * dz)
    }

    private var toastTask: DispatchWorkItem?
    func showToast(_ text: String) {
        toastTask?.cancel()
        toastText = text
        let task = DispatchWorkItem { [weak self] in
            self?.toastText = ""
        }
        toastTask = task
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5, execute: task)
    }

    func updateSkyColor() {
        let color = isNight
            ? UIColor(red: 0.02, green: 0.03, blue: 0.16, alpha: 1)
            : UIColor(red: 0.45, green: 0.75, blue: 1.0, alpha: 1)
        scene.background.contents = color
    }

    deinit {
        timer?.invalidate()
        toastTask?.cancel()
    }
}
