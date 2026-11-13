#pragma once
#include <string>
#include "Wire.h"
struct FakeLCDState {
  int initializations=0, operations=0, cursor=0;
  bool failInit=false, failWrite=false;
  std::string screen=std::string(32,' ');
};
extern FakeLCDState lcdState;
class LiquidCrystal_I2C {
public:
  LiquidCrystal_I2C(uint8_t, uint8_t, uint8_t) { }
  void init() { ++lcdState.initializations; if(lcdState.failInit) Wire.timeout=true; }
  void backlight() { ++lcdState.operations; }
  void setCursor(uint8_t col, uint8_t row) { ++lcdState.operations; lcdState.cursor=16*row+col; }
  void write(uint8_t value) {
    ++lcdState.operations;
    if(lcdState.failWrite) Wire.timeout=true;
    else lcdState.screen.at(lcdState.cursor++)=char(value);
  }
};
