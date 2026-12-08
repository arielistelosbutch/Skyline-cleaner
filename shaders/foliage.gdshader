shader_type spatial;
// Stromy, keře, tráva a květiny s barvami podle ročního období (globální
// parametry nastavuje Atmosphere) a houpáním ve větru (tráva, květiny i koruny stromů).
render_mode cull_disabled;

#include "res://shaders/foliage.gdshaderinc"
