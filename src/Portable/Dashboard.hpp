#pragma once
#include "Panel.hpp"
#include "Session.hpp"
#include <cmath>

namespace cic {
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
    Dial dial;
    bool dialEnabled=false;
    std::vector<Button> buttons;
    int hit(int x,int y) const {
        if(dialEnabled) {
            if(const int code=Dial::hit(x,y)) return code;
        }
        for(auto& btn:buttons) if(btn.box.contains(x,y)) return btn.action;
        return 0;
    }
    void render(const Snapshot& s,const Demo& d,std::size_t selection,int hot,const std::string& notice,bool lab=false) {
        hover=hot;
        buttons.clear();
        const bool offline=!lab && s.stage==Stage::disconnected;
        const bool usable=offline || s.stage==Stage::live;
        dialEnabled=usable;
        const bool canSave=offline || s.frame;
        view.rect({0,0,Canvas::W,Canvas::H},0x0a1018);
        for(int i=0;i<3;i++) view.rect({32+9*i,32-i*4,5,16+i*4},ice,2);
        view.text("Chavder CIC",{76,14,285,53},27,ice,true);
        view.rect({310,37,10,10},offline ? amber : usable ? mint : muted,5);
        std::string label=offline ? d.t("UNABHÄNGIGE SIMULATION","INDEPENDENT SIMULATION") : s.stage==Stage::live ? "IDEmu   /   LIVE" :
            s.stage==Stage::booting ? "IDEmu   /   "+std::to_string(s.progress)+" %" : "IDEmu";
        if(lab) {
            label=usable ? "LAB   /   LIVE" : "LAB   /   "+std::to_string(s.progress)+"/6";
            key({466,20,126,44},d.t("Zündung  I","Ignition  I"),ignition,false,usable);
            key({602,20,75,44},"TP  P",traffic,false,usable);
        }
        view.text(label,{331,22,lab?132:345,40},16,muted,true);
        key({687,20,70,44},d.german?"DE":"EN",language);
        key({769,20,135,44},d.t("Bild sichern","Save PNG"),save,false,canSave);
        key({916,20,150,44},d.t("Nur Display","Display only"),full,false,canSave);
        key({1078,20,234,44},lab ? d.t("Labor beenden","Quit lab") : offline ? d.t("IDEmu verbinden","Connect IDEmu") :
            usable ? d.t("Trennen","Disconnect") : d.t("Zur Demo","Back to demo"),offline?connect:cancel,false);
        Panel panel{view,buttons,hover};
        if(offline) panel.menu(d);
        else if(s.frame) view.guest(*s.frame);
        else message(s,d,selection,lab);
        panel.controls(d,dial,usable,notice);
    }
};
} // namespace cic
