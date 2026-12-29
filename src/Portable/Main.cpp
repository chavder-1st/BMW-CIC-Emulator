#define SDL_MAIN_HANDLED
#include <SDL.h>
#include "Dashboard.hpp"
#include "Updates.hpp"
#include "Pipe.hpp"
#include <optional>
#include <chrono>
#include <cstdlib>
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

// The guest only starts after the host has handled the update prompt.
bool allowStart(SDL_Window* window,bool de,const updates::Notice& notice,
                decltype(&SDL_ShowMessageBox) show=SDL_ShowMessageBox,
                decltype(&SDL_OpenURL) open=SDL_OpenURL) {
    const char* title=notice.required ? (de?"Update erforderlich":"Update required")
                                     : (de?"Update verfügbar":"Update available");
    std::string message="Chavder CIC "+notice.version;
    message+=de?" ist auf GitHub verfügbar.":" is available on GitHub.";
    if(notice.required)
        message+=de?"\nInstalliere die neue Version, bevor du die App wieder öffnest.":
                    "\nInstall the new version before reopening the app.";
    const SDL_MessageBoxButtonData buttons[]={
        {SDL_MESSAGEBOX_BUTTON_RETURNKEY_DEFAULT,1,de?"Release öffnen":"Open release"},
        {SDL_MESSAGEBOX_BUTTON_ESCAPEKEY_DEFAULT,0,notice.required?(de?"Beenden":"Quit"):(de?"Später":"Later")}
    };
    SDL_MessageBoxData dialog{SDL_MESSAGEBOX_INFORMATION,window,title,message.c_str(),2,buttons,nullptr};
    int choice=-1;
    const auto url=updates::releaseUrl(notice);
    if(url.empty()) return true;
    if(show(&dialog,&choice)!=0 || (choice==1 && open(url.c_str())!=0))
        SDL_ShowSimpleMessageBox(SDL_MESSAGEBOX_INFORMATION,title,url.c_str(),window);
    return !notice.required;
}

struct Application {
    Video video;
    Dashboard ui;
    Demo demo;
    std::optional<Session> session;
    std::optional<Pipe> lab;
    bool quit=false,trafficRequested=false;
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
        auto updated=lab ? lab->poll() : session->snapshot();
        if(current.stage!=updated.stage || current.progress!=updated.progress ||
           current.frame!=updated.frame || current.ready!=updated.ready) {
            if(current.ready!=updated.ready) selection=0;
            if(updated.stage!=Stage::live) trafficRequested=false;
            current=std::move(updated);
            if(fullscreen && !current.frame && current.stage!=Stage::disconnected) toggle();
            dirty=true;
        }
    }
    void render() {
        ui.render(current,demo,selection,hover,notice,lab.has_value());
        video.show(ui.view,fullscreen);
        dirty=false;
    }
    void capture() {
        try {
            // Always save the displayed pixels, before drawing the next frame.
            const auto time=std::chrono::duration_cast<std::chrono::milliseconds>(
                std::chrono::system_clock::now().time_since_epoch()).count();
            const auto name="CIC-"+std::to_string(time)+".png";
            auto path=std::filesystem::path(name);
#ifdef __APPLE__
            // Finder starts bundles in /, which cannot hold user captures.
            if(std::filesystem::current_path()=="/") {
                if(const auto home=std::getenv("HOME"); home && *home=='/') {
                    path=std::filesystem::path(home)/"Pictures"/"Chavder CIC"/name;
                    std::filesystem::create_directories(path.parent_path());
                }
            }
#endif
            if(std::filesystem::exists(path)) throw std::runtime_error("File already exists");
            ui.view.save(path.string(),Canvas::display);
            notify((path.has_parent_path() ? demo.t("Bilder / Chavder CIC / ","Pictures / Chavder CIC / ") :
                                            demo.t("Im Startordner gespeichert   /   ","Saved in working directory   /   "))+name);
        } catch(const std::exception&) {
            notify(demo.t("PNG konnte nicht gespeichert werden.","Could not save PNG."));
        }
        if(fullscreen) SDL_SetWindowTitle(video.window,notice.c_str());
    }
    void action(int code) {
        dirty=true;
        const bool offline=!lab && current.stage==Stage::disconnected;
        if(code==language) { demo.german=!demo.german; return; }
        if(code==full && (offline || current.frame)) { toggle(); return; }
        if(code==save && (offline || current.frame)) { capture(); return; }
        if(code==2 && fullscreen) { toggle(); return; }
        if(lab) {
            if(code==cancel) { quit=true; return; }
            if(current.stage!=Stage::live) return;
            if(code==traffic) {
                trafficRequested=!trafficRequested;
                lab->send(trafficRequested?56:57);
                notify(trafficRequested ? demo.t("TP angefordert","TP requested") :
                                          demo.t("TP aus angefordert","TP off requested"));
            } else if(code==ignition) {
                lab->send(28);
                notify(demo.t("Virtuelle Zündung angefordert. Das Display kann kurz ausgehen.",
                              "Virtual ignition requested. The display may briefly go dark."));
            } else if(code>=1 && code<=14) lab->send(code);
            return;
        }
        if(code==cancel) { session->disconnect(); refresh(); return; }
        if(code==Action::connect) { session->connect(); refresh(); return; }
        if(!offline && current.stage!=Stage::live) {
            if(code==2) { session->disconnect(); refresh(); return; }
            if(current.stage!=Stage::select || current.ready.empty()) return;
            auto size=current.ready.size();
            if(code==choosePrev || code==13 || code==11) selection=(selection+size-1)%size;
            if(code==chooseNext || code==14 || code==12) selection=(selection+1)%size;
            if(code==start || code==8) { session->start(current.ready.at(selection)); refresh(); }
            return;
        }
        if(offline && code>=row0 && code<row0+demo.rows()) {
            demo.cursor=code-row0;
            code=8;
        }
        if(code>=1 && code<=14) {
            if(offline) demo.input(static_cast<Input>(code));
            else if(!session->send(static_cast<Input>(code)))
                notify(demo.t("Eingabe nicht gesendet.","Input not sent."));
        }
    }
    void run() {
        auto next=Clock::now()+std::chrono::seconds(1);
        while(!quit) {
            refresh();
            auto now=Clock::now();
            if(now>=next) {
                if(!lab && current.stage==Stage::disconnected) { demo.tick(); dirty=true; }
                next=now+std::chrono::seconds(1);
            }
            if(!notice.empty() && now>=expires) {
                notice.clear();
                SDL_SetWindowTitle(video.window,lab?"Chavder CIC Lab":"Chavder CIC");
                dirty=true;
            }
            if(dirty) render();
            SDL_Event e{};
            if(!SDL_WaitEventTimeout(&e,lab?5:25)) continue;
            if(e.type==SDL_QUIT) return;
            if(e.type==SDL_WINDOWEVENT) {
                if(e.window.event==SDL_WINDOWEVENT_CLOSE) return;
                dirty=true;
            }
            if(e.type==SDL_KEYDOWN) {
                const auto key=e.key.keysym;
                const int code=lab && key.sym==SDLK_i ? ignition :
                               lab && key.sym==SDLK_p ? traffic : shortcut(key);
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
    const auto later=[](const SDL_MessageBoxData* data,int* selected){
        *selected=0;
        return data->numbuttons==2?0:-1;
    };
    const auto openPage=[](const SDL_MessageBoxData*,int* selected){ *selected=1; return 0; };
    static int opened=0;
    const auto browser=[](const char* url){
        if(std::string_view(url)=="https://github.com/chavder-1st/BMW-CIC-Emulator/releases/tag/v9.8.7") ++opened;
        return 0;
    };
    for(bool required:{true,false}) {
        check(allowStart(nullptr,true,{"9.8.7",required},later,browser)==!required);
        check(allowStart(nullptr,false,{"9.8.7",required},openPage,browser)==!required);
    }
    check(opened==2);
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

// This mode uses only a deterministic fixture and the SDL dummy display.
void pipeTest(Application& app) {
    auto check=[](bool ok){ if(!ok) throw std::runtime_error("Lab display test failed"); };
    auto event=[&](SDL_Keycode key,bool tilt=false) {
        SDL_Event e{};
        if(key==SDLK_UNKNOWN) e.type=SDL_QUIT;
        else {
            e.type=SDL_KEYDOWN;
            e.key.windowID=SDL_GetWindowID(app.video.window);
            e.key.keysym.sym=key;
            if(key==SDLK_s) e.key.keysym.mod=KMOD_CTRL;
            if(tilt) e.key.keysym.mod=KMOD_SHIFT;
        }
        check(SDL_PushEvent(&e)==1);
    };
    check(!app.session && app.lab);
    // A window close must be processed even while the first frame is missing.
    SDL_FlushEvents(SDL_FIRSTEVENT,SDL_LASTEVENT);
    event(SDLK_UNKNOWN);
    app.run();
    check(app.current.stage==Stage::booting && app.ui.hit(70,620)==0);
    app.action(1);
    bool splash=false;
    const auto deadline=Clock::now()+std::chrono::seconds(8);
    while(Clock::now()<deadline) {
        app.refresh();
        if(app.dirty) app.render();
        const auto& s=app.current;
        if(s.stage==Stage::booting && s.frame) {
            check(s.progress==4 && s.frame->sequence==0xf0010001);
            app.action(ignition);
            splash=true;
        }
        if(s.stage==Stage::live && s.frame && s.frame->sequence==0xf0010002) break;
        SDL_Delay(1);
    }
    const auto& s=app.current;
    check(splash && s.stage==Stage::live && s.frame && s.frame->sequence==0xf0010002);
    check(app.ui.hit(70,620)==1 && app.ui.hit(1140,35)==cancel);
    for(int y=0;y<height;++y) {
        const auto offset=((y+Canvas::display.y)*Canvas::W+Canvas::display.x)*3;
        for(int x=0;x<width*3;++x)
            check(static_cast<unsigned char>(app.ui.view.data()[offset+x])==x%256);
    }
    app.action(language);
    check(app.demo.german);
    app.video.show(app.ui.view,true);
    for(auto key:{SDLK_m,SDLK_ESCAPE,SDLK_o,SDLK_d,SDLK_r,SDLK_t,SDLK_n,SDLK_RETURN,
                  SDLK_UP,SDLK_DOWN,SDLK_LEFT,SDLK_RIGHT})
        event(key,key==SDLK_UP || key==SDLK_DOWN);
    event(SDLK_UP);
    event(SDLK_DOWN);
    for(auto key:{SDLK_i,SDLK_p,SDLK_p,SDLK_s,SDLK_UNKNOWN}) event(key);
    app.run();
}
} // namespace

int main(int argc,char** argv) {
    const std::string_view option=argc==2 ? argv[1] : "";
    const bool pipeCheck=option=="--lab-self-test";
    const bool direct=option=="--lab" || option=="--lab-de" || pipeCheck;
    const bool test=option=="--self-test" || pipeCheck;
    if(argc>2 || (argc==2 && !direct && !test && option!="--de" && option!="--en")) {
        std::cerr<<"Usage: chavder-cic [--de|--en|--lab|--lab-de|--self-test]\n";
        return 2;
    }
    try {
        Application app;
        if(direct) {
            app.lab.emplace();
            app.current.stage=Stage::booting;
        }
        app.video.open(test);
        if(direct) SDL_SetWindowTitle(app.video.window,"Chavder CIC Lab");
        app.demo.german=option=="--de" || option=="--lab-de";
#if SDL_VERSION_ATLEAST(2, 0, 14)
        if(option.empty() || option=="--lab") {
            auto* locales=SDL_GetPreferredLocales();
            if(locales && locales[0].language)
                app.demo.german=std::string_view(locales[0].language)=="de";
            SDL_free(locales);
        }
#endif
        if(!test) {
            auto notice=updates::check();
            if(notice && !allowStart(app.video.window,app.demo.german,*notice)) return 0;
        }
        if(app.lab) app.lab->ready();
        else app.session.emplace();
        if(pipeCheck) pipeTest(app);
        else if(test) selfTest(app);
        else app.run();
        if(app.lab) app.lab->stop();
    } catch(const std::exception& e) {
        std::cerr<<e.what()<<'\n';
        if(!test && !direct) SDL_ShowSimpleMessageBox(SDL_MESSAGEBOX_ERROR,"Chavder CIC",e.what(),nullptr);
        return 1;
    }
    return 0;
}
