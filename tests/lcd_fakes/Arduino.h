#pragma once
#include <stdint.h>
#include <string>
#include <stdio.h>
#define F(text) text
#define HEX 16
extern uint32_t fakeTime;
inline uint32_t millis() { return fakeTime; }
struct FakeSerial {
  std::string output;
  void print(const char* s) { output += s; }
  void println(const char* s) { output += s; output += '\n'; }
  void println(uint8_t n, int) { char s[8]; sprintf_s(s,"%X",n); println(s); }
};
extern FakeSerial Serial;
