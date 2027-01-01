#include <math.h>
typedef float float2 __attribute__((ext_vector_type(2)));typedef float float3 __attribute__((ext_vector_type(3)));typedef float float4 __attribute__((ext_vector_type(4)));typedef unsigned uint;
struct uchar4{unsigned char x,y,z,w; float3 rgb;};
static float2 mk2(float a,float b){return (float2){a,b};}static float2 mk2(float a){return (float2){a,a};}
static float3 mk3(float a,float b,float c){return (float3){a,b,c};}static float3 mk3(float a){return (float3){a,a,a};}static float3 mk3(float2 a,float b){return (float3){a.x,a.y,b};}static float3 mk3(float3 a){return a;}
static float4 mk4(float a,float b,float c,float d){return (float4){a,b,c,d};}static float4 mk4(float a){return (float4){a,a,a,a};}static float4 mk4(float3 a,float d){return (float4){a.x,a.y,a.z,d};}
struct packed_float3{float x,y,z;operator float3()const{return mk3(x,y,z);}};struct packed_float2{float x,y;operator float2()const{return mk2(x,y);}};
static float3 mk3(packed_float3 a){return a;}static float2 mk2(packed_float2 a){return a;}
struct float4x4{float4 c[4];float4 operator[](int i)const{return c[i];}};static float4 operator*(float4x4 m,float4 v){return m.c[0]*v.x+m.c[1]*v.y+m.c[2]*v.z+m.c[3]*v.w;}
#define F1(f) static float2 f(float2 a){return a;}static float3 f(float3 a){return a;}static float4 f(float4 a){return a;}
#undef abs
static float fract(float a){return a;}static float2 abs(float2 a){return a;}static float3 abs(float3 a){return a;}F1(fract)F1(floor)F1(normalize)
#define F2(f) static float2 f(float2 a,float2 b){return a;}static float3 f(float3 a,float3 b){return a;}static float4 f(float4 a,float4 b){return a;}
static float min(float a,float b){return a;}static float max(float a,float b){return a;}F2(min)F2(max)F2(pow)static float step(float a,float b){return a;}
static float clamp(float a,float b,float c){return a;}static float4 mk4(float2 a,float b,float c){return mk4(0.f);}static float mix(float a,float b,float c){return a;}static float2 mix(float2 a,float2 b,float c){return a;}static float3 mix(float3 a,float3 b,float c){return a;}
static float dot(float3 a,float3 b){return 0;}static float dot(float2 a,float2 b){return 0;}static float length(float2 a){return 0;}static float length(float3 a){return 0;}static float3 cross(float3 a,float3 b){return a;}
static void discard_fragment(){} struct sampler{};struct bias{bias(float){}};template<class T>struct texture2d{float4 sample(sampler,float2,bias b=bias(0))const{return mk4(0.f);}};
