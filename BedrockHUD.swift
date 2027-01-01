import SwiftUI

struct BedrockHUDOverlay: View {
    @ObservedObject var game: BedrockWorldController
    
    var body: some View {
        ZStack {
            ZStack {
                Rectangle().frame(width: 14, height: 2).foregroundColor(.white.opacity(0.8))
                Rectangle().frame(width: 2, height: 14).foregroundColor(.white.opacity(0.8))
            }
            .allowsHitTesting(false)
            
            VStack {
                HStack {
                    Text("Bedrock 26.71.1 • \(game.fps) FPS")
                        .font(.caption2).bold()
                        .padding(6)
                        .background(Color.black.opacity(0.5))
                        .foregroundColor(.white)
                        .cornerRadius(4)
                    
                    Spacer()
                    
                    Button(action: { game.isPaused.toggle() }) {
                        Image(systemName: "pause.fill")
                            .font(.subheadline)
                            .frame(width: 34, height: 34)
                            .background(Color.black.opacity(0.55))
                            .foregroundColor(.white)
                            .border(Color.white.opacity(0.4), width: 1)
                    }
                }
                .padding(.horizontal)
                .padding(.top, 8)
                
                if !game.toastText.isEmpty {
                    Text(game.toastText)
                        .font(.caption).bold()
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Color.black.opacity(0.75))
                        .foregroundColor(.yellow)
                        .cornerRadius(4)
                }
                Spacer()
                
                HStack(alignment: .bottom) {
                    VStack(spacing: 2) {
                        BedrockPadBtn(icon: "arrowtriangle.up.fill", onDown: { game.moveForward = 1 }, onUp: { game.moveForward = 0 })
                        HStack(spacing: 2) {
                            BedrockPadBtn(icon: "arrowtriangle.left.fill", onDown: { game.moveRight = -1 }, onUp: { game.moveRight = 0 })
                            Color.clear.frame(width: 44, height: 44)
                            BedrockPadBtn(icon: "arrowtriangle.right.fill", onDown: { game.moveRight = 1 }, onUp: { game.moveRight = 0 })
                        }
                        BedrockPadBtn(icon: "arrowtriangle.down.fill", onDown: { game.moveForward = -1 }, onUp: { game.moveForward = 0 })
                    }
                    
                    Spacer()
                    
                    VStack(alignment: .trailing, spacing: 8) {
                        HStack(spacing: 8) {
                            Button(action: { game.actionBreakOrAttack() }) {
                                Text("ЛОМАТЬ")
                                    .font(.caption2).bold()
                                    .frame(width: 64, height: 42)
                                    .background(Color.black.opacity(0.6))
                                    .foregroundColor(.white)
                                    .border(Color.white.opacity(0.5), width: 1)
                            }
                            
                            Button(action: { game.actionPlaceOrUse() }) {
                                Text("СТАВИТЬ")
                                    .font(.caption2).bold()
                                    .frame(width: 64, height: 42)
                                    .background(Color.black.opacity(0.6))
                                    .foregroundColor(.white)
                                    .border(Color.white.opacity(0.5), width: 1)
                            }
                        }
                        
                        Button(action: { game.jump() }) {
                            Image(systemName: "arrow.up")
                                .font(.headline).bold()
                                .frame(width: 54, height: 54)
                                .background(Color.black.opacity(0.6))
                                .foregroundColor(.white)
                                .border(Color.white.opacity(0.5), width: 1)
                        }
                    }
                }
                .padding(.horizontal)
                .padding(.bottom, 4)
                
                VStack(spacing: 2) {
                    if !game.isCreative {
                        HStack {
                            HStack(spacing: 1) {
                                ForEach(0..<10, id: \.self) { i in
                                    Image(systemName: (i * 2 < game.health) ? "heart.fill" : "heart")
                                        .font(.system(size: 9))
                                        .foregroundColor(.red)
                                }
                            }
                            Spacer()
                            HStack(spacing: 1) {
                                ForEach(0..<10, id: \.self) { i in
                                    Image(systemName: "flame.fill")
                                        .font(.system(size: 9))
                                        .foregroundColor((i * 2 < game.hunger) ? .orange : .gray.opacity(0.4))
                                }
                            }
                        }
                        .frame(width: 340)
                        
                        ZStack {
                            Rectangle().fill(Color.black.opacity(0.7)).frame(width: 340, height: 4)
                            Rectangle().fill(Color.green).frame(width: 220, height: 4)
                            Text("\(game.xpLevel)")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(.green)
                                .offset(y: -4)
                        }
                    }
                    
                    HStack(spacing: 2) {
                        ForEach(0..<game.hotbar.count, id: \.self) { index in
                            let item = game.hotbar[index]
                            Button(action: {
                                game.selectedSlot = index
                                game.updateHandVisual()
                            }) {
                                ZStack(alignment: .bottomTrailing) {
                                    Rectangle()
                                        .fill(Color.black.opacity(0.65))
                                        .frame(width: 33, height: 33)
                                        .overlay(
                                            Rectangle().stroke(game.selectedSlot == index ? Color.white : Color.gray.opacity(0.6), lineWidth: game.selectedSlot == index ? 2 : 1)
                                        )
                                    
                                    Image(systemName: item.icon)
                                        .font(.system(size: 13))
                                        .foregroundColor(item.swatchColor)
                                        .frame(width: 33, height: 33)
                                    
                                    if !game.isCreative, let cnt = game.counts[item], cnt > 1 {
                                        Text("\(cnt)")
                                            .font(.system(size: 8, weight: .bold))
                                            .foregroundColor(.white)
                                            .padding(1)
                                    }
                                }
                            }
                        }
                        
                        Button(action: { game.isInventoryOpen.toggle() }) {
                            Text("•••")
                                .font(.caption2).bold()
                                .frame(width: 33, height: 33)
                                .background(Color.black.opacity(0.75))
                                .foregroundColor(.white)
                                .border(Color.gray, width: 1)
                        }
                    }
                }
                .padding(.bottom, 6)
            }
            
            if game.isInventoryOpen {
                VStack(spacing: 12) {
                    HStack {
                        Text("ИНВЕНТАРЬ И КРАФТ")
                            .font(.headline).bold()
                            .foregroundColor(.white)
                        Spacer()
                        Button("✕") { game.isInventoryOpen = false }
                            .foregroundColor(.white)
                    }
                    
                    Button(action: { game.craftPlanks() }) {
                        Text("Скрафтить: 1 Бревно → 4 Доски")
                            .font(.caption).bold()
                            .frame(maxWidth: .infinity)
                            .padding(10)
                            .background(Color.brown)
                            .foregroundColor(.white)
                            .border(Color.white, width: 1)
                    }
                    
                    Text("Выбранный предмет: \(game.selectedItem.title)")
                        .font(.caption)
                        .foregroundColor(.yellow)
                }
                .padding()
                .frame(width: 300)
                .background(Color(white: 0.18))
                .border(Color.white, width: 2)
            }
            
            if game.isPaused {
                VStack(spacing: 10) {
                    Text("ПАУЗА")
                        .font(.title3).bold()
                        .foregroundColor(.white)

                    Button("Продолжить") {
                        game.isPaused = false
                    }
                    .frame(width: 180, height: 44)
                    .background(Color.white.opacity(0.9))
                    .foregroundColor(.black)

                    Button(game.isCreative ? "Выживание" : "Творческий режим") {
                        game.isCreative.toggle()
                    }
                    .frame(width: 180, height: 44)
                    .background(Color.black.opacity(0.75))
                    .foregroundColor(.white)

                    Button("Обновить текстуры") {
                        game.reloadExternalTextures()
                    }
                    .frame(width: 180, height: 44)
                    .background(Color.black.opacity(0.75))
                    .foregroundColor(.white)
                }
                .padding(20)
                .background(Color.black.opacity(0.72))
                .cornerRadius(8)
            }
        }
    }
}

struct BedrockPadBtn: View {
    let icon: String
    let onDown: () -> Void
    let onUp: () -> Void

    var body: some View {
        Image(systemName: icon)
            .font(.headline)
            .frame(width: 44, height: 44)
            .background(Color.black.opacity(0.6))
            .foregroundColor(.white)
            .border(Color.white.opacity(0.5), width: 1)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in onDown() }
                    .onEnded { _ in onUp() }
            )
    }
}
                    
