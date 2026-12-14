#pragma once

#include <cstddef>
#include <memory>
#include <string_view>

#include <lam/ecs/world.h>
#include <lam/three/scene.h>

namespace lam::three {

struct Rgb {
    std::uint8_t r = 255;
    std::uint8_t g = 255;
    std::uint8_t b = 255;
};

struct MeshId { std::uint32_t value = 0; };
struct TextureId { std::uint32_t value = 0; };

struct Material {
    Rgb tint{};
    TextureId texture{};
    float emission = 0; // 0 = fully lit, 1 = full tint even in shadow
    float uv_repeat = 1;
};

struct MeshInstance {
    MeshId mesh;
    Material material;
    bool visible = true;
};

struct Atmosphere {
    Rgb fog{12, 16, 31};
    Vec3 toward_light{-0.5f, 0.8f, 0.35f};
    float ambient = 0.50f;
    float fog_start = 16;
    float fog_end = 88;
};

struct RenderStats {
    std::size_t meshes = 0;
    std::size_t triangles = 0;
};

// Main-thread renderer, scoped to one native window. Meshes are CPU-owned triangle lists.
// Textures are cached by name or path and released before the application's platform shuts down.
class Renderer {
public:
    Renderer();
    ~Renderer();
    Renderer(const Renderer &) = delete;
    Renderer &operator=(const Renderer &) = delete;

    MeshId add_mesh(std::span<const Vertex> triangles);
    TextureId checker_texture(std::string_view name, Rgb a, Rgb b);
    TextureId load_texture(std::string_view path);
    void release_textures();

    RenderStats draw(World &world, const PerspectiveView &view, const Atmosphere &atmosphere,
                     bool axes = false) const;

private:
    struct Resources;
    std::unique_ptr<Resources> resources_;
};

} // namespace lam::three
