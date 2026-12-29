#pragma once
#include "Client.hpp"
#include "F30Profile.hpp"
#include "LabServices.hpp"
#include <algorithm>
#include <array>
#include <iterator>
#include <optional>
#include <string>

namespace cic {
// Local controls and synthetic data only. This model never sends guest input.
class Demo {
public:
    enum Page { home, media, radio, phone, navigation, office, connected, vehicle,
                settings, profile, trip, version, external, options, message,
                fm, am, presets, tone };
    Page page = home;
    int cursor = navigation-1;
    bool driving = true, playing = false, tp = false, german = false;
    int station = 0, track = 0, seconds = 0, distance = 0;
    lab::Services services;

    int rows() const {
        constexpr int counts[]={8,3,4,2,2,1,2,3,3,6,5,2,3,2,2,3,3,3,2};
        static_assert(std::size(counts)==tone+1);
        return counts[page];
    }
    // The top-level category also determines the accent for deeper screens.
    Page focus() const {
        return static_cast<Page>(1+(depth ? parents[0].cursor : cursor));
    }
    bool hasChild(int row) const { return child(row).has_value(); }
    const char* radioBand() const { return station<3 ? "FM" : "AM"; }

    void tick() {
        seconds=(seconds+1)%86400;
        if(driving) {
            distance=(distance+stepMetres)%routeMetres;
            tripMetres=std::min(tripMetres+stepMetres,rangeMetres);
            if(tripMetres==rangeMetres) driving=false;
        }
        services.tick();
    }

    void input(Input key) {
        switch(key) {
            case Input::menu: toMenu(); break;
            case Input::back: case Input::left: back(); break;
            case Input::media: shortcut(media); break;
            case Input::radio: shortcut(radio); break;
            case Input::phone: shortcut(phone); break;
            case Input::navigation: shortcut(navigation); break;
            case Input::option:
                if(page==options) back();
                else enter(options);
                break;
            case Input::up: case Input::previous: cursor=std::max(0,cursor-1); break;
            case Input::down: case Input::next: cursor=std::min(rows()-1,cursor+1); break;
            case Input::right: case Input::press:
                if(key==Input::right && page==radio) enter(options);
                else if(auto next=child(cursor)) enter(*next);
                else if(key==Input::press) activate();
                break;
        }
    }

    std::string t(const char* de,const char* en) const { return german ? de : en; }
    std::string title(Page p) const {
        switch(p) {
            case home: return t("Hauptmenü","Main menu");
            case media: return "CD/Multimedia";
            case radio: return "Radio";
            case phone: return t("Telefon","Telephone");
            case navigation: return "Navigation";
            case office: return "Office";
            case connected: return "ConnectedDrive";
            case vehicle: return t("Fahrzeuginfo","Vehicle information");
            case settings: return t("Einstellungen","Settings");
            case profile: return t("Fahrzeugprofil","Vehicle profile");
            case trip: return t("Bordcomputer","Trip computer");
            case version: return t("Versionsreferenz","Version reference");
            case external: return t("Externe Geräte","External devices");
            case options: return t("Optionen","Options");
            case message: return t("Testnachricht","Demo message");
            case fm: return "FM";
            case am: return "AM";
            case presets: return t("Gespeicherte Sender","Stored stations");
            case tone: return t("Klang","Tone");
        }
        return {};
    }
    std::string item(int row) const {
        if(row<0 || row>=rows()) return {};
        if(auto target=child(row)) return title(*target);
        switch(page) {
            case media: return row ? t("Nächster Titel","Next track") :
                playing ? t("Pausieren","Pause") : t("Abspielen","Play");
            case fm: case am: case presets:
                return std::array<const char*,6>{"FM  88.4","FM  95.1","FM  102.6",
                                                 "AM  531","AM  810","AM  1215"}[stationAt(row)];
            case tone: return row ? t("Höhen","Treble") : t("Bässe","Bass");
            case phone:
                if(row) return t("Trennen","Disconnect");
                switch(services.phone()) {
                    case lab::Phone::idle: return t("Testtelefon koppeln","Pair demo phone");
                    case lab::Phone::paired: return t("Anruf simulieren","Simulate call");
                    case lab::Phone::ringing: return t("Annehmen","Answer");
                    case lab::Phone::active: return t("Auflegen","End call");
                }
                return {};
            case navigation:
                if(row) return t("Zurück zum Start","Reset position");
                if(tripMetres==rangeMetres) return t("Neue Testfahrt","New demo trip");
                return driving ? t("Fahrt pausieren","Pause route") : t("Fahrt fortsetzen","Resume route");
            case connected: return row ? t("Test zurücksetzen","Clear test") :
                t("Dienst lokal testen","Test local service");
            case settings: case options:
                return row==0 ? t("Sprache","Language") : row==1 ?
                    t("Verkehrsfunk","Traffic programme") : t("Demo zurücksetzen","Reset demo");
            case profile: {
                constexpr const char* labels[][2]={
                    {"Modell","Model"}, {"Baureihe","Series"}, {"Baujahr","Year built"},
                    {"Produktionsmonat","Production month"}, {"System","System"}
                };
                return labels[row][german ? 0 : 1];
            }
            case trip: {
                constexpr const char* labels[][2]={
                    {"Reichweite","Range"}, {"Ø Verbrauch","Avg. consumption"},
                    {"Geschwindigkeit","Speed"}, {"Tankinhalt","Fuel remaining"},
                    {"Strecke","Trip distance"}
                };
                return labels[row][german ? 0 : 1];
            }
            case version: return row ? F30Profile::build : F30Profile::revision;
            case external: return row==0 ? "USB" : row==1 ? "Bluetooth" : t("AUX vorn","Front AUX");
            case message: return row ? t("Strecke","Distance") : t("Testrunde bereit","Demo route ready");
            case home: case radio: case office: case vehicle: return {};
        }
        return {};
    }
    std::string value(int row) const {
        if(row<0 || row>=rows()) return {};
        switch(page) {
            case media:
                if(row==2) return "AUX";
                if(row==0) return t("Titel ","Track ")+std::to_string(track+1);
                break;
            case fm: case am: case presets:
                if(stationAt(row)==station) return radioBand();
                break;
            case tone: return std::to_string(levels[row]);
            case phone:
                if(!row && services.phone()==lab::Phone::active)
                    return std::to_string(services.callSeconds())+" s";
                break;
            case navigation: if(!row) return std::to_string(distance)+" m"; break;
            case connected:
                if(row) return {};
                switch(services.service()) {
                    case lab::Service::idle: return t("Bereit","Ready");
                    case lab::Service::pending: return t("Warten","Pending");
                    case lab::Service::received: return t("Empfangen","Received");
                }
                break;
            case settings: case options:
                if(row==0) return t("Deutsch","English");
                if(row==1) return tp?t("Ein","On"):t("Aus","Off");
                break;
            case profile:
                if(row==0) return F30Profile::model;
                if(row==1) return F30Profile::series;
                if(row==2) return F30Profile::year;
                if(row==3) return t("Unbekannt","Unknown");
                if(row==4) return F30Profile::system;
                break;
            case trip: {
                const int remaining=rangeMetres-tripMetres;
                if(row==0) return std::to_string((remaining+500)/1000)+" km";
                if(row==1) return decimal(consumption)+" l/100 km";
                if(row==2) return std::to_string(driving ? stepMetres*3600/1000 : 0)+" km/h";
                if(row==3) return decimal((remaining*consumption+50000)/100000)+" l";
                return decimal((tripMetres+50)/100)+" km";
            }
            case external: return row==2 ? t("Aktiv","Active") : t("Nicht verbunden","Not connected");
            case message: if(row) return decimal(routeMetres/100)+" km"; break;
            default: break;
        }
        return {};
    }

private:
    // Presets reference the same synthetic stations as the band lists.
    int stationAt(int row) const {
        if(page==presets) return std::array<int,3>{1,4,2}[row];
        return page==am ? row+3 : row;
    }
    std::array<int,2> levels{};

    // The route loops, but cumulative distance and fuel remain linked until reset.
    static constexpr int stepMetres=10, routeMetres=2400, rangeMetres=600000;
    static constexpr int consumption=60; // decilitres per 100 km
    int tripMetres=0;
    std::string decimal(int tenths) const {
        return std::to_string(tenths/10)+(german?",":".")+std::to_string(tenths%10);
    }

    struct Position { Page page; int cursor; };
    // Deepest path: Home / Vehicle / Profile / Version / Options.
    std::array<Position,4> parents{};
    std::size_t depth=0;
    std::optional<Page> child(int row) const {
        if(row<0 || row>=rows()) return {};
        if(page==home) return static_cast<Page>(row+1);
        if(page==radio) return std::array<Page,4>{fm,am,presets,tone}[row];
        if(page==vehicle) return std::array<Page,3>{profile,trip,version}[row];
        if(page==profile && row==5) return version;
        if(page==media && row==2) return external;
        if(page==office) return message;
        return {};
    }
    void enter(Page next) {
        if(depth==parents.size()) return;
        parents[depth++]={page,cursor};
        page=next;
        cursor=0;
    }
    void back() {
        if(!depth) return;
        const auto parent=parents[--depth];
        page=parent.page;
        cursor=parent.cursor;
    }
    void toMenu() {
        cursor=page==home ? 0 : focus()-1;
        depth=0;
        page=home;
    }
    void shortcut(Page category) {
        toMenu();
        cursor=category-1;
        enter(category);
    }

    void activate() {
        switch(page) {
            case navigation:
                if(cursor) distance=0;
                else {
                    if(tripMetres==rangeMetres) tripMetres=distance=0;
                    driving=!driving;
                }
                break;
            case media: if(cursor) track=(track+1)%3; else playing=!playing; break;
            case fm: case am: case presets: station=stationAt(cursor); break;
            case tone: levels[cursor]=levels[cursor]==1 ? -1 : levels[cursor]+1; break;
            case phone:
                if(cursor) services.unpair();
                else switch(services.phone()) {
                    case lab::Phone::idle: services.pair(); break;
                    case lab::Phone::paired: services.incoming(); break;
                    case lab::Phone::ringing: services.accept(); break;
                    case lab::Phone::active: services.hangUp(); break;
                }
                break;
            case connected:
                if(cursor) services.clearService();
                else services.requestService();
                break;
            case settings: case options:
                if(!cursor) german=!german;
                else if(cursor==1) tp=!tp;
                else { bool language=german; *this=Demo{}; german=language; }
                break;
            default: break;
        }
    }
};
} // namespace cic
