shader_type spatial;
// wet502: every flat puddle and oil patch on PC. The look itself is in the shared file; g646 draws the same with a mirror up close
render_mode blend_mix, depth_draw_never, cull_back, specular_schlick_ggx;
#include "res://shaders/puddle502.gdshaderinc"
