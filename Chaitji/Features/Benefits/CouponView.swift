import SwiftUI
import CoreImage.CIFilterBuiltins
import Photos

/// 내 상품함 → "바코드 크게 보기" (안드로이드 ExchangeScreen.showCoupon 과 같은 구성).
/// 열려 있는 동안 화면을 가장 밝게 해서 매장에서 잘 찍히게 해요.
struct CouponView: View {
    let order: RewardOrder
    let item: CatalogItem
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var phase
    @State private var toast: String?
    @State private var brightness: CGFloat?

    private var code: String { order.code ?? "" }

    var body: some View {
        VStack(spacing: 0) {
            BackHeader(title: "쿠폰") { dismiss() }
            ScrollView {
                VStack(spacing: 14) {
                    ticket
                    HStack(spacing: 10) {
                        button("번호 복사", Color(hex: 0xEEF0F3)) { UIPasteboard.general.string = code; toast = "쿠폰번호를 복사했어요." }
                        button("이미지 저장", Brand.yellow) { save() }
                    }
                    Text("매장에서 바코드를 보여 주세요. 바코드가 안 찍히면 아래 번호를 불러 주세요.")
                        .font(.pd(13)).foregroundStyle(Brand.muted).multilineTextAlignment(.center).lineSpacing(3).padding(.top, 4)
                }.padding(16)
            }
        }
        .background(Brand.page.ignoresSafeArea())
        .overlay(alignment: .bottom) { ToastView(text: $toast) }
        .onAppear { brighten() }
        .onDisappear { restore() }
        .onChange(of: phase) { p in if p == .active { brighten() } else { restore() } }
    }

    private var ticket: some View {
        VStack(spacing: 0) {
            VoucherArt(item: item).frame(width: 150, height: 150)
            Text(order.brand).font(.pd(14)).foregroundStyle(Brand.muted).padding(.top, 14)
            Text(order.title).font(.pd(19, .heavy)).foregroundStyle(Brand.text).multilineTextAlignment(.center).padding(.top, 4)
            if let img = Self.barcode(code) {
                Image(uiImage: img).interpolation(.none).resizable().frame(maxWidth: .infinity).frame(height: 110)
                    .padding(.top, 22).accessibilityLabel("쿠폰 바코드")
            }
            Text(Self.grouped(code)).font(.pd(21, .heavy)).foregroundStyle(Brand.text).lineLimit(1).minimumScaleFactor(0.6)
                .padding(.top, 12).textSelection(.enabled)
        }
        .padding(20).frame(maxWidth: .infinity).background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private func button(_ t: String, _ c: Color, _ a: @escaping () -> Void) -> some View {
        Button(action: a) {
            Text(t).font(.pd(16, .bold)).foregroundStyle(Brand.dark).frame(maxWidth: .infinity, minHeight: 54).box(c, 16)
        }.buttonStyle(.plain)
    }

    private func brighten() { if brightness == nil { brightness = UIScreen.main.brightness }; UIScreen.main.brightness = 1 }
    private func restore() { if let b = brightness { UIScreen.main.brightness = b; brightness = nil } }

    /// 저장용 그림: 원격 상품 사진은 아직 못 받았을 수 있어서 글자와 바코드만 담아요
    private func save() {
        let view = VStack(spacing: 0) {
            Text(order.brand).font(.pd(16)).foregroundColor(Brand.muted)
            Text(order.title).font(.pd(22, .heavy)).foregroundColor(Brand.text).multilineTextAlignment(.center).padding(.top, 6)
            if let img = Self.barcode(code) { Image(uiImage: img).interpolation(.none).resizable().frame(width: 320, height: 120).padding(.top, 26) }
            Text(Self.grouped(code)).font(.pd(22, .heavy)).foregroundColor(Brand.text).padding(.top, 14)
            Text("차있지").font(.pd(13)).foregroundColor(Brand.muted).padding(.top, 20)
        }.padding(28).frame(width: 390).background(Color.white)
        let r = ImageRenderer(content: view); r.scale = 3
        guard let image = r.uiImage else { toast = "이미지를 만들지 못했어요."; return }
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
            guard status == .authorized || status == .limited else {
                DispatchQueue.main.async { toast = "설정에서 사진 추가를 허용해 주세요." }; return
            }
            PHPhotoLibrary.shared().performChanges({ PHAssetChangeRequest.creationRequestForAsset(from: image) }) { ok, _ in
                DispatchQueue.main.async { toast = ok ? "사진에 저장했어요." : "저장하지 못했어요." }
            }
        }
    }

    static func grouped(_ s: String) -> String {
        guard s.allSatisfy(\.isNumber) else { return s }
        return stride(from: 0, to: s.count, by: 4).map { i in String(s.dropFirst(i).prefix(4)) }.joined(separator: " ")
    }

    static func barcode(_ s: String) -> UIImage? {
        let clean = s.filter { $0.isLetter || $0.isNumber }
        guard !clean.isEmpty, let data = clean.data(using: .ascii) else { return nil }
        let f = CIFilter.code128BarcodeGenerator()
        f.message = data; f.quietSpace = 10
        guard let out = f.outputImage?.transformed(by: CGAffineTransform(scaleX: 4, y: 4)),
              let cg = CIContext().createCGImage(out, from: out.extent) else { return nil }
        return UIImage(cgImage: cg)
    }
}
