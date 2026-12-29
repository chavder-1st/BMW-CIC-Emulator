#include "Controller.hpp"
#include "Demo.hpp"
#include <iostream>
#include <stdexcept>

namespace {
using namespace cic;

void expect(bool ok,const char* why) {
    if(!ok) throw std::runtime_error(why);
}

void rotate(Demo& d,int count) {
    const auto key=count<0 ? Input::previous : Input::next;
    for(int n=0;n<std::abs(count);++n) d.input(key);
}

// Visit every branch with both entry methods. A parent must keep its cursor
// even after navigating through Options at the deepest level.
void checkMenu(Demo d,int depth=0) {
    expect(depth<=3 && d.rows()>0 && d.rows()<=8,"invalid menu depth or size");
    const auto page=d.page;
    rotate(d,-10);
    expect(d.cursor==0,"top boundary");
    for(int row=0;row<d.rows();++row) {
        expect(d.cursor==row && !d.item(row).empty(),"missing row");
        const auto owner=d.focus();
        Demo panel=d;
        panel.input(Input::option);
        expect(panel.page==Demo::options && panel.focus()==owner,"option context");
        panel.input(Input::option);
        expect(panel.page==page && panel.cursor==row,"option return");
        Demo selected=d;
        selected.input(Input::right);
        if(d.hasChild(row)) {
            expect(selected.page!=page && selected.focus()==owner,"right tilt");
            d.input(Input::press);
            expect(d.page!=page && d.focus()==owner && d.cursor==0,"press child");
            expect(selected.page==(page==Demo::radio ? Demo::options : d.page),"tilt target");
            checkMenu(d,depth+1);
            selected.input(Input::menu);
            expect(selected.page==Demo::home && selected.focus()==owner,"menu focus");
            d.input(Input::back);
            expect(d.page==page && d.cursor==row,"back focus");
            d.input(Input::right);
            d.input(Input::left);
            expect(d.page==page && d.cursor==row,"left tilt focus");
        } else {
            expect(selected.page==page && selected.cursor==row &&
                   selected.item(row)==d.item(row) && selected.value(row)==d.value(row),
                   "right tilt activated a leaf");
        }
        d.input(Input::next);
    }
    expect(d.cursor==d.rows()-1,"bottom boundary");
    expect(!d.hasChild(-1) && d.item(-1).empty() && d.value(d.rows()).empty(),"invalid row");
}

void profileTest() {
    Demo d;
    d.german=true;
    const char* names[]={"CD/Multimedia","Radio","Telefon","Navigation",
                         "Office","ConnectedDrive","Fahrzeuginfo","Einstellungen"};
    expect(d.rows()==8 && d.focus()==Demo::navigation,"initial menu");
    for(int i=0;i<8;i++) expect(d.item(i)==names[i],"German category order");
    rotate(d,3);
    d.input(Input::press);
    expect(d.page==Demo::vehicle,"vehicle category");
    d.input(Input::right);
    expect(d.page==Demo::profile && d.value(0)=="330d" && d.value(1)=="F30" &&
           d.value(2)=="2012" && d.value(3)=="Unbekannt" && d.value(4)=="CIC HIGH",
           "vehicle reference");
    rotate(d,5);
    d.input(Input::press);
    expect(d.page==Demo::version && d.item(0)=="CIC_L6_1107_Release" &&
           d.item(1)=="B1107-501-1123S Build46","version reference");
    d.input(Input::option);
    d.input(Input::press);
    d.input(Input::left);
    expect(!d.german && d.page==Demo::version,"language changed depth");
    d.input(Input::back);
    expect(d.cursor==5 && d.value(3)=="Unknown","unverified production month");
    d.input(Input::back);
    d.input(Input::down);
    d.input(Input::up);
    expect(d.cursor==0,"vertical tilt");
    rotate(d,2);
    d.input(Input::press);
    d.input(Input::back);
    expect(d.page==Demo::vehicle && d.cursor==2,"alternate version path");
}

void radioTest() {
    Demo d;
    d.german=true;
    rotate(d,-2);
    d.input(Input::press);
    expect(d.page==Demo::radio && d.rows()==4 && d.item(0)=="FM" && d.item(1)=="AM" &&
           d.item(2)=="Gespeicherte Sender" && d.item(3)=="Klang","radio list");
    d.input(Input::right);
    expect(d.page==Demo::options && d.title(d.page)=="Optionen","radio options");
    d.input(Input::left);
    expect(d.page==Demo::radio && d.cursor==0,"options left to FM row");
    d.input(Input::back);
    expect(d.page==Demo::home && d.cursor==1 && d.focus()==Demo::radio,"back to Radio row");
    d.input(Input::menu);
    expect(d.page==Demo::home && d.cursor==0,"menu from home selects the first row");
    d.input(Input::next);
    d.input(Input::press);
    d.input(Input::press);
    expect(d.page==Demo::fm && d.item(0)=="FM  88.4" && d.value(0)=="FM","FM stations");
    d.input(Input::back);
    d.input(Input::next);
    d.input(Input::press);
    expect(d.page==Demo::am && d.value(0).empty(),"AM stations");
    d.input(Input::next);
    d.input(Input::press);
    expect(d.value(1)=="AM","AM selection");
    d.input(Input::back);
    d.input(Input::next);
    d.input(Input::press);
    expect(d.page==Demo::presets && d.value(1)=="AM","stored AM selection");
    d.input(Input::press);
    expect(d.station==1 && d.value(0)=="FM" && d.value(1).empty(),"stored FM selection");
    d.input(Input::back);
    d.input(Input::next);
    d.input(Input::press);
    expect(d.page==Demo::tone && d.value(0)=="0","tone menu");
    d.input(Input::press);
    expect(d.value(0)=="1" && d.value(1)=="0","independent tone controls");
    d.input(Input::press);
    d.input(Input::press);
    expect(d.value(0)=="0","tone cycle");
}

void tripTest() {
    Demo d;
    rotate(d,3);
    d.input(Input::press);
    d.input(Input::next);
    d.input(Input::press);
    expect(d.page==Demo::trip && d.value(0)=="600 km" && d.value(1)=="6.0 l/100 km" &&
           d.value(2)=="36 km/h" && d.value(3)=="36.0 l","initial trip");
    for(int i=0;i<240;++i) d.tick();
    expect(d.distance==0 && d.value(4)=="2.4 km" && d.value(0)=="598 km" &&
           d.value(3)=="35.9 l","route lap reset cumulative data");
    for(int i=240;i<60000;++i) d.tick();
    expect(!d.driving && d.value(0)=="0 km" && d.value(2)=="0 km/h" &&
           d.value(3)=="0.0 l" && d.value(4)=="600.0 km","empty tank");
    d.input(Input::navigation);
    d.input(Input::press);
    d.tick();
    expect(d.distance==10 && d.driving,"new trip");
    d.input(Input::press);
    for(int i=d.seconds;i<86400;++i) d.tick();
    expect(d.seconds==0 && d.distance==10 && !d.driving,"pause and clock wrap");
    d.input(Input::next);
    d.input(Input::press);
    expect(d.distance==0,"route reset");
}

void controlsTest() {
    Demo d;
    d.input(Input::media);
    d.input(Input::press);
    d.input(Input::next);
    d.input(Input::press);
    expect(d.playing && d.track==1,"playback");
    d.input(Input::next);
    d.input(Input::right);
    expect(d.page==Demo::external && d.value(2)=="Active","external devices");
    d.input(Input::radio);
    d.input(Input::press);
    rotate(d,2);
    d.input(Input::press);
    expect(d.station==2 && d.value(2)=="FM","station");
    d.input(Input::phone);
    for(int i=0;i<3;++i) d.input(Input::press);
    d.input(Input::menu);
    rotate(d,3);
    d.input(Input::press);
    d.input(Input::press);
    d.tick();
    expect(d.services.service()==lab::Service::pending,"local service request");
    d.tick();
    expect(d.services.service()==lab::Service::received && d.services.callSeconds()==2,
           "synthetic service or call timer");
    d.input(Input::menu);
    rotate(d,2);
    d.input(Input::press);
    d.input(Input::press);
    rotate(d,1);
    d.input(Input::press);
    expect(d.tp && d.german,"settings");
    d.input(Input::down);
    d.input(Input::press);
    expect(d.page==Demo::home && d.focus()==Demo::navigation && d.german &&
           !d.tp && !d.playing && !d.track && !d.station && !d.seconds && !d.distance &&
           d.services.phone()==lab::Phone::idle && d.services.service()==lab::Service::idle,
           "reset did not preserve only the selected language");
}

void dialTest() {
    Wheel wheel;
    expect(!wheel.take(-.25,false) && wheel.take(-.75,false)==1,"partial wheel steps");
    expect(wheel.take(-2,true)==-2 && wheel.take(2,false)==-2,"wheel direction");
    expect(wheel.take(1000,false)==-12 && wheel.take(-1000,false)==12,"wheel limit");
    Dial dial;
    constexpr int x=Dial::x,y=Dial::y,r=Dial::radius;
    expect(Dial::hit(x,y)==static_cast<int>(Input::press) &&
           Dial::hit(x+Dial::centre,y)==static_cast<int>(Input::press) &&
           Dial::hit(x-r,y)==turnRing && !Dial::hit(x+r+1,y),"dial hit regions");
    dial.begin(x-r,y+8);
    expect(dial.move(x-r,y-8)==1 && dial.move(x-r,y+8)==-1,"rotation across angle seam");
    expect(!dial.move(x,y) && !dial.move(x+r,y),"centre crossing introduced a turn");
    expect(dial.move(x,y+r)==Dial::notches/4,"quarter turn");
    dial.end();
    expect(!dial.move(x-r,y),"turn after release");
    dial.turn(false);
    expect(dial.position==Dial::notches-1,"reverse position wrap");
    dial.turn(true);
    expect(dial.position==0,"forward position wrap");
}
} // namespace

int main() {
    try {
        Demo d;
        checkMenu(d);
        d.german=true;
        checkMenu(d);
        profileTest();
        radioTest();
        tripTest();
        controlsTest();
        dialTest();
        std::cout<<"F30 profile, menu paths, radio, local services, trip and rotary controls passed.\n";
    } catch(const std::exception& e) {
        std::cerr<<e.what()<<'\n';
        return 1;
    }
}
