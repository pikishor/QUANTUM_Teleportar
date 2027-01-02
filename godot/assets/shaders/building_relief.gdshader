shader_type spatial;
render_mode cull_back;
// w150: the real relief of the facades near the player (facade_relief.gd): boxes painted by the same facade code as the wall they stand in front of.

#define RELIEF 1
#include "res://assets/shaders/building_core.gdshaderinc"
