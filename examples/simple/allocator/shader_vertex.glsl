#version 450

struct Vertex {
	vec3 pos;
	vec4 color;
	vec2 tex_coords;
};

layout(std430, binding = 0) readonly buffer Vertices {
	Vertex vertices[];
};

out VS_OUT {
	vec4 Color;
	vec2 TexCoords;
};

void main() {
	Vertex vertex = vertices[gl_VertexID]; 
	gl_Position = vec4(vertex.pos.xyz, 1.0);

	Color = vertex.color;
	TexCoords = vertex.tex_coords;
}