#pragma once

#include <array>
#include <cstddef>
#include <memory>
#include <span>
#include <string_view>

#include <lam/ecs/world.h>
#include <lam/three/scene.h>

namespace lam::three {

struct Rgb {
    std::uint8_t r = 255;
    std::uint8_t g = 255;
    std::uint8_t b = 255;
};

struct Rgba {
    std::uint8_t r, g, b, a;
};

struct MeshId { std::uint32_t value = 0; };
struct TextureId { std::uint32_t value = 0; };

struct Material {
    Rgb tint{};
    TextureId texture{};
    float emission = 0; // 0 = fully lit, 1 = full tint even in shadow
    float uv_repeat = 1;
    float sheen = 0;
    TextureId normal{};
    TextureId orm{}; // Occlusion, roughness, metallic in RGB.
    float metallic=0.f, roughness=.7f;
};

struct MeshInstance {
    MeshId mesh;
    Material material;
    bool visible = true;
    bool detail = false;
    bool shadow = false;
    int interior_id = -1;
    int interior_floor = 0;
    float echo_enemy = 0;
};

struct SurfacePulse {
    Vec3 origin{};
    float radius=0;
    float strength=0;
};

struct AccentLight {
    Vec3 position;
    Rgb tint;
    float radius=0.f, energy=0.f;
};

struct Atmosphere {
    Rgb fog{12, 16, 31};
    Vec3 toward_light{-0.5f, 0.8f, 0.35f};
    float ambient = 0.50f;
    float fog_start = 16;
    float fog_end = 88;
    bool night_sky = false;
    bool low_detail = false;
    int interior_id = -1;
    int interior_floor = 0;
    SurfacePulse pulse{};
    bool use_render_target=false;
    bool surface_detail=false;
    std::array<AccentLight,4> accents{};
};

struct RenderStats {
    std::size_t meshes = 0;
    std::size_t triangles = 0;
    std::size_t culled = 0;
};

// Main-thread renderer, scoped to one native window. Meshes are CPU-owned triangle lists.
// Textures are cached by name or path and released before the application's platform shuts down.
class Renderer {
public:
    Renderer();
    ~Renderer();
    Renderer(const Renderer &) = delete;
    Renderer &operator=(const Renderer &) = delete;

    MeshId add_mesh(std::span<const Vertex> triangles,float minimum_radius=0);
    // The returned view is valid until a mesh is added or released. Keep edits within the original bounds.
    std::span<Vertex> mesh_vertices(MeshId mesh);
    bool update_mesh(MeshId mesh,std::span<const Vertex> triangles);
    void release_mesh(MeshId mesh);
    TextureId checker_texture(std::string_view name, Rgb a, Rgb b);
    TextureId upload_texture(std::string_view name, int width, int height, std::span<const Rgba> pixels);
    TextureId load_texture(std::string_view path);
    TextureId load_texture(std::string_view name,std::string_view extension,std::span<const unsigned char> encoded);
    void release_textures();

    RenderStats draw(World &world, const PerspectiveView &view, const Atmosphere &atmosphere,
                     bool axes = false) const;

private:
    struct Resources;
    std::unique_ptr<Resources> resources_;
};

} // namespace lam::three
