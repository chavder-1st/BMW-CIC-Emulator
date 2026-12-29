#pragma once
#include "Client.hpp"
#include <memory>
#include <string_view>

namespace cic {
enum class Align { left, center, right };
struct Box {
    int x,y,w,h;
    bool contains(int px,int py) const {
        return px>=x && py>=y && px<x+w && py<y+h;
    }
};

// Fixed RGB canvas. The native window scales the result, never the guest input.
class Canvas {
public:
    static constexpr int W=1344,H=770;
    static constexpr Box display{32,82,width,height};
    Canvas();
    ~Canvas();
    void rect(Box b, int color, int radius=0);
    void line(int x,int y,int x2,int y2,int color);
    void stroke(double x,double y,double x2,double y2,int color,double thickness=1.5);
    void pixel(int x,int y,int color,int alpha=255);
    void text(std::string_view s, Box box,int size,int color,bool bold=false, Align align=Align::left);
    void guest(const Frame& frame);
    void save(const std::string& path, Box box) const;
    const char* data() const { return pixels.data(); }
private:
    struct Fonts;
    std::unique_ptr<Fonts> fonts;
    std::string pixels;
};
} // namespace cic
