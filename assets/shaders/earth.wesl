// The bare earth of the ground (`src/terrain.rs`) and the island (`src/backdrop.rs`), `src/game/earth.rs`: the painted earth tile
// (`textures/earth.png`) mapped from the three axes and blended by the normal. The meshes' UVs are not places on a picture: u is how much bare
// earth a vertex is, v how bright that earth is. The vertex colour is everything else (grass, the stone in the joints), and the earth replaces it
// by u.

import bevy_pbr::render::pbr_fragment::pbr_input_from_standard_material;

@if(PREPASS_PIPELINE)
import bevy_pbr::{
    prepass::io::{VertexOutput, FragmentOutput},
    deferred::functions::deferred_output,
};
@else
import bevy_pbr::render::{
    forward_io::{VertexOutput, FragmentOutput},
    pbr_functions::{apply_pbr_lighting, main_pass_post_lighting_processing},
};

@group(constants::MATERIAL_BIND_GROUP) @binding(100) var earth_texture: texture_2d<f32>;
@group(constants::MATERIAL_BIND_GROUP) @binding(101) var earth_sampler: sampler;
// the footprints in the mud (`src/game/prints.rs`): a band a cell row, and the map: the level's width (metres), its height (cells), how far a
// band reaches each side of the middle (metres), 1 if there are prints
@group(constants::MATERIAL_BIND_GROUP) @binding(102) var prints_texture: texture_2d<f32>;
@group(constants::MATERIAL_BIND_GROUP) @binding(103) var prints_sampler: sampler;
@group(constants::MATERIAL_BIND_GROUP) @binding(104) var<uniform> prints_map: vec4<f32>;

// How many metres one copy of the tile covers.
const TILE: f32 = 1.6;
// How much darker the mud is at the bottom of a print.
const PRINT_DARK: f32 = 0.45;
// How sharply the three projections hand over to each other as the surface turns (higher: narrower blends).
const SHARP: f32 = 4.0;

@fragment
fn fragment(
    in: VertexOutput,
    @builtin(front_facing) is_front: bool,
) -> FragmentOutput {
    var pbr_input = pbr_input_from_standard_material(in, is_front);

    let p = in.world_position.xyz / TILE;
    let n = normalize(in.world_normal);
    var w = pow(abs(n), vec3<f32>(SHARP));
    w = w / (w.x + w.y + w.z);
    // each projection shifted by its own amount, so the copies on a corner's two faces don't meet with the same pebbles
    let x = textureSample(earth_texture, earth_sampler, vec2<f32>(p.z, -p.y) + vec2<f32>(0.31, 0.17)).rgb;
    let y = textureSample(earth_texture, earth_sampler, p.xz + vec2<f32>(0.57, 0.71)).rgb;
    let z = textureSample(earth_texture, earth_sampler, vec2<f32>(p.x, -p.y)).rgb;
    var earth = x * w.x + y * w.y + z * w.z;
    // the print band of the cell row whose top this is (the mud lies a little over or under its row's top)
    let row = round(in.world_position.y / 0.5) - 1.0;
    let at = vec2<f32>(
        in.world_position.x / max(prints_map.x, 0.001),
        (row + (in.world_position.z + prints_map.z) / (2.0 * prints_map.z)) / max(prints_map.y, 1.0),
    );
    let print = textureSample(prints_texture, prints_sampler, at).r * prints_map.w;
    earth = earth * (1.0 - PRINT_DARK * print);

    let colour = pbr_input.material.base_color;
    pbr_input.material.base_color = vec4<f32>(mix(colour.rgb, earth * in.uv.y, in.uv.x), 1.0);

    var out: FragmentOutput;
@if(PREPASS_PIPELINE) {
    out = deferred_output(in, pbr_input);
} @else {
    out.color = apply_pbr_lighting(pbr_input);
    out.color = main_pass_post_lighting_processing(pbr_input, out.color);
}
    return out;
}
