shader_type spatial;
// A kit piece's turf faces (decision 1009): the ground's grass on a made
// mound or bank, so it reads as raised ground and not a lump of paint. ArtKit
// gives every surface whose material is named "turf" one shared material of
// this shader, and Client3D keeps its uniforms the ground's (_sync_turf).
#define TURF
#include "res://client3d/ground.gdshaderinc"
