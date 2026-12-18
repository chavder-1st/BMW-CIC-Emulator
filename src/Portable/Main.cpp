#define SDL_MAIN_HANDLED
#include <SDL.h>
#include "Dashboard.hpp"
#include <chrono>
#include <filesystem>
#include <iostream>

namespace {
using namespace cic;
using Clock=std::chrono::steady_clock;

// Fit the same content in renderer pixels for drawing and window coordinates
// for input. Letterbox margins should never trigger a control.
Box fit(int w,int h,bool only) {
    if(w<=0 || h<=0) return {0,0,0,0};
    const int sw=only?width:Canvas::W, sh=only?height:Canvas::H;
    const auto scale=std::min(w/double(sw),h/double(sh));
    const int cw=static_cast<int>(std::lround(sw*scale)),ch=static_cast<int>(std::lround(sh*scale));
    return {(w-cw)/2,(h-ch)/2,cw,ch};
}

int pointer(const Dashboard& ui,Box area,int x,int y) {
    if(!area.contains(x,y)) return 0;
    return ui.hit((x-area.x)*Canvas::W/area.w,(y-area.y)*Canvas::H/area.h);
}

struct Video {
    SDL_Window* window=nullptr;
    SDL_Renderer* renderer=nullptr;
    SDL_Texture* texture=nullptr;
    ~Video() {
        if(texture) SDL_DestroyTexture(texture);
        if(renderer) SDL_DestroyRenderer(renderer);
        if(window) SDL_DestroyWindow(window);
        SDL_Quit();
    }
    void open(bool test) {
        SDL_SetMainReady();
        SDL_SetHint(SDL_HINT_RENDER_SCALE_QUALITY,"linear");
        if(SDL_Init(SDL_INIT_VIDEO)!=0) throw std::runtime_error(SDL_GetError());
        SDL_Rect area{};
        int w=1120;
        if(!test && SDL_GetDisplayUsableBounds(0,&area)==0)
            w=std::max(640,std::min({w,area.w-32,(area.h-72)*Canvas::W/Canvas::H}));
        window=SDL_CreateWindow("Chavder CIC",SDL_WINDOWPOS_CENTERED,SDL_WINDOWPOS_CENTERED,
            w,w*Canvas::H/Canvas::W,SDL_WINDOW_RESIZABLE | SDL_WINDOW_ALLOW_HIGHDPI |
            (test?SDL_WINDOW_HIDDEN:SDL_WINDOW_SHOWN));
        if(!window) throw std::runtime_error(SDL_GetError());
        SDL_SetWindowMinimumSize(window,640,366);
        renderer=SDL_CreateRenderer(window,-1,test?SDL_RENDERER_SOFTWARE:0);
        if(!renderer) throw std::runtime_error(SDL_GetError());
        texture=SDL_CreateTexture(renderer,SDL_PIXELFORMAT_RGB24,SDL_TEXTUREACCESS_STREAMING,Canvas::W,Canvas::H);
        if(!texture) throw std::runtime_error(SDL_GetError());
    }
    int hit(const Dashboard& ui,int x,int y) const {
        int w=0,h=0;
        SDL_GetWindowSize(window,&w,&h);
        return pointer(ui,fit(w,h,false),x,y);
    }
    void show(const Canvas& canvas,bool fullScreen) {
        SDL_Rect src{Canvas::display.x,Canvas::display.y,width,height};
        int w=0,h=0;
        if(SDL_GetRendererOutputSize(renderer,&w,&h)) throw std::runtime_error(SDL_GetError());
        const auto box=fit(w,h,fullScreen);
        if(!box.w || !box.h) return;
        SDL_Rect dest{box.x,box.y,box.w,box.h};
        if(SDL_UpdateTexture(texture,nullptr,canvas.data(),Canvas::W*3) ||
           SDL_RenderClear(renderer) ||
           SDL_RenderCopy(renderer,texture,fullScreen?&src:nullptr,&dest))
            throw std::runtime_error(SDL_GetError());
        SDL_RenderPresent(renderer);
    }
};

int shortcut(SDL_Keysym key) {
    switch(key.sym) {
        case SDLK_s: return (key.mod & (KMOD_CTRL|KMOD_GUI))?save:0;
        case SDLK_F11: return full;
        case SDLK_RETURN: case SDLK_KP_ENTER: return 8;
        case SDLK_DOWN: return key.mod & KMOD_SHIFT ? 10 : 14;
        case SDLK_UP: return key.mod & KMOD_SHIFT ? 9 : 13;
        case SDLK_LEFT: return 11;
        case SDLK_RIGHT: return 12;
        case SDLK_ESCAPE: case SDLK_BACKSPACE: return 2;
        case SDLK_m: return 1;
        case SDLK_o: return 3;
        case SDLK_d: return 4;
        case SDLK_r: return 5;
        case SDLK_t: return 6;
        case SDLK_n: return 7;
        default: return 0;
    }
}

struct Application {
    Video video;
    Dashboard ui;
    Demo demo;
    Session session;
    Snapshot current;
    bool fullscreen=false,dirty=true;
    std::size_t selection=0;
    int hover=0;
    Clock::time_point expires;
    std::string notice;

    void notify(const std::string& value) {
        notice=value;
        expires=Clock::now()+std::chrono::seconds(5);
        dirty=true;
    }
    void toggle() {
        if(SDL_SetWindowFullscreen(video.window,fullscreen?0:SDL_WINDOW_FULLSCREEN_DESKTOP)==0) {
            fullscreen=!fullscreen;
            hover=0;
        }
    }
    void refresh() {
        auto updated=session.snapshot();
        if(current.stage!=updated.stage || current.progress!=updated.progress ||
           current.frame!=updated.frame || current.ready!=updated.ready) {
            if(current.ready!=updated.ready) selection=0;
            current=std::move(updated);
            if(fullscreen && !current.frame && current.stage!=Stage::disconnected) toggle();
            dirty=true;
        }
    }
    void render() {
        ui.render(current,demo,selection,hover,notice);
        video.show(ui.view,fullscreen);
        dirty=false;
    }
    void capture() {
        try {
            // Always save the displayed pixels, before drawing the next frame.
            const auto time=std::chrono::duration_cast<std::chrono::milliseconds>(
                std::chrono::system_clock::now().time_since_epoch()).count();
            const auto path="CIC-"+std::to_string(time)+".png";
            if(std::filesystem::exists(path)) throw std::runtime_error("File already exists");
            ui.view.save(path,Canvas::display);
            notify(demo.t("Im Startordner gespeichert   /   ","Saved in working directory   /   ")+path);
        } catch(const std::exception&) {
            notify(demo.t("PNG konnte nicht gespeichert werden.","Could not save PNG."));
        }
        if(fullscreen) SDL_SetWindowTitle(video.window,notice.c_str());
    }
    void action(int code) {
        dirty=true;
        const bool offline=current.stage==Stage::disconnected;
        if(code==language) { demo.german=!demo.german; return; }
        if(code==cancel) { session.disconnect(); refresh(); return; }
        if(code==Action::connect) { session.connect(); refresh(); return; }
        if(code==full && (offline || current.frame)) { toggle(); return; }
        if(code==save && (offline || current.frame)) { capture(); return; }
        if(code==2 && fullscreen) { toggle(); return; }
        if(!offline && current.stage!=Stage::live) {
            if(code==2) { session.disconnect(); refresh(); return; }
            if(current.stage!=Stage::select || current.ready.empty()) return;
            auto size=current.ready.size();
            if(code==choosePrev || code==13 || code==11) selection=(selection+size-1)%size;
            if(code==chooseNext || code==14 || code==12) selection=(selection+1)%size;
            if(code==start || code==8) { session.start(current.ready.at(selection)); refresh(); }
            return;
        }
        if(offline && code>=row0 && code<row0+demo.rows()) {
            demo.cursor=code-row0;
            code=8;
        }
        if(code>=1 && code<=14) {
            if(offline) demo.input(static_cast<Input>(code));
            else if(!session.send(static_cast<Input>(code)))
                notify(demo.t("Eingabe nicht gesendet.","Input not sent."));
        }
    }
    void run() {
        auto next=Clock::now()+std::chrono::seconds(1);
        for(;;) {
            refresh();
            auto now=Clock::now();
            if(now>=next) {
                if(current.stage==Stage::disconnected) { demo.tick(); dirty=true; }
                next=now+std::chrono::seconds(1);
            }
            if(!notice.empty() && now>=expires) {
                notice.clear();
                SDL_SetWindowTitle(video.window,"Chavder CIC");
                dirty=true;
            }
            if(dirty) render();
            SDL_Event e{};
            if(!SDL_WaitEventTimeout(&e,25)) continue;
            if(e.type==SDL_QUIT) return;
            if(e.type==SDL_WINDOWEVENT) {
                if(e.window.event==SDL_WINDOWEVENT_CLOSE) return;
                dirty=true;
            }
            if(e.type==SDL_KEYDOWN) {
                const int code=shortcut(e.key.keysym);
                if(code && (!e.key.repeat || code==13 || code==14)) action(code);
            }
            if(e.type==SDL_MOUSEWHEEL && e.wheel.y) {
                int amount=e.wheel.direction==SDL_MOUSEWHEEL_FLIPPED ? -e.wheel.y : e.wheel.y;
                action(amount>0?13:14);
            }
            if(e.type==SDL_MOUSEMOTION && !fullscreen) {
                int hit=video.hit(ui,e.motion.x,e.motion.y);
                if(hover!=hit) { hover=hit; dirty=true; }
            }
            if(e.type==SDL_MOUSEBUTTONDOWN && e.button.button==SDL_BUTTON_LEFT) {
                if(fullscreen) {
                    if(e.button.clicks==2) action(full);
                } else action(video.hit(ui,e.button.x,e.button.y));
            }
        }
    }
};

void selfTest(Application& app) {
    auto check=[](bool ok){ if(!ok) throw std::runtime_error("Desktop self-test failed"); };
    auto& d=app.demo;
    d.german=true;
    app.render();
    auto& ui=app.ui;
    const Box whole{0,0,Canvas::W,Canvas::H};
    ui.view.save("cic-demo.png",whole);
    check(ui.hit(573,190)==row0);
    check(pointer(ui,fit(1120,641,false),693,34)==save);
    check(pointer(ui,fit(1120,641,false),170,526)==2);
    check(pointer(ui,fit(1120,641,false),555,219)==row0+1);
    check(pointer(ui,fit(0,0,false),0,0)==0);
    for(const auto b:{fit(1920,1080,false),fit(1030,900,false),fit(2100,716,false)}) {
        for(auto button:ui.buttons) {
            const auto r=button.box;
            check(pointer(ui,b,b.x+(r.x+r.w/2)*b.w/Canvas::W,
                               b.y+(r.y+r.h/2)*b.h/Canvas::H)==button.action);
        }
        check(pointer(ui,b,b.x,b.y-1)==0);
    }
    check(fit(1920,1080,true).h==720);
    app.action(ui.hit(573,190+4*60));
    check(d.page==Demo::vehicle && d.value(2)=="36 km/h");
    app.render();
    ui.view.save("cic-vehicle.png",whole);
    app.action(7);
    d.tick();
    check(d.page==Demo::navigation && d.distance==10);
    app.action(8); d.tick(); check(!d.driving && d.distance==10);
    app.action(6); app.action(8); app.action(8); app.action(8);
    d.tick(); check(d.services.callSeconds()==1);
    app.action(1); app.action(13); app.action(8);
    check(d.page==Demo::radio);
    app.action(language);
    app.render();
    check(!d.german);
    for(auto stage:{Stage::connecting,Stage::empty,Stage::busy,Stage::starting,Stage::offline,
                    Stage::error,Stage::waiting,Stage::booting,Stage::select}) {
        app.current.stage=stage;
        app.current.ready={"sample-a","sample-b"};
        app.render();
        check(ui.hit(50,630)==0);
    }
    app.action(chooseNext);
    check(app.selection==1);
    app.render();
    ui.view.save("cic-choose.png",whole);
    app.current.stage=Stage::live;
    auto frame=std::make_shared<Frame>(Frame{43,std::string(frameBytes,'\0')});
    for(std::size_t i=0;i<frameBytes;i++) frame->rgb[i]=static_cast<char>(i%251);
    app.current.frame=frame;
    app.render();
    app.video.show(ui.view,true);
    for(int row=0;row<height;row++) {
        const auto offset=((row+Canvas::display.y)*Canvas::W+Canvas::display.x)*3;
        check(std::string_view(ui.view.data()+offset,width*3)==
              std::string_view(frame->rgb.data()+row*width*3,width*3));
    }
    ui.view.save("cic-frame.png",Canvas::display);
    // Exercise the real event loop, including a keyboard action between clicks.
    app.current={};
    app.demo=Demo{};
    app.dirty=true;
    const auto id=SDL_GetWindowID(app.video.window);
    auto click=[&](int x,int y) {
        SDL_Event e{};
        e.type=SDL_MOUSEBUTTONDOWN;
        e.button.windowID=id;
        e.button.button=SDL_BUTTON_LEFT;
        e.button.x=x;
        e.button.y=y;
        check(SDL_PushEvent(&e)==1);
    };
    click(547,321); // Navigation
    SDL_Event enter{};
    enter.type=SDL_KEYDOWN;
    enter.key.windowID=id;
    enter.key.keysym.sym=SDLK_RETURN; // Pause route
    check(SDL_PushEvent(&enter)==1);
    click(170,526); // Back
    click(555,219); // Radio
    SDL_Event quit{};
    quit.type=SDL_QUIT;
    check(SDL_PushEvent(&quit)==1);
    app.run();
    check(!d.driving && d.page==Demo::radio);
    std::cout<<"SDL desktop, selection, local controls and synthetic display passed.\n";
}
} // namespace

int main(int argc,char** argv) {
    const std::string_view option=argc==2 ? argv[1] : "";
    const bool test=option=="--self-test";
    if(argc>2 || (argc==2 && !test && option!="--de" && option!="--en")) {
        std::cerr<<"Usage: chavder-cic [--de|--en|--self-test]\n";
        return 2;
    }
    try {
        Application app;
        app.video.open(test);
        app.demo.german=option=="--de";
#if SDL_VERSION_ATLEAST(2, 0, 14)
        if(option.empty()) {
            auto* locales=SDL_GetPreferredLocales();
            if(locales && locales[0].language)
                app.demo.german=std::string_view(locales[0].language)=="de";
            SDL_free(locales);
        }
#endif
        if(test) selfTest(app); else app.run();
    } catch(const std::exception& e) {
        std::cerr<<e.what()<<'\n';
        if(!test) SDL_ShowSimpleMessageBox(SDL_MESSAGEBOX_ERROR,"Chavder CIC",e.what(),nullptr);
        return 1;
    }
    return 0;
}
