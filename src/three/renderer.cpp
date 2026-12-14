#include <lam/three/renderer.h>

#include <algorithm>
#include <cmath>
#include <string>
#include <vector>

#include <raylib.h>
#include <rlgl.h>

namespace lam::three {
namespace {

::Color color(Rgb value) { return {value.r, value.g, value.b, 255}; }
Vector3 native(Vec3 v) { return {v.x, v.y, v.z}; }
Vec3 scaled(Vec3 a, Vec3 b) { return {a.x * b.x, a.y * b.y, a.z * b.z}; }

struct Basis {
    Vec3 x;
    Vec3 y;
    Vec3 z;
    Vec3 operator()(Vec3 value) const { return x * value.x + y * value.y + z * value.z; }
};

Rgb shade(Rgb tint, float illumination, Rgb fog, float fog_amount) {
    const auto channel = [illumination, fog_amount](std::uint8_t surface, std::uint8_t air) {
        return static_cast<std::uint8_t>(std::lerp(surface * illumination, static_cast<float>(air), fog_amount));
    };
    return {channel(tint.r, fog.r), channel(tint.g, fog.g), channel(tint.b, fog.b)};
}

void draw_axes() {
    rlBegin(RL_LINES);
    const auto axis = [](Vec3 end, Rgb tint) {
        rlColor4ub(tint.r, tint.g, tint.b, 255);
        rlVertex3f(0, 0.06f, 0);
        rlVertex3f(end.x, end.y, end.z);
    };
    axis({2, 0.06f, 0}, {255, 106, 117});
    axis({0, 2, 0}, {97, 236, 142});
    axis({0, 0.06f, 2}, {86, 168, 255});
    rlEnd();
}

} // namespace

struct Renderer::Resources {
    struct TextureEntry {
        std::string name;
        Texture2D texture;
    };

    std::vector<std::vector<Vertex>> meshes;
    std::vector<TextureEntry> textures;

    TextureId find(std::string_view name) const {
        const auto found = std::ranges::find(textures, name, &TextureEntry::name);
        if (found == textures.end()) return {};
        return {static_cast<std::uint32_t>(found - textures.begin() + 1)};
    }

    TextureId store(std::string_view name, Texture2D texture) {
        if (!IsTextureValid(texture)) return {};
        SetTextureWrap(texture, TEXTURE_WRAP_REPEAT);
        textures.push_back({std::string(name), texture});
        return {static_cast<std::uint32_t>(textures.size())};
    }
};

Renderer::Renderer() : resources_(std::make_unique<Resources>()) {}
Renderer::~Renderer() { release_textures(); }

MeshId Renderer::add_mesh(std::span<const Vertex> triangles) {
    if (triangles.empty() || triangles.size() % 3 != 0) return {};
    resources_->meshes.emplace_back(triangles.begin(), triangles.end());
    return {static_cast<std::uint32_t>(resources_->meshes.size())};
}

TextureId Renderer::checker_texture(std::string_view name, Rgb a, Rgb b) {
    if (const auto existing = resources_->find(name); existing.value) return existing;
    if (!IsWindowReady()) return {};
    Image image = GenImageChecked(64, 64, 4, 4, color(a), color(b));
    const Texture2D texture = LoadTextureFromImage(image);
    UnloadImage(image);
    return resources_->store(name, texture);
}

TextureId Renderer::load_texture(std::string_view path) {
    if (const auto existing = resources_->find(path); existing.value) return existing;
    if (!IsWindowReady()) return {};
    return resources_->store(path, LoadTexture(std::string(path).c_str()));
}

void Renderer::release_textures() {
    if (IsWindowReady()) {
        for (const auto &entry : resources_->textures) UnloadTexture(entry.texture);
    }
    resources_->textures.clear();
}

RenderStats Renderer::draw(World &world, const PerspectiveView &view, const Atmosphere &atmosphere,
                           bool axes) const {
    RenderStats stats;
    ClearBackground(color(atmosphere.fog));
    BeginMode3D({native(view.eye), native(view.target), {0, 1, 0}, view.vertical_fov, CAMERA_PERSPECTIVE});
    const Vec3 light = normalized(atmosphere.toward_light);
    const float ambient = std::clamp(atmosphere.ambient, 0.0f, 1.0f);
    const float fog_range = std::max(0.001f, atmosphere.fog_end - atmosphere.fog_start);
    for (auto [entity, transform, instance] : world.view<Transform3D, MeshInstance>()) {
        (void)entity;
        if (!instance.visible || instance.mesh.value == 0 || instance.mesh.value > resources_->meshes.size())
            continue;
        if (transform.scale.x <= 0 || transform.scale.y <= 0 || transform.scale.z <= 0) continue;

        const Material &material = instance.material;
        const unsigned int texture = material.texture.value > 0 && material.texture.value <= resources_->textures.size()
                                    ? resources_->textures[material.texture.value - 1].texture.id
                                    : rlGetTextureIdDefault();
        const auto &vertices = resources_->meshes[instance.mesh.value - 1];
        const Basis basis{rotate({1, 0, 0}, transform.rotation), rotate({0, 1, 0}, transform.rotation),
                          rotate({0, 0, 1}, transform.rotation)};
        const Vec3 inv_scale{1.0f / transform.scale.x, 1.0f / transform.scale.y, 1.0f / transform.scale.z};
        const float emission = std::clamp(material.emission, 0.0f, 1.0f);

        constexpr std::size_t batch_size = 768; // multiple of three, below raylib's default batch capacity
        for (std::size_t start = 0; start < vertices.size(); start += batch_size) {
            const auto count = std::min(batch_size, vertices.size() - start);
            rlCheckRenderBatchLimit(static_cast<int>(count) + 4);
            rlBegin(RL_TRIANGLES);
            rlSetTexture(texture);
            for (const Vertex &vertex : std::span(vertices).subspan(start, count)) {
                const Vec3 position = transform.position + basis(scaled(vertex.position, transform.scale));
                const Vec3 normal = normalized(basis(scaled(vertex.normal, inv_scale)));
                const Vec3 distance = position - view.eye;
                const float fog = std::clamp((std::sqrt(dot(distance, distance)) - atmosphere.fog_start) / fog_range,
                                             0.0f, 1.0f);
                const float diffuse = std::max(0.0f, dot(normal, light));
                const float intensity = std::lerp(std::lerp(ambient, 1.0f, diffuse), 1.0f, emission);
                const Rgb lit = shade(material.tint, intensity, atmosphere.fog, fog);
                rlColor4ub(lit.r, lit.g, lit.b, 255);
                rlTexCoord2f(vertex.u * material.uv_repeat, vertex.v * material.uv_repeat);
                rlVertex3f(position.x, position.y, position.z);
            }
            rlEnd();
        }
        ++stats.meshes;
        stats.triangles += vertices.size() / 3;
    }
    if (axes) {
        rlSetTexture(rlGetTextureIdDefault());
        draw_axes();
    }
    EndMode3D();
    return stats;
}

} // namespace lam::three
