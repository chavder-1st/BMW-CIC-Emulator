#pragma once
#include "Canvas.hpp"
#include <algorithm>
#include <cmath>

namespace cic {
enum Action { ignition=28, traffic=56, connect=100, cancel, start, save, full, language,
              choosePrev, chooseNext, turnRing, row0=200 };
struct Button { Box box; int action; };

// Turn fractional trackpad events into complete detents. SDL2-compat can
// supply just a floating point delta even for a whole wheel step.
struct Wheel {
    double residual=0;
    int take(double delta,bool flipped) {
        if(!std::isfinite(delta)) return 0;
        residual+=std::clamp(flipped?delta:-delta,-12.,12.);
        const int steps=static_cast<int>(residual);
        residual-=steps;
        return steps;
    }
};

// Coordinates are in the same fixed canvas as button hit testing. Dragging
// the rim never activates the centre, even when crossing it on release.
struct Dial {
    static constexpr int x=672, y=665, radius=65, centre=40, notches=24;
    static constexpr double step=6.283185307179586/notches;
    int position=0;
    bool dragging=false;

    static int hit(int px,int py) {
        const int dx=px-x,dy=py-y;
        const int r2=dx*dx+dy*dy;
        if(r2>radius*radius) return 0;
        return r2<=centre*centre ? static_cast<int>(Input::press) : static_cast<int>(turnRing);
    }
    void begin(int px,int py) {
        dragging=true;
        resetAngle=false;
        last=angle(px,py);
        residual=0;
    }
    void end() { dragging=false; }
    int move(int px,int py) {
        if(!dragging) return 0;
        const auto now=angle(px,py);
        if(std::hypot(px-x,py-y)<centre) {
            // Discard the undefined angle at the hub.
            resetAngle=true;
            return 0;
        }
        if(resetAngle) {
            resetAngle=false;
            last=now;
            return 0;
        }
        residual+=std::remainder(now-last,step*notches);
        last=now;
        const int count=static_cast<int>(std::round(residual/step));
        residual-=count*step;
        return count;
    }
    void turn(bool clockwise) {
        position=(position+(clockwise ? 1 : notches-1))%notches;
    }
private:
    bool resetAngle=false;
    double last=0,residual=0;
    static double angle(int px,int py) { return std::atan2(double(py-y),double(px-x)); }
};
} // namespace cic
