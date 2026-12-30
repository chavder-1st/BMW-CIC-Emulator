#include "Panel.hpp"

namespace cic {
namespace {
constexpr int ink=0xf5f6fb, dim=0xa9b8cb, red=0xff4a48;
constexpr double tau=6.283185307179586;
constexpr int hubX=458,hubY=322;
constexpr int left=578,right=1262,first=147,pitch=50;
int mix(int a,int b,double weight) {
    const int t=static_cast<int>(std::clamp(weight,0.,1.)*255);
    auto channel=[&](int bit) {
        return ((((a>>bit)&255)*(255-t)+((b>>bit)&255)*t)/255)<<bit;
    };
    return channel(16)|channel(8)|channel(0);
}
void gradient(Canvas& c,Box box,int top,int bottom) {
    for(int y=0;y<box.h;++y)
        c.rect({box.x,box.y+y,box.w,1},mix(top,bottom,double(y)/box.h));
}
int theme(Demo::Page page) {
    switch(page) {
        case Demo::navigation: return 0x55dfaa;
        case Demo::connected: case Demo::phone: return 0x58abff;
        case Demo::vehicle: return 0x7cc9ed;
        case Demo::office: return 0xc6a0f1;
        case Demo::settings: return 0xc8d3e2;
        default: return 0xf2b573;
    }
}
// Each pictogram is drawn from line segments in a local 48 px grid.
void emblem(Canvas& c,int x,int y,Demo::Page category) {
    auto line=[&](double a,double b,double u,double v) {
        c.stroke(x+a,y+b,x+u,y+v,ink,2.7);
    };
    auto arc=[&](double a,double b,double rx,double ry,double firstAngle=0,double end=1) {
        const auto angle=[&](int i){ return (firstAngle+(end-firstAngle)*i/40)*tau; };
        for(int i=1;i<=40;++i) {
            double from=angle(i-1),to=angle(i);
            line(a+rx*std::cos(from),b+ry*std::sin(from),a+rx*std::cos(to),b+ry*std::sin(to));
        }
    };
    switch(category) {
        case Demo::navigation:
            arc(0,0,23,23,.09,.91);
            line(-11,14,0,-18);line(0,-18,11,14);line(11,14,0,8);line(0,8,-11,14);
            break;
        case Demo::vehicle:
            line(-21,-2,-14,-15); line(-14,-15,14,-15); line(14,-15,21,-2);
            line(-21,-2,21,-2);line(21,-2,21,12);line(-21,-2,-21,12);line(-21,12,21,12);
            for(int s:{-1,1}) {
                line(s*17,12,s*17,17);line(s*15,4,s*10,4);line(s*21,-3,s*25,-7);
            }
            break;
        case Demo::media:
            arc(-11,12,7,5);arc(13,7,7,5);line(-4,12,-4,-16);line(20,7,20,-21);
            line(-4,-16,20,-21);line(-4,-11,20,-16);
            break;
        case Demo::radio:
            arc(0,0,4,4);
            for(double r:{13.,22.}) {
                arc(0,0,r,r,-.15,.15);arc(0,0,r,r,.35,.65);
            }
            break;
        case Demo::phone:
            line(-19,-18,-12,-21);line(-12,-21,-4,-8);line(-4,-8,-10,-3);
            line(-10,-3,3,10);line(3,10,8,4);line(8,4,21,12);line(21,12,18,19);
            line(18,19,10,21);line(10,21,-6,13);line(-6,13,-13,6);line(-13,6,-21,-10);
            line(-21,-10,-19,-18);
            break;
        case Demo::office:
            line(-22,-15,22,-15);line(-22,15,22,15);line(-22,-15,-22,15);line(22,-15,22,15);
            line(-22,-15,0,3);line(0,3,22,-15);
            break;
        case Demo::connected:
            arc(0,0,22,22);arc(0,0,10,22);line(-22,0,22,0);
            for(int s:{-1,1}) line(-18,s*12,18,s*12);
            break;
        default:
            for(int i=-1;i<=1;++i) {
                const int cy=14*i,cx=i ? -8 : 9;
                line(-20,cy,cx-5,cy);arc(cx,cy,5,5);line(cx+5,cy,20,cy);
            }
    }
}

void landscape(Canvas& c,int accent) {
    // Flow lines converge toward the top left. The colour and the glyph
    // change with the selected category, never with live vehicle data.
    for(int y=0;y<480;++y) {
        const double t=y/480.,offset=std::abs(y-240.)/240.;
        const int edge=hubX+9-static_cast<int>(37*offset*offset);
        const int base=mix(0x0b121d,0x040a11,t);
        c.rect({32,82+y,edge-32,1},base);
        const double strength=std::sin(3.14159265*t*.86);
        for(int k=0;k<34;++k) {
            double dx=50+34*t-38*t*t+(k-4)*(6+18*t)+250*t*(1-t);
            const int pos=32+static_cast<int>(dx);
            if(pos<36 || pos>edge-5) continue;
            const double fade=std::min({1.,(pos-34)/100.,(edge-pos)/100.})*strength*std::clamp((t-.18)*2.1,0.,1.);
            const double frac=dx-std::floor(dx);
            for(int j=-7;j<=7;++j) {
                const double spread=std::abs(j-frac);
                double luma=.22/(1+spread*.55)+.65*std::max(0.,1.-spread*.58);
                c.pixel(pos+j,y+82,accent,static_cast<int>(fade*luma*255));
            }
        }
        for(int j=0;j<20;++j) c.pixel(edge-j-1,82+y,accent,(20-j)*3);
        c.rect({edge-4,82+y,4,1},accent);
        c.rect({edge,82+y,7,1},mix(base,accent,.37));
        c.pixel(edge-4,82+y,ink,140);
    }
}
void hub(Canvas& c,int accent,Demo::Page focus) {
    for(int dy=-79;dy<=79;++dy) for(int dx=-79;dx<=79;++dx) {
        const auto r=std::hypot(dx,dy);
        if(r>79) continue;
        int color=0x060b12;
        if(r>68) color=dx>0 ? mix(0x060b12,accent,.7*(79-r)/11) : 0x07121b;
        else if(r>65) color=0x101925;
        else if(r>54) {
            const double shine=std::clamp(.19-dy/85.,.06,1.);
            color=mix(0x0d1520,0xf2f1ff,shine*(.5+.5*std::sin((r-54)*.28)));
        } else if(r>51) color=0x030711;
        else color=mix(0x0e1520,0x324359,std::max(0.,-dy/57.));
        c.pixel(hubX+dx,hubY+dy,color,static_cast<int>(255*std::min(1.,79-r)));
    }
    emblem(c,hubX,hubY,focus);
}
void arrow(Canvas& c,int x,int y,int dx,int dy,int color,double length=7) {
    for(int sign:{-1,1}) c.stroke(x-dx*length+sign*dy*length,y-dy*length+sign*dx*length,x,y,color,2.1);
}

void controller(Canvas& c,const Dial& dial,int hot,bool usable) {
    const int x=Dial::x,y=Dial::y;
    const bool lit=hot==turnRing || dial.dragging;
    for(int dy=-70;dy<=70;++dy) for(int dx=-70;dx<=70;++dx) {
        double r=std::hypot(dx,dy);
        if(r>=70) continue;
        double a=std::atan2(double(dx),double(-dy));
        int rgb=0x040609;
        if(r>68) rgb=0x363f49;
        else if(r>65) rgb=0x06090b;
        else if(r>62) rgb=mix(0x212b38,0xc0c7d0,.52-dy/143.);
        else if(r>51) {
            double light=.55+.23*std::cos(2*a+.95)+.11*std::sin(5*a)+.08*std::cos(96*a);
            rgb=mix(0x343b43,0xf6f8fa,light);
        } else if(r>49) rgb=0x11151d;
        else if(r>46) rgb=mix(0x323944,0x929ba5,.5-dy/100.);
        else rgb=mix(0x101319,0x353c47,.45-dy/105.);
        if(lit && r>62 && r<=65) rgb=0xff9f56;
        if(r<42 && hot==8) rgb=mix(rgb,0x96a6bc,.19);
        if(usable && r>50 && r<63 && std::abs(std::remainder(a-dial.position*Dial::step,tau))<.047)
            rgb=0xff8238;
        c.pixel(x+dx,y+dy,rgb,usable?255:105);
    }
    c.text("OK",{x-35,y-20,70,40},19,usable?ink:dim,true,Align::center);
}
} // namespace

void Panel::menu(const Demo& d) {
    const auto category=d.focus();
    const int accent=theme(category);
    gradient(view,Canvas::display,0x1c2433,0x090f19);
    gradient(view,{32,82,1280,56},0x303b50,0x161e2d);
    view.rect({32,82,1280,2},mix(accent,ink,.2));
    view.rect({32,137,1280,1},0x475264);
    landscape(view,accent);
    hub(view,accent,category);
    view.text(std::string(F30Profile::series)+"  /  "+F30Profile::model+"  ·  "+F30Profile::year,
              {65,106,362,38},22,ink,true);
    view.text(std::string(F30Profile::system)+"    Simulation",
              {66,146,340,26},17,mix(accent,ink,.35));
    if(d.page!=Demo::home) {
        view.rect({57,475,312,55},0x0b121e,8);
        view.text(d.title(category),{76,475,283,55},23,ink);
    }

    // Category header, simulated clock and local source indication.
    for(int i=0;i<3;++i) {
        int y=99+9*i;
        view.rect({479,y,4,4},dim);
        view.rect({488,y,22,3},dim);
    }
    view.text(d.title(d.page),{532,84,446,52},27,ink);
    const int minutes=(15*60+17+d.seconds/60)%(24*60);
    auto two=[](int n){ return (n<10?"0":"")+std::to_string(n); };
    for(int x:{974,1121}) view.rect({x,91,1,38},0x434e61);
    view.text(two(minutes/60)+":"+two(minutes%60),{976,85,144,51},26,ink,false,Align::center);
    const auto source=category==Demo::radio && d.page!=Demo::home ? d.radioBand() : "AUX";
    view.text(std::string(d.tp?"TP   ":"")+source,
              {1122,85,182,51},24,dim,true,Align::center);
    for(int i=0;i<d.rows();++i) {
        Box b{left,first+pitch*i,right-left,pitch};
        buttons.push_back({b,row0+i});
        const bool selected=i==d.cursor;
        if(selected) {
            gradient(view,{left,b.y,right-left,b.h-1},0x384556,0x111823);
            for(int j=0;j<2;++j) {
                const int col=j?0xff8783:red;
                view.rect({left+j,b.y+j,right-left-j*2,1},col);
                view.rect({left+j,b.y+pitch-2-j,right-left-j*2,1},red);
                view.rect({left+j,b.y,1,pitch-1},red);
                view.rect({right-1-j,b.y,1,pitch-1},red);
            }
            const int y=b.y+pitch/2;
            view.stroke(hubX+68,hubY,left-22,y,red,2.);
            view.stroke(left-22,y,left,y,red,2.);
            view.rect({hubX+64,hubY-4,9,9},red,4);
        } else {
            if(hover==row0+i) view.rect(b,0x283244);
            view.rect({left,b.y+pitch-1,1312-left,1},0x252e3d);
        }
        const bool child=d.hasChild(i) && d.page!=Demo::home;
        const auto value=d.value(i);
        const int room=value.empty()?right-left-70:393;
        view.text(d.item(i),{left+30,b.y,room,b.h-1},30,selected?0xffffff:ink);
        if(!value.empty())
            view.text(value,{left+427,b.y,child?193:229,b.h-1},25,selected?ink:dim,false,Align::right);
        if(child) arrow(view,right-26,b.y+24,1,0,selected?ink:dim,8);
    }
    if(d.page==Demo::navigation) {
        view.text(d.t("Testrunde","Demo route"),{606,382,320,45},24,dim);
        view.text(std::to_string(d.distance)+" m  /  2400 m",{906,382,328,45},23,ink,false,Align::right);
        view.rect({606,440,628,4},0x353d4b);
        view.rect({606,440,628*d.distance/2400,4},accent);
    } else if(d.page==Demo::version) {
        view.text(d.t("Referenzwerte für das Testprofil","Reference values for the test profile"),
                  {607,398,644,44},23,dim);
        view.text(d.t("Keine ausgelesenen Fahrzeugdaten","No data read from a vehicle"),
                  {607,441,644,44},23,dim);
    } else if(d.page==Demo::trip || d.page==Demo::connected || d.page==Demo::phone) {
        view.text(d.t("Synthetische Daten  ·  Keine Verbindung","Synthetic data  ·  No connection"),
                  {607,471,650,44},22,dim);
    }
}

void Panel::controls(const Demo& d,const Dial& dial,bool usable,const std::string& notice) {
    gradient(view,{32,576,1280,178},0x181e27,0x0b1017);
    view.rect({32,576,1280,1},0x39414d);
    auto key=[&](int x,int w,const char* text,int code) {
        const Box box{x,611,w,61};
        if(usable) buttons.push_back({box,code});
        const bool hot=usable && hover==code;
        view.rect(box,0x070b10,6);
        view.rect({x+1,612,w-2,57},0x404a56,5);
        gradient(view,{x+2,614,w-4,54},hot ? 0x455467 : 0x29323e,0x111720);
        view.text(text,box,19,usable?ink:0x626e80,true,Align::center);
        if(hot) view.rect({x+14,668,w-28,2},0xff9958);
    };
    key(55,150,"MEDIA",4);
    key(208,150,"RADIO",5);
    key(361,150,"MENU",1);
    key(830,108,"TEL",6);
    key(941,108,"NAV",7);
    key(1052,108,"BACK",2);
    key(1163,126,"OPTION",3);
    auto tilt=[&](int code,int dx,int dy) {
        const int x=Dial::x+dx*98,y=Dial::y+dy*81;
        Box b{x-21,y-17,42,34};
        if(usable) buttons.push_back({b,code});
        const bool hot=usable && hover==code;
        arrow(view,x+dx*4,y+dy*4,dx,dy,!usable?0x464d56:hot?0xff9f56:dim,9);
    };
    tilt(9,0,-1);tilt(10,0,1);tilt(11,-1,0);tilt(12,1,0);
    controller(view,dial,hover,usable);
    if(notice.empty()) {
        view.text(d.t("Mausrad oder Ring zum Drehen","Scroll or drag the ring to turn"),
                  {55,689,456,37},18,dim,false,Align::center);
        view.text(d.t("Enter  OK       Esc  Zurück       F11  Nur Display",
                      "Enter  OK       Esc  Back       F11  Display only"),
                  {824,689,472,37},18,dim,false,Align::center);
    } else {
        view.text(notice,{43,689,505,37},16,0x9fe5cd,false,Align::center);
    }
}
} // namespace cic
