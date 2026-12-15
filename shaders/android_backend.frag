#version 460 core

#if defined(IMPELLER_GRAPHICS_BACKEND) && !defined(IMPELLER_TARGET_OPENGLES)
#define BACKEND uNativeImpeller
#else
#define BACKEND uCompatibility
#endif

uniform float BACKEND;
out vec4 fragColor;

void main() {
  fragColor = vec4(BACKEND);
}
