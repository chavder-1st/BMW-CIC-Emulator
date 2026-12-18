#pragma once
#include "Canvas.hpp"
#include "Demo.hpp"
#include "Session.hpp"
#include <cmath>

namespace cic {
enum Action { ignition=28, traffic=56, connect=100, cancel, start, save, full, language, choosePrev, chooseNext, row0=200 };
struct Button { Box box; int action; };

class Dashboard {
    static constexpr int ice=0xeaf0f6, muted=0x9caec0, mint=0x7fe3cc, amber=0xffac55;
    int hover=0;
    void key(Box b,const std::string& name,int code,bool accent=false,bool active=true) {
        if(active) buttons.push_back({b,code});
        const bool over=active && hover==code;
        view.rect(b,!active ? 0x18202b : accent ? (over?0xaff7e5:mint) :
            (over ? 0x405063 : 0x222e3d),10);
        view.text(name,b,17,!active ? 0x778490 : accent ? 0x0d2221 : ice,true,Align::center);
    }
    void demoDisplay(const Demo& d) {
        const auto focus=d.page==Demo::home ? static_cast<Demo::Page>(d.cursor+1) : d.page;
        const int accent=focus==Demo::navigation ? mint : focus==Demo::phone ? 0x83caff : amber;
        view.rect(Canvas::display,0x101923);
        view.rect({32,82,460,480},0x151f2c);
        view.rect({32,82,460,5},accent);
        view.text("CIC   /   SIMULATION",{68,113,342,28},16,accent,true);
        const int cx=260,cy=315;
        for(int i=0;i<81;++i) {
            double a=2.32+i*.06;
            auto x=[&](int r){return cx+static_cast<int>(std::cos(a)*r);};
            auto y=[&](int r){return cy+static_cast<int>(std::sin(a)*r);};
            int tick=i%10==0?138:148;
            int color=i<=(d.driving ? 36 : 0)?accent:0x415260;
            view.line(x(tick),y(tick),x(157),y(157),color);
            view.line(x(tick)+1,y(tick),x(157)+1,y(157),color);
        }
        auto center=[&](const std::string& s,int y,int size,int c) {
            view.text(s,{60,y,400,size+18},size,c,true,Align::center);
        };
        if(d.page==Demo::phone) {
            const auto phone=d.services.phone();
            center(phone==lab::Phone::idle ? "TEL" : "Alex",257,50,ice);
            center(phone==lab::Phone::active ? std::to_string(d.services.callSeconds())+" s" :
                phone==lab::Phone::ringing ? d.t("Klingelt","Ringing") : d.t("Testgerät","Demo phone"),328,19,accent);
        } else if(d.page==Demo::radio) {
            center(d.item(d.station),273,37,ice);
            center(d.t("Kein Empfang","No signal"),333,18,accent);
        } else if(d.page==Demo::media) {
            center(d.t("Titel ","Track ")+std::to_string(d.track+1),272,39,ice);
            center(d.playing ? d.t("Spielt","Playing") : d.t("Pause","Paused"),330,18,accent);
        } else {
            center(d.driving ? "36" : "0",242,86,ice);
            center("km/h",341,20,accent);
        }
        center(d.page==Demo::navigation ? std::to_string(d.distance)+" m   /   2400 m" :
            d.title(focus),458,24,ice);
        center(d.t("Demodaten · Kein Fahrzeug","Demo data · No vehicle"),498,15,muted);
        view.text(d.title(d.page),{534,106,515,50},31,ice,true);
        int minutes=(15*60+17+d.seconds/60)%(24*60);
        auto two=[](int n){return (n<10?"0":"")+std::to_string(n);};
        view.text(std::string(d.tp?"TP     ":"")+two(minutes/60)+":"+two(minutes%60),
            {1050,106,213,50},23,muted,true,Align::right);
        view.rect({535,169,730,1},0x394554);
        for(int i=0;i<d.rows();++i) {
            Box b{520,182+60*i,762,55};
            buttons.push_back({b,row0+i});
            const bool chosen=d.cursor==i;
            if(chosen || hover==row0+i) view.rect(b,chosen?0x2b3743:0x1e2b38,7);
            if(chosen) view.rect({520,b.y+5,5,45},accent,2);
            view.text(d.item(i),{546,b.y,486,55},26,chosen?ice:0xc2ced9,chosen);
            view.text(d.page==Demo::home ? ">" : d.value(i),{1035,b.y,218,55},22,
                      chosen?accent:muted,true,Align::right);
        }
        if(d.page!=Demo::home) {
            if(d.page==Demo::navigation) {
                view.rect({545,404,700,7},0x374858,3);
                view.rect({545,404,700*d.distance/2400,7},mint,3);
            }
            view.text(d.t("Offline-Demo   /   Keine Echtzeitdaten oder Audioausgabe",
                          "Offline demo   /   No live data or audio output"),{545,487,742,42},18,muted);
        }
    }

    void message(const Snapshot& s,const Demo& d, std::size_t selection,bool lab) {
        auto t=[&](const char* de,const char* en){return d.t(de,en);};
        view.rect(Canvas::display,0x121e2c);
        std::string title,hint;
        switch(s.stage) {
            case Stage::select:
                title=t("CIC auswählen","Select a CIC");
                hint=s.ready.at(selection); break;
            case Stage::empty:
                title=t("Kein CIC bereit","No CIC ready");
                hint=t("Richte zuerst eine CIC-Umgebung in IDEmu ein.","Prepare a CIC environment in IDEmu first."); break;
            case Stage::busy:
                title=t("Anderes System aktiv","Another system is running");
                hint=t("Wechsle in IDEmu zu einem CIC.","Select a CIC in IDEmu."); break;
            case Stage::booting: case Stage::starting:
                title=t("CIC startet","Booting CIC");
                hint=std::to_string(s.progress)+(lab?" / 6":" %"); break;
            case Stage::waiting: title=t("Warte auf Bild","Waiting for display"); break;
            case Stage::offline:
                title=t("IDEmu ist offline","IDEmu is offline");
                hint=t("Starte IDEmu lokal auf Port 8765 und versuche es erneut.",
                       "Start IDEmu locally on port 8765, then try again."); break;
            case Stage::error:
                title=t("Verbindung unterbrochen","Connection interrupted");
                hint=t("Prüfe das aktive CIC in IDEmu.","Check the active CIC in IDEmu."); break;
            default: title=t("Verbinde mit IDEmu","Connecting to IDEmu"); break;
        }
        view.text(lab?"CIC LAB    /    OFFLINE":"IDEmu    /    127.0.0.1",{96,168,1130,42},18,mint,true);
        view.text(title,{96,222,1150,72},46,ice,true);
        view.text(hint,{96,304,1145,54},23,muted);
        if(s.stage==Stage::select) {
            key({96,397,65,56},"<",choosePrev,false,s.ready.size()>1);
            view.text(std::to_string(selection+1)+" / "+std::to_string(s.ready.size()),
                      {161,397,110,56},18,ice,true,Align::center);
            key({271,397,65,56},">",chooseNext,false,s.ready.size()>1);
            key({363,397,220,56},t("CIC starten","Start CIC"),start,true);
        }
        if(s.stage==Stage::offline || s.stage==Stage::error || s.stage==Stage::busy || s.stage==Stage::empty)
            key({96,397,235,56},t("Erneut versuchen","Retry"),connect,true);
    }
public:
    Canvas view;
    std::vector<Button> buttons;
    int hit(int x,int y) const {
        for(auto& btn:buttons) if(btn.box.contains(x,y)) return btn.action;
        return 0;
    }
    void render(const Snapshot& s,const Demo& d,std::size_t selection,int hot,const std::string& notice,bool lab=false) {
        hover=hot;
        buttons.clear();
        const bool offline=!lab && s.stage==Stage::disconnected;
        const bool usable=offline || s.stage==Stage::live;
        const bool canSave=offline || s.frame;
        view.rect({0,0,Canvas::W,Canvas::H},0x0a1018);
        for(int i=0;i<3;i++) view.rect({32+9*i,32-i*4,5,16+i*4},mint,2);
        view.text("Chavder CIC",{76,14,285,53},27,ice,true);
        view.rect({310,37,10,10},offline ? amber : usable ? mint : muted,5);
        std::string label=offline ? "DEMO" : s.stage==Stage::live ? "IDEmu   /   LIVE" :
            s.stage==Stage::booting ? "IDEmu   /   "+std::to_string(s.progress)+" %" : "IDEmu";
        if(lab) {
            label=usable ? "LAB   /   LIVE" : "LAB   /   "+std::to_string(s.progress)+"/6";
            key({466,20,126,44},d.t("Zündung  I","Ignition  I"),ignition,false,usable);
            key({602,20,75,44},"TP  P",traffic,false,usable);
        }
        view.text(label,{331,22,lab?132:300,40},16,muted,true);
        key({687,20,70,44},d.german?"DE":"EN",language);
        key({769,20,135,44},d.t("Bild sichern","Save PNG"),save,false,canSave);
        key({916,20,150,44},d.t("Nur Display","Display only"),full,false,canSave);
        key({1078,20,234,44},lab ? d.t("Labor beenden","Quit lab") : offline ? d.t("IDEmu verbinden","Connect IDEmu") :
            usable ? d.t("Trennen","Disconnect") : d.t("Zur Demo","Back to demo"),offline?connect:cancel,offline);
        if(offline) demoDisplay(d);
        else if(s.frame) view.guest(*s.frame);
        else message(s,d,selection,lab);
        const char* names[]={"MENU","BACK","OPTION","MEDIA","RADIO","TEL","NAV"};
        for(int i=0;i<7;i++) key({32+i*123,602,112,60},names[i],i+1,false,usable);
        key({927,625,64,44},"<",11,false,usable);
        key({999,576,62,43},"-",13,false,usable);
        key({999,625,62,43},"OK",8,true,usable);
        key({999,674,62,43},"+",14,false,usable);
        key({1069,625,64,44},">",12,false,usable);
        key({1159,602,73,60},d.t("Auf","Up"),9,false,usable);
        key({1240,602,72,60},d.t("Ab","Down"),10,false,usable);
        view.text(notice.empty()?d.t("Scrollen  Drehen       Enter  OK       Esc  Zurück       F11  Nur Display",
            "Scroll  Rotate       Enter  OK       Esc  Back       F11  Display only"):notice,
            {33,687,855,39},18,notice.empty()?muted:mint);
        view.rect({32,742,1280,1},0x273442);
    }
};
} // namespace cic
