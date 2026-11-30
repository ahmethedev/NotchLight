import AppKit
import MetalKit

struct LightParams: Equatable {
    enum Shape: Equatable {
        /// A band along the window edges that fades towards the centre.
        case ring
        /// A rounded block hanging from the top-centre that fades outwards.
        case notch
    }

    var shape: Shape
    /// Linear extended-sRGB colour with the intensity already applied.
    /// Components above 1.0 are drawn brighter than SDR white on EDR displays.
    var color: SIMD3<Float>
    var thickness: CGFloat = 0
    var softness: CGFloat = 0
    var radius: CGFloat = 0
    var boxSize: CGSize = .zero
}

/// Draws the light with a tiny Metal shader into an EDR-capable layer, so the
/// light can go past the normal white level on XDR/EDR displays.
final class LightView: MTKView {
    var params: LightParams {
        didSet { if params != oldValue { needsDisplay = true } }
    }

    private let commandQueue: MTLCommandQueue
    private let pipeline: MTLRenderPipelineState

    init?(params: LightParams) {
        guard let device = MTLCreateSystemDefaultDevice(),
              let queue = device.makeCommandQueue(),
              let pipeline = Self.makePipeline(device: device) else { return nil }
        self.params = params
        self.commandQueue = queue
        self.pipeline = pipeline
        super.init(frame: .zero, device: device)

        wantsLayer = true
        colorPixelFormat = .rgba16Float
        colorspace = CGColorSpace(name: CGColorSpace.extendedLinearSRGB)
        clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
        framebufferOnly = true
        isPaused = true
        enableSetNeedsDisplay = true
        layer?.isOpaque = false
        (layer as? CAMetalLayer)?.wantsExtendedDynamicRangeContent = true
    }

    required init(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func draw(_ dirtyRect: NSRect) {
        guard bounds.width > 0, bounds.height > 0,
              let pass = currentRenderPassDescriptor,
              let drawable = currentDrawable,
              let buffer = commandQueue.makeCommandBuffer(),
              let encoder = buffer.makeRenderCommandEncoder(descriptor: pass) else { return }

        // The shader works in drawable pixels.
        let scale = Float(drawableSize.width / bounds.width)
        var uniforms: [Float] = [
            params.color.x, params.color.y, params.color.z,
            params.shape == .ring ? 0 : 1,
            Float(drawableSize.width), Float(drawableSize.height),
            Float(params.thickness) * scale,
            Float(params.softness) * scale,
            Float(params.radius) * scale,
            Float(params.boxSize.width) * scale,
            Float(params.boxSize.height) * scale,
            0,
        ]

        encoder.setRenderPipelineState(pipeline)
        encoder.setFragmentBytes(&uniforms, length: MemoryLayout<Float>.stride * uniforms.count, index: 0)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        encoder.endEncoding()
        buffer.present(drawable)
        buffer.commit()
    }

    private static func makePipeline(device: MTLDevice) -> MTLRenderPipelineState? {
        do {
            let library = try device.makeLibrary(source: shaderSource, options: nil)
            let descriptor = MTLRenderPipelineDescriptor()
            descriptor.vertexFunction = library.makeFunction(name: "light_vertex")
            descriptor.fragmentFunction = library.makeFunction(name: "light_fragment")
            descriptor.colorAttachments[0].pixelFormat = .rgba16Float
            return try device.makeRenderPipelineState(descriptor: descriptor)
        } catch {
            NSLog("NotchLight: could not build the light shader: \(error)")
            return nil
        }
    }

    private static let shaderSource = """
    #include <metal_stdlib>
    using namespace metal;

    struct VertexOut { float4 position [[position]]; };

    // One triangle that covers the whole viewport.
    vertex VertexOut light_vertex(uint vid [[vertex_id]]) {
        float2 pts[3] = { float2(-1.0, -1.0), float2(3.0, -1.0), float2(-1.0, 3.0) };
        VertexOut out;
        out.position = float4(pts[vid], 0.0, 1.0);
        return out;
    }

    // Must match the Float array built in LightView.draw(_:).
    struct LightUniforms {
        float r, g, b;
        float shape;            // 0 = ring, 1 = notch
        float width, height;    // drawable size (px)
        float thickness;        // ring band (px)
        float softness;         // fade length (px)
        float radius;           // corner radius (px)
        float boxWidth, boxHeight;
        float pad;
    };

    static float roundedBoxSDF(float2 p, float2 halfSize, float r) {
        float2 q = abs(p) - halfSize + r;
        return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
    }

    fragment float4 light_fragment(VertexOut in [[stage_in]],
                                   constant LightUniforms& u [[buffer(0)]]) {
        float2 p = in.position.xy;   // origin top-left
        float alpha;

        if (u.shape < 0.5) {
            // Ring: lit outside an inner rounded box, fading inwards.
            float2 size = float2(u.width, u.height);
            float2 halfSize = max(size * 0.5 - u.thickness, float2(0.5));
            float r = min(u.radius, min(halfSize.x, halfSize.y));
            float d = roundedBoxSDF(p - size * 0.5, halfSize, r);
            alpha = u.softness > 0.5 ? smoothstep(-u.softness, 0.0, d) : step(0.0, d);
        } else {
            // Notch: a box flush with the top edge (its top corners sit above
            // the window), rounded at the bottom, fading outwards.
            float ext = u.radius + 2.0;
            float2 halfSize = float2(u.boxWidth * 0.5, (u.boxHeight + ext) * 0.5);
            float2 center = float2(u.width * 0.5, (u.boxHeight - ext) * 0.5);
            float r = min(u.radius, min(halfSize.x, halfSize.y));
            float d = roundedBoxSDF(p - center, halfSize, r);
            alpha = u.softness > 0.5 ? 1.0 - smoothstep(0.0, u.softness, d) : step(d, 0.0);
        }

        return float4(float3(u.r, u.g, u.b) * alpha, alpha);
    }
    """
}
