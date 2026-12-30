import SwiftUI
import CoreLocation
import NMapsMap

/// 지도 화면이 네이버 지도에 시키는 일 (이동·맞추기·내 위치)
@MainActor
final class NaverMapCamera: ObservableObject {
    fileprivate weak var map: NMFMapView?
    private var pending: [CLLocationCoordinate2D]?
    private var me: CLLocationCoordinate2D?

    var center: CLLocationCoordinate2D {
        guard let t = map?.cameraPosition.target else { return NearbyModel.seoul }
        return CLLocationCoordinate2D(latitude: t.lat, longitude: t.lng)
    }

    fileprivate func attach(_ m: NMFMapView) {
        map = m
        showMe(me)
        if let p = pending { pending = nil; DispatchQueue.main.async { self.fit(p) } }
    }

    func showMe(_ c: CLLocationCoordinate2D?) {
        me = c
        guard let map else { return }
        if let c { map.locationOverlay.location = NMGLatLng(lat: c.latitude, lng: c.longitude) }
        map.locationOverlay.hidden = c == nil
    }

    func move(to c: CLLocationCoordinate2D) {
        let u = NMFCameraUpdate(scrollTo: NMGLatLng(lat: c.latitude, lng: c.longitude))
        u.animation = .easeOut
        map?.moveCamera(u)
    }

    func fit(_ points: [CLLocationCoordinate2D]) {
        guard let map, map.bounds.width > 0 else { pending = points; return }
        guard let f = points.first else { return }
        var (s, n, w, e) = (f.latitude, f.latitude, f.longitude, f.longitude)
        for p in points { s = min(s, p.latitude); n = max(n, p.latitude); w = min(w, p.longitude); e = max(e, p.longitude) }
        // 한 곳에 몰려 있어도 너무 가까이 확대하지 않게 최소 범위를 둬요
        let padLat = max(0, 0.01 - (n - s)) / 2, padLng = max(0, 0.01 - (e - w)) / 2
        let b = NMGLatLngBounds(southWest: NMGLatLng(lat: s - padLat, lng: w - padLng), northEast: NMGLatLng(lat: n + padLat, lng: e + padLng))
        // 위쪽은 종류 칩에 가리지 않게 여백을 더 줘요
        let u = NMFCameraUpdate(fit: b, paddingInsets: UIEdgeInsets(top: 150, left: 40, bottom: 40, right: 40))
        u.animation = .easeOut
        map.moveCamera(u)
    }
}

/// 네이버 지도 + 가격·이름 핀 (안드로이드 MapScreen 과 같은 모양)
struct NaverMapView: UIViewRepresentable {
    let camera: NaverMapCamera
    let places: [NearbyPlace]
    let focused: String?
    let onPin: (NearbyPlace) -> Void
    /// 손으로 지도를 옮겼을 때만
    let onMoved: () -> Void
    let onTapMap: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> NMFMapView {
        let m = NMFMapView(frame: .zero)
        m.locale = "ko-KR"
        // 아래 목록 카드가 지도를 20pt 덮어서, 네이버 로고가 가려지지 않게 올려요
        m.logoAlign = .leftBottom; m.logoMargin = UIEdgeInsets(top: 0, left: 12, bottom: 30, right: 0)
        m.minZoomLevel = 6; m.maxZoomLevel = 19
        m.isTiltGestureEnabled = false; m.isRotateGestureEnabled = false
        m.moveCamera(NMFCameraUpdate(scrollTo: NMGLatLng(lat: NearbyModel.seoul.latitude, lng: NearbyModel.seoul.longitude), zoomTo: 14))
        m.touchDelegate = context.coordinator
        m.addCameraDelegate(delegate: context.coordinator)
        camera.attach(m)
        return m
    }

    func updateUIView(_ m: NMFMapView, context: Context) {
        context.coordinator.parent = self
        context.coordinator.draw(on: m)
    }

    final class Coordinator: NSObject, NMFMapViewTouchDelegate, NMFMapViewCameraDelegate {
        var parent: NaverMapView
        private var markers: [String: NMFMarker] = [:]
        private var shown: [NearbyPlace] = []
        private var on: String?

        init(_ p: NaverMapView) { parent = p }

        @MainActor func draw(on map: NMFMapView) {
            if shown != parent.places {
                markers.values.forEach { $0.mapView = nil }
                markers = [:]
                shown = parent.places; on = parent.focused
                for p in shown {
                    let k = NMFMarker(position: NMGLatLng(lat: p.lat, lng: p.lng))
                    k.anchor = CGPoint(x: 0.5, y: 0.5)
                    k.touchHandler = { [weak self] _ in self?.parent.onPin(p); return true }
                    style(k, p)
                    k.mapView = map
                    markers[p.id] = k
                }
            } else if on != parent.focused {
                let old = on; on = parent.focused
                for p in shown where p.id == old || p.id == on { if let k = markers[p.id] { style(k, p) } }
            }
        }

        @MainActor private func style(_ k: NMFMarker, _ p: NearbyPlace) {
            let sel = p.id == on
            k.iconImage = NMFOverlayImage(image: Self.pin(p.pin, sel))
            k.zIndex = sel ? 1 : 0
        }

        private static func pin(_ text: String, _ sel: Bool) -> UIImage {
            let font = UIFont(name: "Pretendard-Bold", size: 13) ?? .boldSystemFont(ofSize: 13)
            let t = NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: sel ? UIColor(Brand.dark) : .white])
            let s = t.size(), size = CGSize(width: ceil(s.width) + 22, height: ceil(s.height) + 14)
            return UIGraphicsImageRenderer(size: size).image { _ in
                let r = CGRect(origin: .zero, size: size).insetBy(dx: 1.5, dy: 1.5)
                let path = UIBezierPath(roundedRect: r, cornerRadius: 10)
                UIColor(sel ? Brand.yellow : Brand.dark).setFill(); path.fill()
                UIColor.white.setStroke(); path.lineWidth = 2; path.stroke()
                t.draw(at: CGPoint(x: (size.width - s.width) / 2, y: (size.height - s.height) / 2))
            }
        }

        func mapView(_ mapView: NMFMapView, didTapMap latlng: NMGLatLng, point: CGPoint) { parent.onTapMap() }

        func mapView(_ mapView: NMFMapView, cameraWillChangeByReason reason: Int, animated: Bool) {
            guard reason == NMFMapChangedByGesture else { return }
            DispatchQueue.main.async { self.parent.onMoved() }
        }
    }
}
