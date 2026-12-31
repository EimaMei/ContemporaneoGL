#version 450

out vec4 FragColor;

in VS_OUT {
	vec4 Color;
};

void main() {
	FragColor = Color;
}	