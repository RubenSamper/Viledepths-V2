extends RefCounted
# El cielo al aire libre: noche estrellada con luna llena y, en la horda, ciclo de noche, amanecer, día y ocaso.
const DURACION := 240.0   # segundos por vuelta completa

const SOMBREADOR := """shader_type spatial;
render_mode unshaded,cull_front,fog_disabled,depth_draw_never;
uniform vec3 a;uniform vec3 b;
uniform float dia = 0.0;uniform float ocaso = 0.0;
varying vec3 d;
float h(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5);}
float n(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(h(i),h(i+vec2(1.,0.)),f.x),mix(h(i+vec2(0.,1.)),h(i+vec2(1.,1.)),f.x),f.y);}
float nubes(vec2 p){return n(p)*.5+n(p*2.1)*.27+n(p*4.3)*.15+n(p*8.7)*.08;}
// cráteres suaves repartidos al azar por celdas
float crateres(vec2 p,float esc){
	p*=esc;vec2 i=floor(p);float alt=0.;
	for(int x=-1;x<=1;x++){for(int y=-1;y<=1;y++){
		vec2 c=i+vec2(float(x),float(y));
		if(h(c+17.)<.82){continue;}
		float rad=.18+.32*h(c+5.);
		float t=length(p-c-vec2(h(c),h(c+9.)))/rad;
		alt+=(exp(-pow((t-1.)*4.,2.))*.35-max(1.-t*t,0.)*.55)*rad/esc;
	}}
	return alt;
}
float relieve(vec2 q){return crateres(q,2.6)+crateres(q+3.1,6.)+nubes(q*5.)*.05;}
void vertex(){d=VERTEX;}
void fragment(){
	vec3 v=normalize(d);float y=max(v.y,0.);float alto=smoothstep(0.,.45,y);
	// degradado: noche con los colores del bioma, día apagado y ocaso de brasa (colores en lineal)
	vec3 noche=mix(b*1.35+a*.35,a,alto)*.75+vec3(.004,.006,.016);
	vec3 claro=mix(vec3(.18,.19,.22),vec3(.035,.07,.16),alto);
	vec3 brasa=mix(vec3(.27,.05,.015),vec3(.012,.008,.03),alto);
	vec3 c=mix(mix(noche,claro,dia),brasa,ocaso);
	float oscuro=(1.-dia)*(1.-ocaso*.7);
	vec3 m=normalize(vec3(.5,.52,-.6));float g=dot(v,m);
	// estrellas
	vec2 sp=v.xz/(y+.2)*62.,s=floor(sp);
	float st=step(.975,h(s))*smoothstep(0.,.2,y)*smoothstep(.34,.05,length(fract(sp)-.5))*(.5+.5*h(s+3.))*(.75+.25*sin(TIME*2.+h(s)*40.));
	c+=vec3(.55,.64,1.)*st*oscuro;
	// luna llena grande, con cráteres suaves y manchas
	vec3 der=normalize(cross(m,vec3(0.,1.,0.))),arr=cross(der,m);
	vec2 q=vec2(dot(v,der),dot(v,arr))/.13;
	float r=length(q);
	float disco=smoothstep(1.,.97,r)*step(0.,g);
	vec3 luna=vec3(0.);
	if(r<1.){
		vec3 esf=vec3(q,sqrt(1.-r*r));
		float e=.012,a0=relieve(q);
		vec2 pend=vec2(relieve(q+vec2(e,0.))-a0,relieve(q+vec2(0.,e))-a0)/e;
		vec3 nor=normalize(esf-vec3(pend*.10,0.));
		float dif=max(dot(nor,normalize(vec3(-.25,.2,.95))),0.);
		float mares=smoothstep(.42,.7,nubes(q*2.3+7.));
		vec3 tono=vec3(.92,.88,.74)*(1.-mares*.34+nubes(q*9.)*.14-.07);
		luna=tono*(dif*.4+.72)*(.72+.28*esf.z);
	}
	c+=vec3(.07,.11,.23)*(pow(max(g,0.),60.)*.45+pow(max(g,0.),8.)*.12)*oscuro;
	c=mix(c,luna,disco*(1.-max(dia,ocaso)));
	// banco de nubes bajo, encendido cerca de la luna
	vec2 p=v.xz/(y+.22)*1.5+TIME*.012;
	float k=smoothstep(.46,.74,nubes(p))*smoothstep(0.,.07,y)*(1.-smoothstep(.34,.66,y));
	float borde=clamp((nubes(p)-nubes(p+m.xz*.22))*4.+.3,0.,1.);
	float cerca=pow(max(g,0.),5.);
	vec3 nn=mix(mix(vec3(.004,.006,.012),vec3(.025,.037,.073),borde),vec3(.39,.17,.07),borde*cerca);
	vec3 nd=mix(vec3(.095,.105,.15),vec3(.48,.46,.45),borde);
	vec3 no=mix(vec3(.025,.008,.017),vec3(.6,.125,.036),borde);
	c=mix(c,mix(mix(nn,nd,dia),no,ocaso),k*(1.-disco*.45*(1.-dia)));
	// sol: alto de día, pegado al horizonte al amanecer y al ocaso
	float hay=max(dia,ocaso);
	vec3 ds=normalize(vec3(.5,mix(.52,.11,ocaso),-.6));
	float gs=max(dot(v,ds),0.);
	float bola=smoothstep(.9972,.9980,gs);
	vec3 cs=mix(vec3(1.,.9,.62),vec3(1.,.37,.07),ocaso);
	c+=cs*(pow(gs,300.)*.45+pow(gs,14.)*.14)*hay;
	c=mix(c,cs*1.15,bola*hay*(1.-k*.55));
	ALBEDO=c;
}"""

static var _nivel: int = 0
static var _inicio := 0.0
static var _niebla := Color.BLACK
static var _ambiente := 0.0

static func _suave(x: float, a: float, b: float) -> float:
	return smoothstep(a, b, x)

# t de 0 a 1: noche, amanecer (.45), día, ocaso (.86) y otra vez noche
static func fase(t: float) -> Vector2:
	var dia := _suave(t, 0.4, 0.52) * (1 - _suave(t, 0.8, 0.92))
	var ocaso := maxf(0, maxf(1 - absf(t - 0.45) / 0.07, 1 - absf(t - 0.86) / 0.08))
	return Vector2(dia, ocaso)

static func tick(j):
	if j.horda.h == null or j.nivel == null or j.nivel.cielo == null:
		return
	var nodo = j.get_node_or_null("Entorno")
	if nodo == null:
		return
	var e: Environment = nodo.environment
	if _nivel != j.nivel.get_instance_id():
		_nivel = j.nivel.get_instance_id()
		_inicio = j.tiempo
		_niebla = e.fog_light_color
		_ambiente = e.ambient_light_energy
	var f := fase(fposmod((j.tiempo - _inicio) / DURACION, 1.0))
	var m: ShaderMaterial = j.nivel.cielo.material_override
	if m == null:
		m = j.nivel.cielo.mesh.surface_get_material(0)
	if m != null:
		m.set_shader_parameter("dia", f.x)
		m.set_shader_parameter("ocaso", f.y)
	# la luz y la bruma acompañan, sin perder el tono sombrío
	e.ambient_light_energy = _ambiente * (1 + 0.9 * f.x + 0.3 * f.y)
	var bruma := _niebla.lerp(Color("6c7078"), f.x * 0.7).lerp(Color("4a2a24"), f.y * 0.6)
	e.fog_light_color = bruma
	e.background_color = bruma
