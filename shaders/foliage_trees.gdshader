shader_type spatial;
// Koruny stromů a keře: stejné jako foliage.gdshader, ale jen přední stěny.
// Oboustranné koruny vrhaly stín samy na sebe a při houpání ve větru problikávaly.
render_mode cull_back;

#include "res://shaders/foliage.gdshaderinc"
