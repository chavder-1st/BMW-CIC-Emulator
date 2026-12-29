#pragma once
#include "Controller.hpp"
#include "Demo.hpp"
#include <vector>

namespace cic {
// Draw the independent offline menu and the shared desktop controls.
// The live guest owns every pixel in the 1280 x 480 display rectangle.
struct Panel {
    Canvas& view;
    std::vector<Button>& buttons;
    int hover;
    void menu(const Demo& demo);
    void controls(const Demo& demo,const Dial& dial,bool usable,const std::string& notice);
};
} // namespace cic
