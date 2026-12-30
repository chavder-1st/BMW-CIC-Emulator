#include "Canvas.hpp"
#include <ft2build.h>
#include FT_FREETYPE_H
#include <png.h>
#include <algorithm>
#include <cmath>
#include <cstdlib>
#include <cstring>
#include <fstream>
#include <stdexcept>
#include <vector>

namespace cic {

struct Canvas::Fonts {
    FT_Library lib = nullptr;
    FT_Face regular = nullptr, bold = nullptr;
    ~Fonts() {
        if (bold) FT_Done_Face(bold);
        if (regular) FT_Done_Face(regular);
        if (lib) FT_Done_FreeType(lib);
    }
    void open() {
        if (FT_Init_FreeType(&lib)) throw std::runtime_error("Cannot initialize FreeType");
#ifdef _WIN32
        const char* root=std::getenv("WINDIR");
        const auto dir=std::string(root ? root : "C:/Windows")+"/Fonts/";
        if (!FT_New_Face(lib,(dir+"segoeui.ttf").c_str(),0,&regular)) {
            FT_New_Face(lib,(dir+"segoeuib.ttf").c_str(),0,&bold);
            return;
        }
#endif
        // AppRun supplies the bundled DejaVu Sans base path, even on a
        // desktop with no system fonts installed.
        const char* packaged=std::getenv("CHAVDER_CIC_FONT");
        const char* paths[] = {packaged,"/System/Library/Fonts/Supplemental/Arial",
            "/Library/Fonts/Arial","/usr/share/fonts/truetype/dejavu/DejaVuSans",
            "/usr/share/fonts/dejavu-sans-fonts/DejaVuSans","/usr/share/fonts/TTF/DejaVuSans",
            "/usr/share/fonts/dejavu/DejaVuSans","/usr/share/fonts/truetype/liberation2/LiberationSans"};
        for (auto path: paths) {
            if (!path || path[0]!='/') continue;
            const std::string base(path);
            if (!FT_New_Face(lib,(base+".ttf").c_str(),0,&regular)) {
                if (FT_New_Face(lib,(base+"-Bold.ttf").c_str(),0,&bold))
                    FT_New_Face(lib,(base+" Bold.ttf").c_str(),0,&bold);
                return;
            }
        }
        throw std::runtime_error("No desktop font found. Install DejaVu Sans.");
    }
};

Canvas::Canvas(): fonts(std::make_unique<Fonts>()), pixels(W*H*3,'\0') { fonts->open(); }
Canvas::~Canvas()=default;

void Canvas::pixel(int x,int y,int color,int alpha) {
    if (x<0 || y<0 || x>=W || y>=H) return;
    auto* out=reinterpret_cast<unsigned char*>(pixels.data())+(x+y*W)*3;
    for(int i=0;i<3;i++) {
        const int c=(color>>(16-i*8))&255;
        out[i]=static_cast<unsigned char>((out[i]*(255-alpha)+c*alpha+127)/255);
    }
}

void Canvas::rect(Box b,int color,int radius) {
    radius=std::min({radius,b.w/2,b.h/2});
    for(int y=std::max(0,b.y);y<std::min(H,b.y+b.h);++y) {
        const int d=std::max(0,radius-1-std::min(y-b.y,b.y+b.h-1-y));
        const int inset=d ? radius-static_cast<int>(std::sqrt(radius*radius-d*d)) : 0;
        for(int x=std::max(0,b.x+inset);x<std::min(W,b.x+b.w-inset);++x) {
            auto* p=pixels.data()+3*(y*W+x);
            p[0]=static_cast<char>(color>>16);
            p[1]=static_cast<char>(color>>8);
            p[2]=static_cast<char>(color);
        }
    }
}

void Canvas::line(int x,int y,int x2,int y2,int color) {
    const int steps=std::max({std::abs(x-x2),std::abs(y-y2),1});
    for(int i=0;i<=steps;i++) pixel(x+(x2-x)*i/steps,y+(y2-y)*i/steps,color);
}

void Canvas::stroke(double x,double y,double x2,double y2,int color,double thickness) {
    const double dx=x2-x,dy=y2-y,r=(thickness+1)*.5;
    const double length2=std::max(1e-8,dx*dx+dy*dy);
    for(int py=static_cast<int>(std::min(y,y2)-r);py<=std::max(y,y2)+r;++py)
        for(int px=static_cast<int>(std::min(x,x2)-r);px<=std::max(x,x2)+r;++px) {
            double t=std::clamp(((px-x)*dx+(py-y)*dy)/length2,0.,1.);
            double coverage=r-std::hypot(px-x-t*dx,py-y-t*dy);
            if(coverage>0) pixel(px,py,color,static_cast<int>(255*std::min(1.,coverage)));
        }
}

void Canvas::text(std::string_view s,Box b,int size,int color,bool heavy,Align align) {
    auto face=heavy && fonts->bold ? fonts->bold : fonts->regular;
    if(FT_Set_Pixel_Sizes(face,0,size)) return;
    // Labels are UTF-8 literals or ASCII IDs validated by the client.
    std::vector<FT_ULong> codes;
    int w=0;
    for(std::size_t i=0;i<s.size();) {
        auto ch=static_cast<unsigned char>(s[i++]);
        int n=(ch<128 ? 0 : ch<224 ? 1 : ch<240 ? 2 : 3);
        FT_ULong code=n ? ch & (0x3f>>n) : ch;
        for(int j=0;j<n && i<s.size();++j) code=code*64+(s[i++]&63);
        if(FT_Load_Char(face,code,FT_LOAD_DEFAULT)) continue;
        int advance=static_cast<int>(face->glyph->advance.x>>6);
        if(w+advance>b.w) break;
        w+=advance;
        codes.push_back(code);
    }
    int x=b.x+(align==Align::right ? b.w-w : align==Align::center ? (b.w-w)/2 : 0);
    const int baseline=b.y+(b.h+static_cast<int>((face->size->metrics.ascender+
                                                  face->size->metrics.descender)>>6))/2;
    for(auto ch:codes) {
        if(FT_Load_Char(face,ch,FT_LOAD_RENDER)) continue;
        auto glyph=face->glyph;
        auto& m=glyph->bitmap;
        for(int row=0;row<static_cast<int>(m.rows);row++)
            for(int col=0;col<static_cast<int>(m.width);col++) {
                const int px=x+glyph->bitmap_left+col,py=baseline-glyph->bitmap_top+row;
                if(b.contains(px,py)) pixel(px,py,color,m.buffer[row*m.pitch+col]);
            }
        x+=static_cast<int>(glyph->advance.x>>6);
    }
}

void Canvas::guest(const Frame& frame) {
    if(frame.rgb.size()!=frameBytes) throw std::runtime_error("Invalid display");
    for(int y=0;y<height;y++)
        std::memcpy(pixels.data()+((display.y+y)*W+display.x)*3,frame.rgb.data()+width*3*y,width*3);
}

void Canvas::save(const std::string& path,Box b) const {
    if(b.x<0 || b.y<0 || b.w<=0 || b.h<=0 || b.w>W-b.x || b.h>H-b.y)
        throw std::runtime_error("Invalid screenshot");
    png_image img{};
    img.version=PNG_IMAGE_VERSION;
    img.format=PNG_FORMAT_RGB;
    img.width=b.w; img.height=b.h;
    const char* source=pixels.data()+(b.y*W+b.x)*3;
    png_alloc_size_t size=0;
    if(!png_image_write_to_memory(&img,nullptr,&size,0,source,W*3,nullptr))
        throw std::runtime_error("PNG encoder");
    std::vector<char> encoded(size);
    if(!png_image_write_to_memory(&img,encoded.data(),&size,0,source,W*3,nullptr))
        throw std::runtime_error("PNG encoder");
    std::ofstream out(path,std::ios::binary);
    out.write(encoded.data(),static_cast<std::streamsize>(size));
    out.close();
    if(!out) throw std::runtime_error("Cannot save PNG");
}
} // namespace cic
