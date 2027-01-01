import SwiftUI
import SpriteKit
import UniformTypeIdentifiers

@main
struct TankONiOSApp: App {
    var body: some Scene {
        WindowGroup {
            GameHostView()
                .ignoresSafeArea()
                .statusBarHidden()
        }
    }
}

struct GameHostView: View {
    @State private var showingImporter = false
    @State private var importStatus = ResourcePackStore.isImported ? "资源包已导入" : "尚未导入资源包"
    @State private var errorMessage: String?

    private var scene: SKScene {
        let scene = GameScene(size: CGSize(width: 844, height: 390))
        scene.scaleMode = .aspectFit
        return scene
    }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            SpriteView(scene: scene)
                .ignoresSafeArea()

            VStack(alignment: .trailing, spacing: 7) {
                Button {
                    showingImporter = true
                } label: {
                    Label("导入 IMG 资源包", systemImage: "square.and.arrow.down")
                        .font(.system(size: 15, weight: .semibold))
                        .padding(.horizontal, 16)
                        .padding(.vertical, 11)
                        .background(.black.opacity(0.72))
                        .foregroundStyle(.white)
                        .clipShape(Capsule())
                }

                Text(importStatus)
                    .font(.system(size: 12, weight: .medium))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(.black.opacity(0.62))
                    .foregroundStyle(.white)
                    .clipShape(Capsule())
            }
            .padding(.top, 18)
            .padding(.trailing, 18)
        }
        .fileImporter(
            isPresented: $showingImporter,
            allowedContentTypes: [.item, .zip],
            allowsMultipleSelection: false
        ) { result in
            do {
                let urls = try result.get()
                guard let url = urls.first else { return }
                let summary = try ResourcePackStore.importPack(from: url)
                importStatus = "导入成功：\(summary.textures) 张贴图 · \(summary.levels) 关"
                errorMessage = nil
                NotificationCenter.default.post(name: .tankResourcesDidImport, object: nil)
            } catch {
                errorMessage = error.localizedDescription
            }
        }
        .alert("导入失败", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("确定", role: .cancel) { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "未知错误")
        }
    }
}

extension Notification.Name {
    static let tankResourcesDidImport = Notification.Name("tankResourcesDidImport")
}
