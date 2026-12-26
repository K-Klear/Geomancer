varying highp vec2 var_texcoord0;

uniform highp sampler2D tex0;

varying highp vec2 var_boo;

void main()
{

    // Calculate the final UV coord based on local fragment position and texture UV space.
    float u = mod(var_boo.x * 80.0, 1);
    float v = mod(var_boo.y * 80.0, 1); 
    vec4 t = texture2D(tex0, vec2(u, v));
    gl_FragColor = t;
}