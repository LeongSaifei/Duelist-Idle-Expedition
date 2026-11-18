shader_type canvas_item;
render_mode unshaded;
uniform float clock_seconds=0.0;
uniform float camera_x=0.0;
float hash(vec2 p) {return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float noise(vec2 p) {
 vec2 i=floor(p),f=fract(p);f=f*f*(3.0-2.0*f);
 return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);
}
void fragment() {
 float t=clock_seconds;
 vec2 flow=UV*vec2(5.4,3.4)+vec2(-t*.013-camera_x*.00045,t*.003);
 float billow=noise(flow)*.64+noise(flow*2.03)*.25+noise(flow*4.07)*.11;
 // Near wisps pass the lower ridges; valley mist moves more slowly behind them.
 float near_cloud=smoothstep(.28,.70,billow)*smoothstep(.74,1.08,UV.y);
 float sides=pow(abs(UV.x-.5)*2.0,3.0);
 float side_cloud=smoothstep(.40,.76,billow)*sides*smoothstep(.27,.82,UV.y)*.35;
 float valley=exp(-pow((UV.y-.67-noise(flow*.7)*.10)*16.0,2.0))*smoothstep(.40,.73,billow);
 float alpha=near_cloud*.075+side_cloud*.05+valley*.04;
 COLOR=vec4(.67,.75,.73,alpha);
}
