shader_type spatial;
// g646: the same puddle as puddle502, seen from close by: it also mirrors what stands round it (reads the picture and its depth)
render_mode blend_mix, depth_draw_never, cull_back, specular_schlick_ggx;
#define MIRROR
#include "res://shaders/puddle502.gdshaderinc"
