#include <lam/three/renderer.h>

#include <algorithm>
#include <array>
#include <cmath>
#include <numbers>
#include <string>
#include <vector>

#include <raylib.h>
#include <rlgl.h>

namespace lam::three {
namespace {

::Color color(Rgb value) { return {value.r, value.g, value.b, 255}; }
Vector3 native(Vec3 v) { return {v.x, v.y, v.z}; }
Vec3 cross(Vec3 a, Vec3 b) {
    return {a.y*b.z-a.z*b.y, a.z*b.x-a.x*b.z, a.x*b.y-a.y*b.x};
}

void draw_sky(const Camera3D &camera, Vec3 eye, Vec3 forward, const Atmosphere &air) {
    const auto viewport=GetRenderWidth();
    const auto viewport_height=GetRenderHeight();
    const int width = air.use_render_target ? viewport:GetScreenWidth();
    const int height = air.use_render_target ? viewport_height:GetScreenHeight();
    const int horizon=height*2/3;
    DrawRectangleGradientV(0,0,width,horizon,{5,9,25,255},{25,30,54,255});
    DrawRectangleGradientV(0,horizon,width,height-horizon,{25,30,54,255},color(air.fog));
    const Vec3 moon = normalized(Vec3{-0.36f, 0.49f, -0.89f});
    if (dot(forward, moon) > 0.1f) {
        const auto p = GetWorldToScreenEx(native(eye + moon * 100), camera,width,height);
        if (!air.low_detail) DrawCircleGradient(p,71,{133,156,234,101},{104,158,222,0});
        DrawCircleGradient(p, 48,{135,166,225,80},{112,145,221,0});
        DrawCircleV(p, 20, {214, 224, 249, 230});
        DrawCircleV({p.x + 5, p.y - 4}, 18, {42, 49, 83, 255});
    }
    static const auto stars=[] {
        std::array<Vec3,82> result{};
        std::uint32_t seed=14959;
        const auto next=[&seed] {
            seed=seed*1664525u+1013904223u;
            return static_cast<float>(seed>>16)/65535.f;
        };
        for (auto &star:result) {
            const float theta=next()*2.f*std::numbers::pi_v<float>;
            const float y=.12f+next()*.86f;
            const float ring=std::sqrt(1.f-y*y);
            star={std::cos(theta)*ring,y,std::sin(theta)*ring};
        }
        return result;
    }();
    for (int i=0;i<(air.low_detail ? 26:static_cast<int>(stars.size()));++i) {
        const auto star=stars[static_cast<std::size_t>(i)];
        if (dot(forward, star) < 0.35f) continue;
        const auto p = GetWorldToScreenEx(native(eye + star * 100), camera,width,height);
        DrawCircleV(p, i % 9 == 0 ? 1.6f : 0.9f, {188, 210, 249, 130});
    }
}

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
    Shader pulse_shader{};
    int pulse_center=-1, pulse_strength=-1;

    void init_pulse() {
        const bool es=rlGetVersion()==RL_OPENGL_ES_30;
        if (pulse_shader.id || (!es && rlGetVersion()!=RL_OPENGL_33)) return;
        constexpr auto vertex=R"(#version 330
            in vec3 vertexPosition;
            in vec2 vertexTexCoord;
            in vec4 vertexColor;
            uniform mat4 mvp;
            out vec2 uv;
            out vec4 shadeColor;
            out vec3 worldPosition;
            void main() {
                uv=vertexTexCoord;
                shadeColor=vertexColor;
                worldPosition=vertexPosition;
                gl_Position=mvp*vec4(vertexPosition,1.0);
            })";
        constexpr auto fragment=R"(#version 330
            in vec2 uv;
            in vec4 shadeColor;
            in vec3 worldPosition;
            uniform sampler2D texture0;
            uniform vec4 pulseCenter;
            uniform float pulseStrength;
            out vec4 finalColor;
            void main() {
                vec4 base=texture(texture0,uv)*shadeColor;
                float d=length(worldPosition-pulseCenter.xyz);
                float shell=1.0-smoothstep(0.04,1.1,abs(d-pulseCenter.w));
                float inside=1.0-smoothstep(pulseCenter.w-1.1,pulseCenter.w+0.15,d);
                float stripe=0.5+0.5*sin(20.0*worldPosition.y+sin(d*0.7)*0.6);
                vec3 cyan=vec3(0.14,0.87,0.94);
                finalColor=vec4(mix(base.rgb,cyan,pulseStrength*(0.42*shell+0.09*inside*stripe)),base.a);
            })";
        const auto glsl_es=[](std::string_view code) {
            return std::string("#version 300 es\nprecision highp float;\n")+std::string(code.substr(code.find('\n')+1));
        };
        if (es) {
            const auto es_vertex=glsl_es(vertex),es_fragment=glsl_es(fragment);
            pulse_shader=LoadShaderFromMemory(es_vertex.c_str(),es_fragment.c_str());
        } else pulse_shader=LoadShaderFromMemory(vertex,fragment);
        if (pulse_shader.id!=rlGetShaderIdDefault()) {
            pulse_center=GetShaderLocation(pulse_shader,"pulseCenter");
            pulse_strength=GetShaderLocation(pulse_shader,"pulseStrength");
        }
    }

    Shader surface_shader{};
    int normal_map=-1, orm_map=-1, surface_props=-1, sun=-1;
    bool surface_tried=false;
    void init_surface() {
        if (surface_tried) return;
        surface_tried=true;
        const bool es=rlGetVersion()==RL_OPENGL_ES_30;
        if (!es && rlGetVersion()!=RL_OPENGL_33) return;
        constexpr std::string_view vertex=R"(
            in vec3 vertexPosition;
            in vec3 vertexNormal;
            in vec2 vertexTexCoord;
            in vec4 vertexColor;
            uniform mat4 mvp;
            out vec3 worldPoint;
            out vec3 worldNormal;
            out vec2 uv;
            out vec4 color;
            void main() {
                worldPoint=vertexPosition;
                worldNormal=vertexNormal;
                uv=vertexTexCoord;
                color=vertexColor;
                gl_Position=mvp*vec4(vertexPosition,1.0);
            }
        )";
        constexpr std::string_view fragment=R"(
            in vec3 worldPoint;
            in vec3 worldNormal;
            in vec2 uv;
            in vec4 color;
            uniform sampler2D texture0;
            uniform sampler2D normalMap;
            uniform sampler2D ormMap;
            uniform vec4 surfaceProps;
            uniform vec3 sunDirection;
            out vec4 finalColor;
            void main() {
                vec4 base=texture(texture0,uv)*color;
                vec3 n=normalize(worldNormal);
                vec3 shading=n;
                if (surfaceProps.z>0.5) {
                    vec3 dx=dFdx(worldPoint),dy=dFdy(worldPoint);
                    vec2 ux=dFdx(uv),uy=dFdy(uv);
                    vec3 tangent=cross(dy,n)*ux.x+cross(n,dx)*uy.x;
                    vec3 bitangent=cross(dy,n)*ux.y+cross(n,dx)*uy.y;
                    float scale=inversesqrt(max(max(dot(tangent,tangent),dot(bitangent,bitangent)),1e-8));
                    vec3 mapped=texture(normalMap,uv).rgb*2.0-1.0;
                    shading=normalize(n+0.63*scale*(tangent*mapped.x+bitangent*mapped.y));
                }
                vec3 orm=surfaceProps.w>0.5 ? texture(ormMap,uv).rgb : vec3(1.0,surfaceProps.y,surfaceProps.x);
                float relief=clamp(dot(shading,sunDirection)-dot(n,sunDirection),-0.65,0.65);
                float shine=(1.0-orm.g)*orm.b;
                finalColor=vec4(base.rgb*(0.91+0.09*orm.r+relief*(0.37+0.18*shine)),base.a);
            }
        )";
        const std::string header=es ? "#version 300 es\nprecision highp float;\n":"#version 330\n";
        const auto vs=header+std::string(vertex), fs=header+std::string(fragment);
        surface_shader=LoadShaderFromMemory(vs.c_str(),fs.c_str());
        if (!surface_shader.id || surface_shader.id==rlGetShaderIdDefault()) return;
        normal_map=GetShaderLocation(surface_shader,"normalMap");
        orm_map=GetShaderLocation(surface_shader,"ormMap");
        surface_props=GetShaderLocation(surface_shader,"surfaceProps");
        sun=GetShaderLocation(surface_shader,"sunDirection");
    }

    struct TextureEntry {
        std::string name;
        Texture2D texture;
    };

    struct Mesh { std::vector<Vertex> vertices; float radius = 0; };
    std::vector<Mesh> meshes;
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

MeshId Renderer::add_mesh(std::span<const Vertex> triangles,float minimum_radius) {
    if (triangles.empty() || triangles.size() % 3 != 0) return {};
    float squared = 0;
    for (const auto &v : triangles) squared = std::max(squared, dot(v.position, v.position));
    resources_->meshes.push_back({{triangles.begin(), triangles.end()}, std::max(minimum_radius,std::sqrt(squared))});
    return {static_cast<std::uint32_t>(resources_->meshes.size())};
}

std::span<Vertex> Renderer::mesh_vertices(MeshId mesh) {
    if (!mesh.value || mesh.value>resources_->meshes.size()) return {};
    return resources_->meshes[mesh.value-1].vertices;
}

bool Renderer::update_mesh(MeshId mesh,std::span<const Vertex> triangles) {
    if (!mesh.value || mesh.value>resources_->meshes.size()) return false;
    auto &destination=resources_->meshes[mesh.value-1].vertices;
    if (destination.size()!=triangles.size()) return false;
    std::ranges::copy(triangles,destination.begin());
    return true;
}

void Renderer::release_mesh(MeshId mesh) {
    if (mesh.value && mesh.value<=resources_->meshes.size()) resources_->meshes[mesh.value-1]={};
}

TextureId Renderer::checker_texture(std::string_view name, Rgb a, Rgb b) {
    if (const auto existing = resources_->find(name); existing.value) return existing;
    if (!IsWindowReady()) return {};
    Image image = GenImageChecked(64, 64, 4, 4, color(a), color(b));
    const Texture2D texture = LoadTextureFromImage(image);
    UnloadImage(image);
    return resources_->store(name, texture);
}

TextureId Renderer::upload_texture(std::string_view name, int width, int height, std::span<const Rgba> pixels) {
    if (const auto existing = resources_->find(name); existing.value) return existing;
    if (!IsWindowReady() || width <= 0 || height <= 0 ||
        pixels.size() != static_cast<std::size_t>(width) * static_cast<std::size_t>(height)) return {};
    static_assert(sizeof(Rgba) == 4);
    // Raylib's upload function reads the supplied image pixels synchronously.
    Image image{const_cast<Rgba *>(pixels.data()), width, height, 1, PIXELFORMAT_UNCOMPRESSED_R8G8B8A8};
    const auto id = resources_->store(name, LoadTextureFromImage(image));
    if (id.value) {
        auto &texture = resources_->textures[id.value - 1].texture;
        GenTextureMipmaps(&texture);
        SetTextureFilter(texture, TEXTURE_FILTER_TRILINEAR);
    }
    return id;
}

TextureId Renderer::load_texture(std::string_view path) {
    if (const auto existing = resources_->find(path); existing.value) return existing;
    if (!IsWindowReady()) return {};
    return resources_->store(path, LoadTexture(std::string(path).c_str()));
}

TextureId Renderer::load_texture(std::string_view name,std::string_view extension,std::span<const unsigned char> encoded) {
    if (const auto existing=resources_->find(name); existing.value) return existing;
    if (!IsWindowReady() || encoded.empty() || encoded.size()>2*1024*1024 ||
        (extension!=".png" && extension!=".jpg")) return {};
    const auto image=LoadImageFromMemory(std::string(extension).c_str(),encoded.data(),static_cast<int>(encoded.size()));
    if (!IsImageValid(image)) return {};
    TextureId id{};
    if (image.width<=2048 && image.height<=2048)
        id=resources_->store(name,LoadTextureFromImage(image));
    UnloadImage(image);
    if (id.value) {
        auto &texture=resources_->textures[id.value-1].texture;
        GenTextureMipmaps(&texture);
        SetTextureFilter(texture,TEXTURE_FILTER_TRILINEAR);
    }
    return id;
}

void Renderer::release_textures() {
    if (IsWindowReady()) {
        if (resources_->pulse_shader.id && resources_->pulse_shader.id!=rlGetShaderIdDefault())
            UnloadShader(resources_->pulse_shader);
        if (resources_->surface_shader.id && resources_->surface_shader.id!=rlGetShaderIdDefault())
            UnloadShader(resources_->surface_shader);
        for (const auto &entry : resources_->textures) UnloadTexture(entry.texture);
    }
    resources_->surface_shader={};
    resources_->surface_tried=false;
    resources_->surface_props=-1;
    resources_->pulse_shader={};
    resources_->pulse_center=-1;
    resources_->textures.clear();
}

RenderStats Renderer::draw(World &world, const PerspectiveView &view, const Atmosphere &atmosphere,
                           bool axes) const {
    RenderStats stats;
    ClearBackground(color(atmosphere.fog));
    const Camera3D camera{native(view.eye), native(view.target), {0, 1, 0}, view.vertical_fov, CAMERA_PERSPECTIVE};
    const Vec3 forward = normalized(view.target - view.eye);
    const Vec3 right = normalized(cross(forward, {0, 1, 0}));
    const Vec3 up = cross(right, forward);
    if (atmosphere.night_sky) draw_sky(camera, view.eye, forward, atmosphere);
    BeginMode3D(camera);
    const float vertical = std::tan(view.vertical_fov * std::numbers::pi_v<float> / 360.0f);
    const float horizontal = vertical * static_cast<float>(GetScreenWidth()) /
                             static_cast<float>(std::max(1, GetScreenHeight()));
    const float side_padding = std::sqrt(1 + horizontal * horizontal);
    const float vertical_padding = std::sqrt(1 + vertical * vertical);
    const Vec3 light = normalized(atmosphere.toward_light);
    const float ambient = std::clamp(atmosphere.ambient, 0.0f, 1.0f);
    const float fog_range = std::max(0.001f, atmosphere.fog_end - atmosphere.fog_start);
    bool use_pulse=false;
    if (atmosphere.surface_detail && !atmosphere.low_detail) resources_->init_surface();
    const auto pass = [&](bool shadows) {
        for (auto [entity, transform, instance] : world.view<Transform3D, MeshInstance>()) {
            (void)entity;
            if (!instance.visible || instance.mesh.value == 0 || instance.mesh.value > resources_->meshes.size())
                continue;
            if (transform.scale.x <= 0 || transform.scale.y <= 0 || transform.scale.z <= 0) continue;

            if (instance.shadow != shadows) continue;
            const auto &mesh = resources_->meshes[instance.mesh.value - 1];
            if (mesh.vertices.empty()) continue;
            const float radius = mesh.radius * std::max({transform.scale.x, transform.scale.y, transform.scale.z});
            const Vec3 offset = transform.position - view.eye;
            const float depth = dot(offset, forward);
            const bool hidden_room = instance.detail && instance.interior_id >= 0 &&
                (atmosphere.interior_id == instance.interior_id ?
                   atmosphere.interior_floor != instance.interior_floor :
                   atmosphere.interior_id >= 0 || depth-radius > 34.f);
            if (hidden_room || (atmosphere.low_detail && instance.detail) || depth + radius < 0.01f ||
                depth - radius > atmosphere.fog_end + 28.0f ||
                std::abs(dot(offset, right)) > depth * horizontal + radius * side_padding ||
                std::abs(dot(offset, up)) > depth * vertical + radius * vertical_padding) {
                ++stats.culled;
                continue;
            }

            const Material &material = instance.material;
            const unsigned int texture = material.texture.value > 0 && material.texture.value <= resources_->textures.size()
                                        ? resources_->textures[material.texture.value - 1].texture.id
                                        : rlGetTextureIdDefault();
            const auto &vertices = mesh.vertices;
            const auto valid_texture=[&](TextureId id) { return id.value>0 && id.value<=resources_->textures.size(); };
            const bool has_normal=valid_texture(material.normal), has_orm=valid_texture(material.orm);
            const bool detail_shader=atmosphere.surface_detail && !atmosphere.low_detail && !shadows && !use_pulse &&
                depth<36.f && resources_->surface_props>=0 && (has_normal || has_orm);
            if (detail_shader) {
                BeginShaderMode(resources_->surface_shader);
                const float props[]{material.metallic,material.roughness,has_normal ? 1.f:0.f,has_orm ? 1.f:0.f};
                const float direction[]{light.x,light.y,light.z};
                SetShaderValue(resources_->surface_shader,resources_->surface_props,props,SHADER_UNIFORM_VEC4);
                SetShaderValue(resources_->surface_shader,resources_->sun,direction,SHADER_UNIFORM_VEC3);

            }
            const float sheen=atmosphere.low_detail ? 0.f:material.sheen;
            const Vec3 reflection=sheen>0 ? normalized(light-normalized(offset)):Vec3{};
            const Basis basis{rotate({1, 0, 0}, transform.rotation), rotate({0, 1, 0}, transform.rotation),
                              rotate({0, 0, 1}, transform.rotation)};
            const Vec3 inv_scale{1.0f / transform.scale.x, 1.0f / transform.scale.y, 1.0f / transform.scale.z};
            const float echo=std::clamp(instance.echo_enemy,0.f,1.f);
            const float emission = std::max(echo,std::clamp(material.emission, 0.0f, 1.0f));
            const auto mix=[echo](std::uint8_t original,float red) {
                return static_cast<std::uint8_t>(std::lerp(static_cast<float>(original),red,echo));
            };
            const auto tint=echo>0 ? Rgb{mix(material.tint.r,241),mix(material.tint.g,50),mix(material.tint.b,75)}:material.tint;

            const bool cheap_fog=atmosphere.low_detail && radius<2.f;
            const float center_fog=cheap_fog ?
                std::clamp((std::sqrt(dot(offset,offset))-atmosphere.fog_start)/fog_range,0.f,1.f):0.f;
            Vec3 accent{};
            if (!shadows) for (const auto &local:atmosphere.accents) if (local.radius>0) {
                const Vec3 v=local.position-transform.position;
                const float fraction=std::clamp(1.f-std::sqrt(dot(v,v))/local.radius,0.f,1.f);
                const float gain=fraction*fraction*local.energy;
                accent=accent+Vec3{static_cast<float>(local.tint.r),static_cast<float>(local.tint.g),
                                   static_cast<float>(local.tint.b)}*gain;
            }
            const auto spill=[](std::uint8_t c,float accent_value,float fog) {
                return static_cast<std::uint8_t>(std::clamp(static_cast<float>(c)+accent_value*(1.f-fog),0.f,255.f));
            };
            constexpr std::size_t batch_size = 768; // multiple of three, below raylib's default batch capacity
            for (std::size_t start = 0; start < vertices.size(); start += batch_size) {
                const auto count = std::min(batch_size, vertices.size() - start);
                rlCheckRenderBatchLimit(static_cast<int>(count) + 4);
                if (detail_shader) {
                    if (has_normal) SetShaderValueTexture(resources_->surface_shader,resources_->normal_map,
                        resources_->textures[material.normal.value-1].texture);
                    if (has_orm) SetShaderValueTexture(resources_->surface_shader,resources_->orm_map,
                        resources_->textures[material.orm.value-1].texture);
                }
                rlBegin(RL_TRIANGLES);
                rlSetTexture(texture);
                for (const Vertex &vertex : std::span(vertices).subspan(start, count)) {
                    const Vec3 position = transform.position + basis(scaled(vertex.position, transform.scale));
                    const Vec3 normal = normalized(basis(scaled(vertex.normal, inv_scale)));
                    const Vec3 distance = position - view.eye;
                    const float fog = cheap_fog ? center_fog:std::clamp((std::sqrt(dot(distance, distance)) - atmosphere.fog_start) / fog_range,
                                                 0.0f, 1.0f);
                    const float diffuse = std::max(0.0f, dot(normal, light));
                    const float intensity = std::lerp(std::lerp(ambient, 1.0f, diffuse), 1.0f, emission);
                    Rgb tint_at_vertex=tint;
                    if (sheen>0) {
                        const float alignment=std::max(0.f,dot(normal,reflection));
                        const float glint=sheen*alignment*alignment*alignment*alignment;
                        const auto metal=[glint](std::uint8_t c) {
                            return static_cast<std::uint8_t>(std::lerp(static_cast<float>(c),213.f,glint));
                        };
                        tint_at_vertex={metal(tint.r),metal(tint.g),metal(tint.b)};
                    }
                    const Rgb lit=shade(tint_at_vertex,intensity,atmosphere.fog,fog);
                    rlColor4ub(spill(lit.r,accent.x,fog),spill(lit.g,accent.y,fog),spill(lit.b,accent.z,fog),255);
                    if (detail_shader) rlNormal3f(normal.x,normal.y,normal.z);
                    rlTexCoord2f(vertex.u * material.uv_repeat, vertex.v * material.uv_repeat);
                    rlVertex3f(position.x, position.y, position.z);
                }
                rlEnd();
            }
            if (detail_shader) EndShaderMode();
            ++stats.meshes;
            stats.triangles += vertices.size() / 3;
        }
    };
    if (atmosphere.pulse.strength>0 && !atmosphere.low_detail) {
        resources_->init_pulse();
        use_pulse=resources_->pulse_center>=0;
    }
    if (use_pulse) {
        const auto &pulse=atmosphere.pulse;
        const float center[]{pulse.origin.x,pulse.origin.y,pulse.origin.z,pulse.radius};
        BeginShaderMode(resources_->pulse_shader);
        SetShaderValue(resources_->pulse_shader,resources_->pulse_center,center,SHADER_UNIFORM_VEC4);
        SetShaderValue(resources_->pulse_shader,resources_->pulse_strength,&pulse.strength,SHADER_UNIFORM_FLOAT);
    }
    pass(false);
    if (use_pulse) EndShaderMode();
    if (!atmosphere.low_detail) {
        rlDrawRenderBatchActive();
        rlDisableDepthMask();
        pass(true);
        rlDrawRenderBatchActive();
        rlEnableDepthMask();
    }
    if (axes) {
        rlSetTexture(rlGetTextureIdDefault());
        draw_axes();
    }
    EndMode3D();
    return stats;
}

} // namespace lam::three
