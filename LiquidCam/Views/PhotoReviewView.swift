import SwiftUI
import UIKit

struct PhotoReviewView: View {
    let photo: CapturedPhoto
    let onDismiss: () -> Void

    @State private var showShareSheet = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(spacing: 0) {
                topBar
                    .padding(.horizontal, 16)
                    .padding(.top, 6)

                Spacer(minLength: 8)

                imageStage
                    .padding(.horizontal, 12)

                Spacer(minLength: 8)

                infoBar
                    .padding(.horizontal, 16)
                    .padding(.bottom, 8)
            }
        }
        .sheet(isPresented: $showShareSheet) {
            ActivityShareSheet(items: [photo.image])
        }
    }

    private var topBar: some View {
        ZStack {
            Text(photo.mode == .dual ? "双摄同拍" : "照片")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(.white)

            HStack {
                Button(action: onDismiss) {
                    Image(systemName: "xmark")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 44, height: 44)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .glassEffect(.regular.interactive(), in: .circle)
                .accessibilityLabel("关闭照片预览")

                Spacer()

                Button {
                    showShareSheet = true
                } label: {
                    Image(systemName: "square.and.arrow.up")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 44, height: 44)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .glassEffect(.regular.interactive(), in: .circle)
                .accessibilityLabel("分享照片")
            }
        }
        .frame(height: 48)
    }

    private var imageStage: some View {
        Image(uiImage: photo.image)
            .resizable()
            .scaledToFit()
            .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 26, style: .continuous)
                    .strokeBorder(.white.opacity(0.16), lineWidth: 1)
            }
            .overlay(alignment: .topLeading) {
                if photo.mode == .dual {
                    Label("前后双摄合成", systemImage: "rectangle.on.rectangle.angled")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .frame(height: 34)
                        .glassEffect(.regular.tint(.black.opacity(0.36)), in: .capsule)
                        .padding(12)
                }
            }
            .shadow(color: .black.opacity(0.50), radius: 28, y: 12)
            .accessibilityLabel(
                photo.mode == .dual ? "双摄同拍成片，风格：\(photo.styleName)" : "照片，风格：\(photo.styleName)"
            )
    }

    private var infoBar: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                infoChip(photo.formatName)
                infoChip(photo.qualityLabel)
                infoChip("\(photo.lensLabel) \(photo.zoomLabel)")
                infoChip(photo.styleName)
            }

            Label(
                photo.savedToAlbum ? "已存入 Liquid Cam 相册" : "仅保留在本次预览",
                systemImage: photo.savedToAlbum ? "checkmark.circle.fill" : "exclamationmark.circle.fill"
            )
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(photo.savedToAlbum ? Color.white.opacity(0.82) : AppTheme.accent)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .glassEffect(.regular.tint(.black.opacity(0.28)), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private func infoChip(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 11, weight: .bold))
            .foregroundStyle(.white.opacity(0.92))
            .padding(.horizontal, 8)
            .frame(height: 24)
            .background(.white.opacity(0.12), in: Capsule())
            .lineLimit(1)
    }
}

struct ActivityShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
