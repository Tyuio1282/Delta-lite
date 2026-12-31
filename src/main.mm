// DeltaLite core — self-contained arm64 hook, no substrate, no network
#import <Foundation/Foundation.h>
#include <mach/mach.h>
#include <mach-o/dyld.h>
#include <mach-o/loader.h>
#include <mach-o/nlist.h>
#include <dlfcn.h>
#include <string.h>
#include <stdio.h>
#include <stdint.h>

extern "C" void delta_toast(const char *msg);
extern "C" void delta_ui_init(void);
extern "C" void drawing_attach(void *host);
extern "C" void dt_shape(int kind,int id,int vis,double x,double y,double w,double h,
                         double r,double g,double b,double a,double th,int filled);
extern "C" void dt_text(int id,int vis,double x,double y,double r,double g,double b,double a,
                        double size,int center,int outline,const char *s);

typedef struct lua_State lua_State;
typedef void *(*lua_Alloc)(void *, void *, size_t, size_t);
typedef int (*lua_CFunction)(lua_State *);
enum { GLOBALS = -10002, NOREF = -2 };

static lua_State *(*fn_newstate)(lua_Alloc, void *);
static lua_State *(*fn_newthread)(lua_State *);
static void (*fn_settop)(lua_State *, int);
static int  (*fn_gettop)(lua_State *);
static void (*fn_pushvalue)(lua_State *, int);
static void (*fn_pushcclosure)(lua_State *, lua_CFunction, int);
static void (*fn_newtable)(lua_State *);
static void (*fn_setfield)(lua_State *, int, const char *);
static void (*fn_getfield)(lua_State *, int, const char *);
static int  (*fn_setmetatable)(lua_State *, int);
static int  (*fn_setfenv)(lua_State *, int);
static int  (*fn_pcall)(lua_State *, int, int, int);
static int  (*fn_type)(lua_State *, int);
static const char *(*fn_tolstring)(lua_State *, int, size_t *);
static double (*fn_tonumber)(lua_State *, int);
static int  (*fn_loadbuffer)(lua_State *, const char *, size_t, const char *);
static int  (*fn_luau_load)(lua_State *, const char *, const char *, size_t, int);
static int  (*fn_ref)(lua_State *, int);
static void (*fn_getref)(lua_State *, int);
static void (*fn_insert)(lua_State *, int);

/* ---------- resolver: dlsym -> exact symtab -> short-suffix fuzzy ---------- */
static const struct symtab_command *g_st;
static const char *g_str;
static intptr_t g_slide;
static const struct nlist_64 *g_nl;

static void symtab_init(void) {
    if (g_st) return;
    const struct mach_header_64 *mh = (const struct mach_header_64 *)_dyld_get_image_header(0);
    if (!mh || mh->magic != MH_MAGIC_64) return;
    g_slide = _dyld_get_image_vmaddr_slide(0);
    const struct load_command *lc = (const struct load_command *)(mh + 1);
    for (uint32_t i = 0; i < mh->ncmds; i++, lc = (const struct load_command *)((char *)lc + lc->cmdsize))
        if (lc->cmd == LC_SYMTAB) {
            g_st = (const struct symtab_command *)lc;
            g_nl = (const struct nlist_64 *)((char *)mh + g_st->symoff);
            g_str = (const char *)mh + g_st->stroff;
            return;
        }
}
static void *lookup(const char *name) {
    void *p = dlsym(RTLD_DEFAULT, name);
    if (p) return p;
    char u[128]; snprintf(u, sizeof u, "_%s", name);
    p = dlsym(RTLD_DEFAULT, u);
    if (p) return p;
    symtab_init();
    if (!g_st) return NULL;
    size_t nl = strlen(name); void *fuzzy = NULL;
    for (uint32_t s = 0; s < g_st->nsyms; s++) {
        if ((g_nl[s].n_type & N_STAB) || !g_nl[s].n_value) continue;
        const char *q = g_str + g_nl[s].n_un.n_strx;
        while (*q == '_') q++;
        if (!strcmp(q, name)) return (void *)(g_slide + g_nl[s].n_value);
        if (!fuzzy && strstr(q, name) && strlen(q) - nl <= 6)
            fuzzy = (void *)(g_slide + g_nl[s].n_value);
    }
    return fuzzy;
}
static void dump_lua_syms(void) {
    symtab_init();
    if (!g_st) { delta_toast("no symtab in binary"); return; }
    char buf[512] = {0}; int n = 0;
    for (uint32_t s = 0; s < g_st->nsyms && n < 6; s++) {
        const char *q = g_str + g_nl[s].n_un.n_strx;
        if (strstr(q, "lua_newstate") || strstr(q, "luau_load")) {
            strncat(buf, q, sizeof buf - strlen(buf) - 2); strcat(buf, " "); n++;
        }
    }
    delta_toast(n ? buf : "binary has no luau symbols");
}

#define BIND(v, n) v = (decltype(v))lookup(n)
static BOOL bindLuau(void) {
    BIND(fn_newstate, "lua_newstate");   BIND(fn_newthread, "lua_newthread");
    BIND(fn_settop, "lua_settop");       BIND(fn_gettop, "lua_gettop");
    BIND(fn_pushvalue, "lua_pushvalue"); BIND(fn_pushcclosure, "lua_pushcclosure");
    BIND(fn_newtable, "lua_newtable");   BIND(fn_setfield, "lua_setfield");
    BIND(fn_getfield, "lua_getfield");   BIND(fn_setmetatable, "lua_setmetatable");
    BIND(fn_setfenv, "lua_setfenv");     BIND(fn_pcall, "lua_pcall");
    BIND(fn_type, "lua_type");           BIND(fn_tolstring, "lua_tolstring");
    BIND(fn_tonumber, "lua_tonumber");   BIND(fn_ref, "lua_ref");
    BIND(fn_getref, "lua_getref");       BIND(fn_insert, "lua_insert");
    BIND(fn_loadbuffer, "lua_loadbuffer"); if (!fn_loadbuffer) BIND(fn_loadbuffer, "luaL_loadbuffer");
    BIND(fn_luau_load, "luau_load");
    return fn_newstate && fn_newthread && fn_pcall && fn_setfenv && fn_type &&
           fn_ref && fn_getref && fn_insert && (fn_loadbuffer || fn_luau_load);
}
static BOOL g_ready = NO;

/* ---------- arm64 entry hook (no substrate): ldr x16,#8 ; br x16 ; .quad target ---------- */
static lua_State *g_states[16]; static int g_nstates;
static uint32_t g_saved[4]; static void *g_patch; static BOOL g_patched;

static void code_write(void *addr, const void *src, size_t len) {
    uintptr_t pg = (uintptr_t)addr & ~(uintptr_t)(vm_page_size - 1);
    size_t span = ((uintptr_t)addr + len) - pg;
    vm_protect(mach_task_self(), pg, span, false, VM_PROT_READ | VM_PROT_WRITE | VM_PROT_COPY);
    memcpy(addr, src, len);
    __builtin___clear_cache((char *)addr, (char *)addr + len);
}
static void arm_hook(void) {
    if (g_patched || !fn_newstate) return;
    uint8_t stub[16]; uint64_t a = (uint64_t)fn_newstate;
    uint32_t i0 = 0x58000050u, i1 = 0xD61F0200u;
    memcpy(stub, &i0, 4); memcpy(stub + 4, &i1, 4); memcpy(stub + 8, &a, 8);
    memcpy(g_saved, fn_newstate, 16);
    g_patch = (void *)fn_newstate;
    code_write(g_patch, stub, 16);
    g_patched = YES;
}
static void disarm_hook(void) { if (g_patched) { code_write(g_patch, g_saved, 16); g_patched = NO; } }

static lua_State *hk_newstate(lua_Alloc f, void *ud) {
    disarm_hook();
    lua_State *L = fn_newstate(f, ud);
    if (L && g_nstates < 16) {
        BOOL dup = NO;
        for (int i = 0; i < g_nstates; i++) if (g_states[i] == L) dup = YES;
        if (!dup) { g_states[g_nstates++] = L; if (g_nstates == 1) delta_toast("DeltaLite: state caught"); }
    }
    arm_hook();
    return L;
}

/* ---------- pick the state whose globals have `game` ---------- */
static lua_State *pick_state(void) {
    for (int i = 0; i < g_nstates; i++) {
        lua_State *L = g_states[i];
        if (!L) continue;
        int top = fn_gettop(L);
        fn_pushvalue(L, GLOBALS);
        fn_getfield(L, -1, "game");
        int tp = fn_type(L, -1);
        fn_settop(L, top);
        if (tp != 0) return L;
    }
    return g_nstates ? g_states[g_nstates - 1] : NULL;
}

/* ---------- Drawing shim in Lua (Roblox has no Drawing) ---------- */
static const char kShim[] =
"local G = getgenv()\n"
"if G.__dlDraw then G.__dlDraw.Clear(); return G.__dlDraw end\n"
"local RS, live, n = game:GetService('RunService'), {}, 0\n"
"local D = {}\n"
"function D.Clear() live = {} end\n"
"function D.new(cls)\n"
"  n = n + 1\n"
"  local o = {__id=n, __cls=cls, Visible=false, Color=Color3.new(1,1,1), Transparency=0,\n"
"    Thickness=1, Filled=false, Size=13, Center=false, Outline=false, Text='', Radius=10,\n"
"    Position=Vector2.new(0,0), From=Vector2.new(0,0), To=Vector2.new(0,0)}\n"
"  live[o] = true; return o\n"
"end\n"
"RS.RenderStepped:Connect(function()\n"
"  for o in pairs(live) do\n"
"    local v, c, al = o.Visible and 1 or 0, o.Color, 1 - o.Transparency\n"
"    if o.__cls == 'Text' then\n"
"      drawing_text(o.__id, v, o.Position.X, o.Position.Y, c.R, c.G, c.B, al,\n"
"        o.Size, o.Center and 1 or 0, o.Outline and 1 or 0, o.Text)\n"
"    elseif o.__cls == 'Line' then\n"
"      drawing_shape(2, o.__id, v, o.From.X, o.From.Y, o.To.X, o.To.Y,\n"
"        c.R, c.G, c.B, al, o.Thickness, 0)\n"
"    elseif o.__cls == 'Circle' then\n"
"      drawing_shape(1, o.__id, v, o.Position.X, o.Position.Y, o.Radius, 0,\n"
"        c.R, c.G, c.B, al, o.Thickness, o.Filled and 1 or 0)\n"
"    else\n"
"      drawing_shape(0, o.__id, v, o.Position.X, o.Position.Y, o.Size.X, o.Size.Y,\n"
"        c.R, c.G, c.B, al, o.Thickness, o.Filled and 1 or 0)\n"
"    end\n"
"  end\n"
"end)\n"
"G.__dlDraw = D; return D\n";

static int l_getgenv(lua_State *L) {
    static int r = NOREF;
    if (r == NOREF) { fn_newtable(L); r = fn_ref(L, -1); fn_settop(L, 0); }
    fn_getref(L, r); return 1;
}
static int l_loadstring(lua_State *L) {
    size_t n = 0; const char *s = fn_tolstring(L, 1, &n);
    if (!s) return 0;
    int rc = fn_luau_load ? fn_luau_load(L, "=loadstring", s, n, 0)
                          : fn_loadbuffer(L, s, n, "=loadstring");
    if (rc != 0) { fn_pushvalue(L, -1); return 2; }
    return 1;
}
static int l_notify(lua_State *L) {
    size_t n = 0; const char *s = fn_tolstring(L, 1, &n);
    delta_toast(s ? s : ""); return 0;
}
static int l_shape(lua_State *L) {
    double a[13];
    for (int i = 0; i < 13; i++) a[i] = fn_tonumber ? fn_tonumber(L, i + 1) : 0;
    dt_shape((int)a[0],(int)a[1],(int)a[2],a[3],a[4],a[5],a[6],a[7],a[8],a[9],a[10],a[11],(int)a[12]);
    return 0;
}
static int l_text(lua_State *L) {
    double a[11];
    for (int i = 0; i < 11; i++) a[i] = fn_tonumber ? fn_tonumber(L, i + 1) : 0;
    const char *txt = fn_tolstring(L, 12, NULL);
    dt_text((int)a[0],(int)a[1],a[2],a[3],a[4],a[5],a[6],a[7],a[8],(int)a[9],(int)a[10], txt ? txt : "");
    return 0;
}

static void mk_env(lua_State *t) {
    fn_newtable(t); fn_newtable(t); fn_pushvalue(t, GLOBALS);
    fn_setfield(t, -2, "__index"); fn_setmetatable(t, -2);
    fn_pushcclosure(t, l_getgenv, 0);    fn_setfield(t, -2, "getgenv");
    fn_pushcclosure(t, l_loadstring, 0); fn_setfield(t, -2, "loadstring");
    fn_pushcclosure(t, l_notify, 0);     fn_setfield(t, -2, "notify");
    fn_pushcclosure(t, l_shape, 0);      fn_setfield(t, -2, "drawing_shape");
    fn_pushcclosure(t, l_text, 0);       fn_setfield(t, -2, "drawing_text");
}
static int load_chunk(lua_State *t, const char *src, size_t len, const char *name) {
    if (fn_luau_load) return fn_luau_load(t, name, src, len, 0);
    return fn_loadbuffer(t, src, len, name);
}

static lua_State *g_thread; static lua_State *g_thread_root;

extern "C" int delta_exec(const void *src, size_t len, char *err, size_t errsz) {
    if (!g_ready) { snprintf(err, errsz, "not bound yet"); return 1; }
    lua_State *root = pick_state();
    if (!root) { snprintf(err, errsz, "no Luau state - join a match first"); return 1; }
    if (root != g_thread_root || !g_thread) {
        int top = fn_gettop(root);
        g_thread = fn_newthread(root);
        fn_settop(root, top);
        g_thread_root = root;
    }
    lua_State *t = g_thread;
    fn_settop(t, 0);
    mk_env(t);

    if (load_chunk(t, kShim, sizeof(kShim) - 1, "=draw") != 0) {
        const char *e = fn_tolstring(t, -1, NULL);
        snprintf(err, errsz, "shim: %s", e ? e : "?"); fn_settop(t, 0); return 1;
    }
    fn_pushvalue(t, -2); fn_setfenv(t, -2);
    if (fn_pcall(t, 0, 1, 0) != 0) {
        const char *e = fn_tolstring(t, -1, NULL);
        snprintf(err, errsz, "draw: %s", e ? e : "?"); fn_settop(t, 0); return 1;
    }
    fn_pushvalue(t, 1); fn_insert(t, -2); fn_setfield(t, -2, "Drawing"); fn_settop(t, 1);

    if (load_chunk(t, (const char *)src, len, "=delta") != 0) {
        const char *e = fn_tolstring(t, -1, NULL);
        snprintf(err, errsz, "%s", e ? e : "compile error"); fn_settop(t, 0); return 1;
    }
    fn_pushvalue(t, -2); fn_setfenv(t, -2);
    if (fn_pcall(t, 0, 0, 0) != 0) {
        const char *e = fn_tolstring(t, -1, NULL);
        snprintf(err, errsz, "%s", e ? e : "runtime error"); fn_settop(t, 0); return 1;
    }
    fn_settop(t, 0);
    return 0;
}

__attribute__((constructor)) static void dl_init(void) {
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 1200 * NSEC_PER_MSEC), dispatch_get_main_queue(), ^{
        if (!bindLuau()) { delta_toast("bind failed"); dump_lua_syms(); return; }
        g_ready = YES;
        arm_hook();
        delta_ui_init();
        delta_toast("DeltaLite OK");
    });
}
