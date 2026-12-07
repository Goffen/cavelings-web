// The wall stones' material (`src/game/earth.rs`, `Stained`): their own paint, with the orcs' muddy footprints (`src/game/prints.rs`) on the faces
// that look up. The prints are found as in `earth.wesl`: a band of the texture for each cell row, the row whose top this is.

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

@group(constants::MATERIAL_BIND_GROUP) @binding(100) var prints_texture: texture_2d<f32>;
@group(constants::MATERIAL_BIND_GROUP) @binding(101) var prints_sampler: sampler;
@group(constants::MATERIAL_BIND_GROUP) @binding(102) var<uniform> prints_map: vec4<f32>;

// The mud a boot leaves, linear, and how much of the stone's own colour it covers at the middle of a print.
const MUD: vec3<f32> = vec3<f32>(0.075, 0.036, 0.014);
const STAIN: f32 = 0.85;

@fragment
fn fragment(
    in: VertexOutput,
    @builtin(front_facing) is_front: bool,
) -> FragmentOutput {
    var pbr_input = pbr_input_from_standard_material(in, is_front);

    let row = round(in.world_position.y / 0.5) - 1.0;
    let at = vec2<f32>(
        in.world_position.x / max(prints_map.x, 0.001),
        (row + (in.world_position.z + prints_map.z) / (2.0 * prints_map.z)) / max(prints_map.y, 1.0),
    );
    let print = textureSample(prints_texture, prints_sampler, at).r * prints_map.w;
    let up = smoothstep(0.5, 0.9, normalize(in.world_normal).y);
    let colour = pbr_input.material.base_color;
    pbr_input.material.base_color = vec4<f32>(mix(colour.rgb, MUD, STAIN * print * up), colour.a);

    var out: FragmentOutput;
@if(PREPASS_PIPELINE) {
    out = deferred_output(in, pbr_input);
} @else {
    out.color = apply_pbr_lighting(pbr_input);
    out.color = main_pass_post_lighting_processing(pbr_input, out.color);
}
    return out;
}
