//
//  OrbRenderer.swift
//  IconRenderingTestClaude
//

import MetalKit
import simd

/// What the orb is currently representing.
enum OrbState: String, CaseIterable, Identifiable {
    /// Resting pillow logo. Clear glass, can be spun and settles back.
    case logo
    /// Pillow logo with a busy, colored interior (guiding a thinking chain).
    case thinking
    /// Morphed into a spinning orb for long running tasks.
    case orb
    /// Resting pillow logo with a red rim, shown for private tabs.
    /// Behaves like `logo` (settles and pauses), only the colors differ.
    case `private`

    var id: String { rawValue }

    /// True for the calm logo states that settle back and stop drawing.
    var isResting: Bool {
        self == .logo || self == .private
    }
}

/// Orb colors: three linear-ish RGB colors that drive the swirl and rim.
/// `restColors` show while the logo is idle, `busyColors` while thinking or
/// in orb form. The renderer fades between them.
struct OrbPalette: Equatable {
    let restColors: [SIMD4<Float>]
    let busyColors: [SIMD4<Float>]
    let privateColors: [SIMD4<Float>]

    func colors(for state: OrbState) -> [SIMD4<Float>] {
        switch state {
        case .logo: restColors
        case .private: privateColors
        case .thinking, .orb: busyColors
        }
    }

    /// Pillow blues with a gold accent at rest, blue-green lagoon while busy.
    static let comfyPortal = OrbPalette(
        restColors: [[0.20, 0.33, 0.62, 1], [0.55, 0.75, 0.98, 1], [0.98, 0.74, 0.28, 1]],
        busyColors: [[0.06, 0.30, 0.62, 1], [0.12, 0.74, 0.62, 1], [0.58, 0.96, 0.84, 1]],
        /// Deep and bright reds so the glass rim reads as a red border.
        privateColors: [[0.62, 0.06, 0.08, 1], [0.95, 0.22, 0.24, 1], [1.00, 0.55, 0.50, 1]]
    )

    /// Private tabs: red at rest, a rose (deep red, coral, pink) swirl while busy.
    static let comfyPortalPrivate = OrbPalette(
        restColors: comfyPortal.restColors,
        busyColors: [[0.60, 0.05, 0.10, 1], [1.00, 0.38, 0.40, 1], [1.00, 0.75, 0.80, 1]],
        privateColors: comfyPortal.privateColors
    )
}

/// Uniform block shared with OrbShaders.metal. Field order must match `OrbUniforms` there.
struct OrbUniforms {
    var objectFromWorld: simd_float4x4
    var resolution: SIMD2<Float>
    var time: Float
    var morph: Float
    var thinking: Float
    var padding0: Float = 0
    var padding1: Float = 0
    var padding2: Float = 0
    var colorA: SIMD4<Float>
    var colorB: SIMD4<Float>
    var colorC: SIMD4<Float>
}

/// Owns the Metal pipeline and all of the orb's motion.
///
/// One renderer drives one `OrbMetalView`. The view is moved between surfaces
/// (new tab page, chat row) instead of being recreated, so spin, morph and
/// color state carry across the move.
final class OrbRenderer: NSObject {
    var state: OrbState = .logo {
        didSet { if state != oldValue { wake() } }
    }
    var palette: OrbPalette = .comfyPortal {
        didSet { if palette != oldValue { wake() } }
    }

    /// The view being drawn into. `OrbMetalView` sets this so the renderer can pause it.
    weak var view: MTKView?
    /// Whether the view's window is visible. `OrbMetalView` keeps this current.
    var isOnScreen = true {
        didSet {
            guard isOnScreen != oldValue else { return }
            if isOnScreen { wake() } else { updatePausedState() }
        }
    }
    /// True once the logo has come fully to rest and the view is paused.
    private var isIdle = false

    let device: MTLDevice
    private let commandQueue: MTLCommandQueue
    private let pipelineState: MTLRenderPipelineState

    // Rotation offset from the rest pose, in radians.
    private var yaw: Float = 0
    private var pitch: Float = 0
    private var yawVelocity: Float = 0
    private var pitchVelocity: Float = 0
    private var isDragging = false
    private var lastDragTime: CFTimeInterval = 0

    // Smoothed shader inputs.
    private var morph: Float = 0
    private var thinking: Float = 0
    private var displayedColors: [SIMD4<Float>] = OrbPalette.comfyPortal.restColors

    /// Shader clock. Only advances while drawing, so nothing jumps after a pause.
    private var elapsedTime: Float = 0
    private var lastFrameTime = CACurrentMediaTime()

    /// Resting pose: a three-quarter view tilted toward the viewer, like the app icon.
    private let restPose = simd_float4x4(simd_quatf(angle: -0.35, axis: [0, 1, 0]))
        * simd_float4x4(simd_quatf(angle: 0.28, axis: [1, 0, 0]))
        * simd_float4x4(simd_quatf(angle: -0.12, axis: [0, 0, 1]))

    init?(device: MTLDevice? = MTLCreateSystemDefaultDevice()) {
        guard let device,
              let commandQueue = device.makeCommandQueue(),
              let library = device.makeDefaultLibrary() else { return nil }

        let descriptor = MTLRenderPipelineDescriptor()
        descriptor.vertexFunction = library.makeFunction(name: "orbVertex")
        descriptor.fragmentFunction = library.makeFunction(name: "orbFragment")
        descriptor.colorAttachments[0].pixelFormat = .bgra8Unorm

        guard let pipelineState = try? device.makeRenderPipelineState(descriptor: descriptor) else { return nil }
        self.device = device
        self.commandQueue = commandQueue
        self.pipelineState = pipelineState
        super.init()
    }
}

// MARK: - Drag Interaction

extension OrbRenderer {
    func beginDrag() {
        isDragging = true
        yawVelocity = 0
        pitchVelocity = 0
        lastDragTime = CACurrentMediaTime()
        wake()
    }

    /// Rotates by a drag delta in points (y up). Also tracks velocity for the fling.
    func drag(byPoints delta: CGSize) {
        let sensitivity: Float = 0.012
        let yawDelta = Float(delta.width) * sensitivity
        let pitchDelta = Float(-delta.height) * sensitivity
        yaw += yawDelta
        pitch += pitchDelta

        let now = CACurrentMediaTime()
        let dt = Float(max(now - lastDragTime, 1.0 / 240.0))
        lastDragTime = now
        // Blend so one jittery event does not decide the fling speed.
        yawVelocity = yawVelocity * 0.6 + (yawDelta / dt) * 0.4
        pitchVelocity = pitchVelocity * 0.6 + (pitchDelta / dt) * 0.4
    }

    func endDrag() {
        isDragging = false
        // A pause before release should not fling.
        if CACurrentMediaTime() - lastDragTime > 0.08 {
            yawVelocity = 0
            pitchVelocity = 0
        }
        updatePausedState()
    }
}

// MARK: - Idle Pausing

extension OrbRenderer {
    /// Resumes drawing after an idle pause. Safe to call at any time.
    func wake() {
        isIdle = false
        updatePausedState()
    }

    /// Pauses the view when idle or hidden, and picks the frame rate:
    /// 120 fps for the resting logo and dragging, 60 fps for the slow thinking and orb swirl.
    private func updatePausedState() {
        guard let view else { return }
        let shouldPause = isIdle || !isOnScreen
        if view.isPaused != shouldPause {
            if !shouldPause {
                // Without this the first frame back would see a huge dt.
                lastFrameTime = CACurrentMediaTime()
            }
            view.isPaused = shouldPause
        }
        let framesPerSecond = (state.isResting || isDragging) ? 120 : 60
        if view.preferredFramesPerSecond != framesPerSecond {
            view.preferredFramesPerSecond = framesPerSecond
        }
    }

    /// Returns true once the logo has settled and nothing is moving any more.
    /// Snaps the last tiny bit of motion so the frozen frame is exact.
    private func snapToRestIfSettled() -> Bool {
        guard state.isResting, !isDragging else { return false }
        let fullTurn = 2 * Float.pi
        let yawTarget = (yaw / fullTurn).rounded() * fullTurn
        let pitchTarget = (pitch / fullTurn).rounded() * fullTurn
        let targetColors = palette.colors(for: state)
        let colorsSettled = zip(displayedColors, targetColors).allSatisfy { simd_reduce_max(abs($0 - $1)) < 0.002 }

        guard abs(yaw - yawTarget) < 0.0005, abs(pitch - pitchTarget) < 0.0005,
              abs(yawVelocity) < 0.002, abs(pitchVelocity) < 0.002,
              morph < 0.001, thinking < 0.001, colorsSettled else { return false }

        // Full turns look identical, so wrap back to zero.
        yaw = 0
        pitch = 0
        yawVelocity = 0
        pitchVelocity = 0
        morph = 0
        thinking = 0
        displayedColors = targetColors
        return true
    }
}

// MARK: - Per Frame Simulation

extension OrbRenderer {
    /// Advances spin, settle-back, morph and palette by `dt` seconds.
    private func stepSimulation(dt: Float) {
        if !isDragging {
            if state == .orb {
                // Long running task: ease into a steady spin, keep it upright.
                let spinSpeed: Float = 1.8
                yawVelocity += (spinSpeed - yawVelocity) * (1 - exp(-dt * 2.0))
                pitchVelocity += (-60 * pitch - 12 * pitchVelocity) * dt
            } else {
                // Spring to the nearest full turn so a hard flick finishes its
                // rotation and still lands facing forward as the logo.
                let fullTurn = 2 * Float.pi
                let yawTarget = (yaw / fullTurn).rounded() * fullTurn
                let pitchTarget = (pitch / fullTurn).rounded() * fullTurn
                let stiffness: Float = 30
                let damping: Float = 7.5
                yawVelocity += (-stiffness * (yaw - yawTarget) - damping * yawVelocity) * dt
                pitchVelocity += (-stiffness * (pitch - pitchTarget) - damping * pitchVelocity) * dt
            }
            yaw += yawVelocity * dt
            pitch += pitchVelocity * dt
        }

        let morphTarget: Float = state == .orb ? 1 : 0
        let thinkingTarget: Float = state.isResting ? 0 : 1
        morph += (morphTarget - morph) * (1 - exp(-dt * 3.0))
        thinking += (thinkingTarget - thinking) * (1 - exp(-dt * 2.5))

        let targetColors = palette.colors(for: state)
        let colorBlend = 1 - exp(-dt * 4.0)
        for index in displayedColors.indices {
            displayedColors[index] += (targetColors[index] - displayedColors[index]) * colorBlend
        }
    }

    /// Object rotation for this frame, including a gentle idle sway while thinking.
    private func currentWorldFromObject(time: Float) -> simd_float4x4 {
        let sway = thinking * (1 - morph)
        let swayYaw = 0.18 * sway * sin(time * 0.9)
        let swayPitch = 0.08 * sway * sin(time * 1.3)
        return simd_float4x4(simd_quatf(angle: yaw + swayYaw, axis: [0, 1, 0]))
            * simd_float4x4(simd_quatf(angle: pitch + swayPitch, axis: [1, 0, 0]))
            * restPose
    }
}

// MARK: - MTKViewDelegate

extension OrbRenderer: MTKViewDelegate {
    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {
        // A paused view would otherwise show a stretched old frame.
        wake()
    }

    func draw(in view: MTKView) {
        let now = CACurrentMediaTime()
        let dt = Float(min(now - lastFrameTime, 1.0 / 30.0))
        lastFrameTime = now
        elapsedTime += dt
        stepSimulation(dt: dt)
        let reachedRest = snapToRestIfSettled()

        guard view.drawableSize.width > 0,
              let passDescriptor = view.currentRenderPassDescriptor,
              let drawable = view.currentDrawable,
              let commandBuffer = commandQueue.makeCommandBuffer(),
              let encoder = commandBuffer.makeRenderCommandEncoder(descriptor: passDescriptor) else { return }

        let time = elapsedTime
        // Rotation matrices are orthonormal, so the transpose is the inverse.
        var uniforms = OrbUniforms(
            objectFromWorld: currentWorldFromObject(time: time).transpose,
            resolution: [Float(view.drawableSize.width), Float(view.drawableSize.height)],
            time: time,
            morph: morph,
            thinking: thinking,
            colorA: displayedColors[0],
            colorB: displayedColors[1],
            colorC: displayedColors[2]
        )

        encoder.setRenderPipelineState(pipelineState)
        encoder.setFragmentBytes(&uniforms, length: MemoryLayout<OrbUniforms>.stride, index: 0)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        encoder.endEncoding()
        commandBuffer.present(drawable)
        commandBuffer.commit()

        if reachedRest {
            isIdle = true
            updatePausedState()
        }
    }
}
