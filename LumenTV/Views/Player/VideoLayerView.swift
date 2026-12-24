import SwiftUI
import AVFoundation
import AVKit

final class PlayerContainerView: UIView {
    override static var layerClass: AnyClass { AVPlayerLayer.self }
    var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
}

struct VideoLayerView: UIViewRepresentable {
    let player: AVPlayer
    let videoGravity: AVLayerVideoGravity
    @Binding var isPiPActive: Bool
    let autoPiP: Bool
    let onPiPControllerReady: (AVPictureInPictureController?) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(isPiPActive: $isPiPActive)
    }

    func makeUIView(context: Context) -> PlayerContainerView {
        let view = PlayerContainerView()
        view.backgroundColor = .black
        view.playerLayer.player = player
        view.playerLayer.videoGravity = videoGravity

        if AVPictureInPictureController.isPictureInPictureSupported(),
           let pip = AVPictureInPictureController(playerLayer: view.playerLayer) {
            pip.delegate = context.coordinator
            pip.canStartPictureInPictureAutomaticallyFromInline = autoPiP
            context.coordinator.pipController = pip
            DispatchQueue.main.async {
                onPiPControllerReady(pip)
            }
        } else {
            DispatchQueue.main.async {
                onPiPControllerReady(nil)
            }
        }
        return view
    }

    func updateUIView(_ uiView: PlayerContainerView, context: Context) {
        uiView.playerLayer.player = player
        uiView.playerLayer.videoGravity = videoGravity
        context.coordinator.pipController?.canStartPictureInPictureAutomaticallyFromInline = autoPiP
    }

    final class Coordinator: NSObject, AVPictureInPictureControllerDelegate {
        @Binding var isPiPActive: Bool
        var pipController: AVPictureInPictureController?

        init(isPiPActive: Binding<Bool>) {
            _isPiPActive = isPiPActive
        }

        func pictureInPictureControllerDidStartPictureInPicture(_ pictureInPictureController: AVPictureInPictureController) {
            isPiPActive = true
        }

        func pictureInPictureControllerDidStopPictureInPicture(_ pictureInPictureController: AVPictureInPictureController) {
            isPiPActive = false
        }
    }
}

struct AirPlayButton: UIViewRepresentable {
    func makeUIView(context: Context) -> AVRoutePickerView {
        let picker = AVRoutePickerView()
        picker.tintColor = .white
        picker.activeTintColor = UIColor.systemCyan
        picker.prioritizesVideoDevices = true
        return picker
    }

    func updateUIView(_ uiView: AVRoutePickerView, context: Context) {}
}
