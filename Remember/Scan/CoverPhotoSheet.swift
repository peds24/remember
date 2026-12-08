import SwiftUI

/// "Take a photo of the cover": the camera with a book-shaped box. The photo
/// becomes the cover of the book I just added.
struct CoverPhotoSheet: View {
    let save: (Data) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var camera = CameraScanner(readsBarcodes: false)

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            CameraView(scanner: camera, guide: CGSize(width: 200, height: 300), height: 340)
            HStack {
                Text("Line up the cover inside the box")
                    .foregroundStyle(Color.rememberSecondaryText)
                Spacer()
                if camera.cameras.count > 1 {
                    Picker("Camera", selection: Binding(get: { camera.selectedCameraID }, set: { camera.choose($0) })) {
                        ForEach(camera.cameras, id: \.uniqueID) { device in
                            Text(device.localizedName).tag(Optional(device.uniqueID))
                        }
                    }
                    .labelsHidden()
                    .fixedSize()
                }
                Button("Cancel", role: .cancel) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button("Take photo") {
                    if let photo = camera.takePhoto() {
                        save(photo)
                        dismiss()
                    }
                }
                .keyboardShortcut(.defaultAction)
                .disabled(camera.status != .running)
            }
        }
        .padding(16)
        .frame(width: 520)
        .task { camera.start() }
        .onDisappear { camera.stop() }
    }
}
