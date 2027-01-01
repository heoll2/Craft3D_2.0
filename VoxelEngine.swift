import SwiftUI
import SceneKit
import UIKit

enum BlockID: UInt8, CaseIterable, Identifiable, Codable {
    case air = 0
    case grass = 1
    case dirt = 2
    case stone = 3
    case oakLog = 4
    case oakPlanks = 5
    case leaves = 6
    case sand = 7
    case water = 8
    case diamondOre = 9
    case bedrock = 10
    case packedIce = 11
    case brittleIce = 12
    case tnt = 13
    
    var id: UInt8 { rawValue }
    
    var isSolid: Bool { self != .air && self != .water }
    var isTransparent: Bool { self == .air || self == .water || self == .leaves || self == .brittleIce }
}

struct BlockCoord: Hashable, Codable {
    let x: Int
    let y: Int
    let z: Int
}

class ExternalResourceManager {
    static let shared = ExternalResourceManager()
    
    var documentsURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }
    
    var texturesURL: URL { documentsURL.appendingPathComponent("Textures") }
    var soundsURL: URL { documentsURL.appendingPathComponent("Sounds") }
    var worldsURL: URL { documentsURL.appendingPathComponent("Worlds") }
    
    init() {
        createFoldersIfNeeded()
    }
    
    func createFoldersIfNeeded() {
        let fm = FileManager.default
        for url in [texturesURL, soundsURL, worldsURL] {
            if !fm.fileExists(atPath: url.path) {
                try? fm.createDirectory(at: url, withIntermediateDirectories: true)
            }
        }
    }
    
    func loadCustomTile(named name: String) -> UIImage? {
        let fileURL = texturesURL.appendingPathComponent("\(name).png")
        return UIImage(contentsOfFile: fileURL.path)
    }
}

class TextureAtlasBuilder {
    static let shared = TextureAtlasBuilder()
    var atlasImage: UIImage
    
    enum Tile: Int, CaseIterable {
        case grassTop = 0, grassSide = 1, dirt = 2, stone = 3
        case logTop = 4, logSide = 5, planks = 6, leaves = 7
        case sand = 8, water = 9, diamondOre = 10, bedrock = 11
        case packedIce = 12, brittleIce = 13, tntSide = 14, tntTop = 15
        
        var fileName: String {
            switch self {
            case .grassTop: return "grass_top"
            case .grassSide: return "grass_side"
            case .dirt: return "dirt"
            case .stone: return "stone"
            case .logTop: return "oak_log_top"
            case .logSide: return "oak_log"
            case .planks: return "oak_planks"
            case .leaves: return "oak_leaves"
            case .sand: return "sand"
            case .water: return "water"
            case .diamondOre: return "diamond_ore"
            case .bedrock: return "bedrock"
            case .packedIce: return "packed_ice"
            case .brittleIce: return "brittle_ice"
            case .tntSide: return "tnt_side"
            case .tntTop: return "tnt_top"
            }
        }
    }
    
    init() {
        atlasImage = UIImage()
        rebuildAtlas()
    }
    
    func rebuildAtlas() {
        let tileSize = 64
        let grid = 8
        let totalSize = CGSize(width: tileSize * grid, height: tileSize * grid)
        let renderer = UIGraphicsImageRenderer(size: totalSize)
        
        atlasImage = renderer.image { ctx in
            let cg = ctx.cgContext
            cg.interpolationQuality = .none
            
            for tile in Tile.allCases {
                let col = tile.rawValue % grid
                let row = tile.rawValue / grid
                let rect = CGRect(x: col * tileSize, y: row * tileSize, width: tileSize, height: tileSize)
                
                if let customImg = ExternalResourceManager.shared.loadCustomTile(named: tile.fileName) {
                    customImg.draw(in: rect)
                } else {
                    drawDefaultPixelTile(tile, cg: cg, rect: rect)
                }
            }
        }
    }
    
    private func drawDefaultPixelTile(_ tile: Tile, cg: CGContext, rect: CGRect) {
        let step = rect.width / 16.0
        
        func fillNoise(base: UIColor, v1: UIColor, v2: UIColor, seed: Int) {
            base.setFill()
            cg.fill(rect)
            for x in 0..<16 {
                for y in 0..<16 {
                    let h = (x * 17 + y * 31 + seed * 13) % 11
                    if h == 0 || h == 1 {
                        v1.setFill()
                        cg.fill(CGRect(x: rect.minX + CGFloat(x) * step, y: rect.minY + CGFloat(y) * step, width: step, height: step))
                    } else if h == 2 {
                        v2.setFill()
                        cg.fill(CGRect(x: rect.minX + CGFloat(x) * step, y: rect.minY + CGFloat(y) * step, width: step, height: step))
                    }
                }
            }
        }
        
        switch tile {
        case .grassTop:
            fillNoise(base: UIColor(red: 0.36, green: 0.68, blue: 0.24, alpha: 1),
                      v1: UIColor(red: 0.28, green: 0.58, blue: 0.18, alpha: 1),
                      v2: UIColor(red: 0.44, green: 0.76, blue: 0.30, alpha: 1), seed: 1)
        case .grassSide:
            fillNoise(base: UIColor(red: 0.52, green: 0.36, blue: 0.22, alpha: 1),
                      v1: UIColor(red: 0.42, green: 0.28, blue: 0.16, alpha: 1),
                      v2: UIColor(red: 0.60, green: 0.43, blue: 0.27, alpha: 1), seed: 2)
            UIColor(red: 0.36, green: 0.68, blue: 0.24, alpha: 1).setFill()
            cg.fill(CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: step * 4))
        case .dirt:
            fillNoise(base: UIColor(red: 0.52, green: 0.36, blue: 0.22, alpha: 1),
                      v1: UIColor(red: 0.42, green: 0.28, blue: 0.16, alpha: 1),
                      v2: UIColor(red: 0.60, green: 0.43, blue: 0.27, alpha: 1), seed: 3)
        case .stone:
            fillNoise(base: UIColor(red: 0.49, green: 0.49, blue: 0.49, alpha: 1),
                      v1: UIColor(red: 0.40, green: 0.40, blue: 0.40, alpha: 1),
                      v2: UIColor(red: 0.58, green: 0.58, blue: 0.58, alpha: 1), seed: 4)
        case .logTop:
            UIColor(red: 0.40, green: 0.29, blue: 0.16, alpha: 1).setFill()
            cg.fill(rect)
            UIColor(red: 0.68, green: 0.54, blue: 0.32, alpha: 1).setFill()
            cg.fill(rect.insetBy(dx: step * 2, dy: step * 2))
            UIColor(red: 0.52, green: 0.39, blue: 0.21, alpha: 1).setFill()
            cg.fill(rect.insetBy(dx: step * 5, dy: step * 5))
        case .logSide:
            fillNoise(base: UIColor(red: 0.40, green: 0.29, blue: 0.16, alpha: 1),
                      v1: UIColor(red: 0.30, green: 0.21, blue: 0.11, alpha: 1),
                      v2: UIColor(red: 0.48, green: 0.36, blue: 0.21, alpha: 1), seed: 5)
        case .planks:
            UIColor(red: 0.64, green: 0.51, blue: 0.30, alpha: 1).setFill()
            cg.fill(rect)
            UIColor(red: 0.45, green: 0.34, blue: 0.18, alpha: 1).setFill()
            for rY in [3, 7, 11, 15] {
                cg.fill(CGRect(x: rect.minX, y: rect.minY + CGFloat(rY) * step, width: rect.width, height: step))
            }
        case .leaves:
            fillNoise(base: UIColor(red: 0.22, green: 0.54, blue: 0.18, alpha: 1),
                      v1: UIColor(red: 0.14, green: 0.38, blue: 0.11, alpha: 1),
                      v2: UIColor(red: 0.30, green: 0.64, blue: 0.24, alpha: 1), seed: 7)
        case .sand:
            fillNoise(base: UIColor(red: 0.86, green: 0.82, blue: 0.62, alpha: 1),
                      v1: UIColor(red: 0.78, green: 0.74, blue: 0.54, alpha: 1),
                      v2: UIColor(red: 0.92, green: 0.88, blue: 0.70, alpha: 1), seed: 8)
        case .water:
            fillNoise(base: UIColor(red: 0.18, green: 0.42, blue: 0.88, alpha: 0.85),
                      v1: UIColor(red: 0.12, green: 0.34, blue: 0.78, alpha: 0.85),
                      v2: UIColor(red: 0.28, green: 0.54, blue: 0.96, alpha: 0.85), seed: 9)
        case .diamondOre:
            fillNoise(base: UIColor(red: 0.49, green: 0.49, blue: 0.49, alpha: 1),
                      v1: UIColor(red: 0.40, green: 0.40, blue: 0.40, alpha: 1),
                      v2: UIColor(red: 0.58, green: 0.58, blue: 0.58, alpha: 1), seed: 4)
            UIColor(red: 0.25, green: 0.92, blue: 0.96, alpha: 1).setFill()
            cg.fill(CGRect(x: rect.minX + step * 3, y: rect.minY + step * 4, width: step * 3, height: step * 2))
            cg.fill(CGRect(x: rect.minX + step * 10, y: rect.minY + step * 3, width: step * 2, height: step * 3))
            cg.fill(CGRect(x: rect.minX + step * 6, y: rect.minY + step * 10, width: step * 4, height: step * 2))
        case .bedrock:
            fillNoise(base: UIColor(red: 0.22, green: 0.22, blue: 0.22, alpha: 1),
                      v1: UIColor(red: 0.10, green: 0.10, blue: 0.10, alpha: 1),
                      v2: UIColor(red: 0.36, green: 0.36, blue: 0.36, alpha: 1), seed: 11)
        case .packedIce:
            fillNoise(base: UIColor(red: 0.55, green: 0.78, blue: 0.98, alpha: 1),
                      v1: UIColor(red: 0.46, green: 0.70, blue: 0.94, alpha: 1),
                      v2: UIColor(red: 0.72, green: 0.88, blue: 1.0, alpha: 1), seed: 12)
        case .brittleIce:
            fillNoise(base: UIColor(red: 0.76, green: 0.91, blue: 1.0, alpha: 0.9),
                      v1: UIColor(red: 0.62, green: 0.82, blue: 0.98, alpha: 0.9),
                      v2: UIColor.white, seed: 13)
        case .tntSide:
            UIColor(red: 0.85, green: 0.18, blue: 0.15, alpha: 1).setFill()
            cg.fill(rect)
            UIColor.white.setFill()
            cg.fill(CGRect(x: rect.minX, y: rect.minY + step * 5, width: rect.width, height: step * 6))
            UIColor.black.setFill()
            cg.fill(CGRect(x: rect.minX + step * 3, y: rect.minY + step * 6, width: step * 2, height: step * 4))
        case .tntTop:
            UIColor(red: 0.92, green: 0.78, blue: 0.22, alpha: 1).setFill()
            cg.fill(rect)
            UIColor(red: 0.55, green: 0.12, blue: 0.10, alpha: 1).setFill()
            for rY in [2, 8, 14] {
                cg.fill(CGRect(x: rect.minX, y: rect.minY + CGFloat(rY) * step,
                               width: rect.width, height: step))
            }
        }
    }

    func tileFor(block: BlockID, face: Int) -> Tile {
        switch block {
        case .grass:
            if face == 0 { return .grassTop }
            if face == 1 { return .dirt }
            return .grassSide
        case .dirt: return .dirt
        case .stone: return .stone
        case .oakLog:
            return face == 0 || face == 1 ? .logTop : .logSide
        case .oakPlanks: return .planks
        case .leaves: return .leaves
        case .sand: return .sand
        case .water: return .water
        case .diamondOre: return .diamondOre
        case .bedrock: return .bedrock
        case .packedIce: return .packedIce
        case .brittleIce: return .brittleIce
        case .tnt:
            return face == 0 || face == 1 ? .tntTop : .tntSide
        case .air: return .dirt
        }
    }

    struct UVRect {
        let u0: Float
        let v0: Float
        let u1: Float
        let v1: Float
    }

    func uvRect(for tile: Tile) -> UVRect {
        let grid = Float(8)
        let col = Float(tile.rawValue % 8)
        let row = Float(tile.rawValue / 8)
        let inset = Float(0.5) / 512.0
        let u0 = col / grid + inset
        let v0 = row / grid + inset
        let u1 = (col + 1.0) / grid - inset
        let v1 = (row + 1.0) / grid - inset
        return UVRect(u0: u0, v0: v0, u1: u1, v1: v1)
    }
}
