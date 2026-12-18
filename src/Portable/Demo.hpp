#pragma once
#include "Client.hpp"
#include "LabServices.hpp"
#include <algorithm>
#include <array>
#include <string>

namespace cic {
// A synthetic controller exercise. No guest required and no network I/O.
class Demo {
public:
    enum Page { home, media, radio, phone, navigation, vehicle, settings };
    Page page = home;
    int cursor = 0;
    bool driving = true, playing = false, tp = false, german = false;
    int station = 0, track = 0, seconds = 0, distance = 0;
    lab::Services services;

    int rows() const {
        constexpr int counts[]={6,2,3,2,2,3,3};
        return counts[page];
    }
    void open(Page target) {
        cursor = target==home && page!=home ? page-1 : 0;
        page = target;
    }
    void tick() {
        seconds=(seconds+1)%86400;
        if(driving) distance=(distance+10)%2400;
        services.tick();
    }
    void input(Input key) {
        switch(key) {
            case Input::menu: case Input::back: case Input::left: open(home); break;
            case Input::media: open(media); break;
            case Input::radio: open(radio); break;
            case Input::phone: open(phone); break;
            case Input::navigation: open(navigation); break;
            case Input::option: open(settings); break;
            case Input::up: case Input::previous: cursor=(cursor+rows()-1)%rows(); break;
            case Input::down: case Input::next: cursor=(cursor+1)%rows(); break;
            case Input::right: case Input::press: activate(); break;
        }
    }
    std::string t(const char* de,const char* en) const { return german ? de : en; }
    std::string item(int row) const {
        switch(page) {
            case home: return title(static_cast<Page>(row+1));
            case media: return row ? t("Nächster Titel","Next track") :
                playing ? t("Pausieren","Pause") : t("Abspielen","Play");
            case radio: return std::array<const char*,3>{"FM  88.4","FM  95.1","FM  102.6"}[row];
            case phone:
                if(row) return t("Trennen","Disconnect");
                switch(services.phone()) {
                    case lab::Phone::idle: return t("Testtelefon koppeln","Pair demo phone");
                    case lab::Phone::paired: return t("Anruf simulieren","Simulate call");
                    case lab::Phone::ringing: return t("Annehmen","Answer");
                    case lab::Phone::active: return t("Auflegen","End call");
                }
                return {};
            case navigation: return row ? t("Zurück zum Start","Reset position") :
                driving ? t("Fahrt pausieren","Pause route") : t("Fahrt fortsetzen","Resume route");
            case vehicle: return row==0 ? t("Reichweite","Range") : row==1 ?
                t("Ø Verbrauch","Avg. consumption") : t("Geschwindigkeit","Speed");
            case settings: return row==0 ? t("Sprache","Language") : row==1 ?
                t("Verkehrsfunk","Traffic programme") : t("Demo zurücksetzen","Reset demo");
        }
        return {};
    }
    std::string title(Page p) const {
        switch(p) {
            case home: return t("Hauptmenü","Main menu");
            case media: return t("CD / Multimedia","CD / Multimedia");
            case radio: return "Radio";
            case phone: return t("Telefon","Telephone");
            case navigation: return "Navigation";
            case vehicle: return t("Fahrzeuginfo","Vehicle information");
            case settings: return t("Einstellungen","Settings");
        }
        return {};
    }
    std::string value(int row) const {
        if(page==vehicle) {
            if(row==0) return "600 km";
            if(row==1) return t("6,0 l/100 km","6.0 l/100 km");
            return driving ? "36 km/h" : "0 km/h";
        }
        if(page==radio && row==station) return "FM";
        if(page==settings && row==0) return t("Deutsch","English");
        if(page==settings && row==1) return tp?t("Ein","On"):t("Aus","Off");
        return {};
    }
private:
    void activate() {
        switch(page) {
            case home: open(static_cast<Page>(cursor+1)); break;
            case navigation: if(cursor) distance=0; else driving=!driving; break;
            case media: if(cursor) track=(track+1)%3; else playing=!playing; break;
            case radio: station=cursor; break;
            case phone:
                if(cursor) services.unpair();
                else switch(services.phone()) {
                    case lab::Phone::idle: services.pair(); break;
                    case lab::Phone::paired: services.incoming(); break;
                    case lab::Phone::ringing: services.accept(); break;
                    case lab::Phone::active: services.hangUp(); break;
                }
                break;
            case vehicle: break;
            case settings:
                if(!cursor) german=!german;
                else if(cursor==1) tp=!tp;
                else { bool language=german; *this=Demo{}; german=language; }
                break;
        }
    }
};
} // namespace cic
