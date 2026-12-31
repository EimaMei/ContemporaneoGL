#version 450

struct Vertex {
	vec3 pos;
};

layout(std430, binding = 0) readonly buffer Vertices {
	Vertex vertices[];
};


void main() {
	Vertex vertex = vertices[gl_VertexID]; 
	gl_Position = vec4(vertex.pos.xyz, 1.0);
}