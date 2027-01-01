#version 450

#extension GL_ARB_bindless_texture : require

layout(std430, binding = 1) readonly buffer Textures {
	sampler2D textures[];
};

out vec4 FragColor;

in VS_OUT {
	vec4 Color;
	vec2 TexCoords;
};

void main() {
	FragColor = Color * mix(texture(textures[0], TexCoords), texture(textures[1], TexCoords), 0.5);
}