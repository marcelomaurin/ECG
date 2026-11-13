#pragma once
#include <stdint.h>
struct FakeWire {
  uint8_t address=0, present=0x27;
  bool timeout=false, stuck=false;
  int probes=0;
  void begin() { }
  void setClock(uint32_t) { }
  void setWireTimeout(uint32_t, bool) { timeout=false; }
  void clearWireTimeoutFlag() { timeout=false; }
  bool getWireTimeoutFlag() { return timeout; }
  void beginTransmission(uint8_t a) { address=a; }
  uint8_t endTransmission() { ++probes; timeout=stuck; return stuck ? 5 : (address==present ? 0 : 2); }
};
extern FakeWire Wire;
