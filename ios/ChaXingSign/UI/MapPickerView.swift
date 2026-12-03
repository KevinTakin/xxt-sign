import SwiftUI
import MapKit
import CoreLocation

struct MapPickerView: View {
    @Environment(\.dismiss) private var dismiss
    let onSave: (SignLocation) -> Void

    @State private var region: MKCoordinateRegion
    @State private var address = ""
    @State private var geocodeTask: Task<Void, Never>?

    init(initial: SignLocation?, onSave: @escaping (SignLocation) -> Void) {
        self.onSave = onSave
        let center = initial.map {
            CLLocationCoordinate2D(latitude: $0.latitude, longitude: $0.longitude)
        } ?? CLLocationCoordinate2D(latitude: 35.687970, longitude: 114.303176)
        _region = State(
            initialValue: MKCoordinateRegion(
                center: center,
                span: MKCoordinateSpan(latitudeDelta: 0.008, longitudeDelta: 0.008)
            )
        )
        _address = State(initialValue: initial?.address ?? "")
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button("取消") { dismiss() }
                    .font(.system(size: 13))
                    .foregroundColor(.appSub)
                Spacer()
                Text("签到位置")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(.appText)
                Spacer()
                Button("保存") { save() }
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.appAccent2)
            }
            .padding(.horizontal, 16)
            .frame(height: 52)
            .background(Color.appBG)

            ZStack {
                Map(coordinateRegion: $region, interactionModes: [.all])
                    .ignoresSafeArea(edges: .bottom)

                VStack {
                    Spacer()
                    Image(systemName: "mappin.circle.fill")
                        .font(.system(size: 34))
                        .foregroundColor(.appAccent)
                        .shadow(color: Color.appAccent.opacity(0.5), radius: 12)
                        .offset(y: -16)
                    Spacer()
                }
                .allowsHitTesting(false)

                VStack {
                    Spacer()
                    VStack(alignment: .leading, spacing: 5) {
                        Text("签到位置")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(.appDim)
                        Text(address.isEmpty ? "拖动地图选择位置" : address)
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundColor(.appText)
                            .lineLimit(2)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
                    .background(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .fill(Color.appSurface.opacity(0.96))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .stroke(Color.white.opacity(0.08), lineWidth: 1)
                    )
                    .padding(.horizontal, 16)
                    .padding(.bottom, 18)
                }
            }
        }
        .background(Color.appBG.ignoresSafeArea())
        .onAppear {
            if address.isEmpty { reverseGeocode() }
        }
        .onChange(of: region.center.latitude) { _ in scheduleGeocode() }
        .onChange(of: region.center.longitude) { _ in scheduleGeocode() }
    }

    private func scheduleGeocode() {
        geocodeTask?.cancel()
        geocodeTask = Task {
            try? await Task.sleep(nanoseconds: 600_000_000)
            if Task.isCancelled { return }
            reverseGeocode()
        }
    }

    private func reverseGeocode() {
        let location = CLLocation(latitude: region.center.latitude, longitude: region.center.longitude)
        CLGeocoder().reverseGeocodeLocation(location) { placemarks, _ in
            let text = format(placemarks?.first) ?? "当前位置"
            Task { @MainActor in
                address = text
            }
        }
    }

    private func format(_ placemark: CLPlacemark?) -> String? {
        guard let placemark else { return nil }
        let parts = [
            placemark.name,
            placemark.locality,
            placemark.subLocality,
            placemark.thoroughfare,
        ].compactMap { $0 }.filter { !$0.isEmpty }
        let text = parts.joined(separator: "")
        return text.isEmpty ? nil : text
    }

    private func save() {
        onSave(
            SignLocation(
                latitude: region.center.latitude,
                longitude: region.center.longitude,
                address: address.isEmpty ? "当前位置" : address
            )
        )
        dismiss()
    }
}
