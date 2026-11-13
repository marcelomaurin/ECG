#include <stdexcept>
#include <iostream>
#include "ecglcd.h"
uint32_t fakeTime=0;
FakeSerial Serial;
FakeWire Wire;
FakeLCDState lcdState;
void check(bool ok, const char* msg) { if(!ok) throw std::runtime_error(msg); }
void reset(uint8_t address) {
  fakeTime=0; Serial=FakeSerial(); Wire=FakeWire(); lcdState=FakeLCDState();
  Wire.present=address;
}
void render(ECGStatusLCD& lcd, uint16_t value=512) {
  const uint32_t start=fakeTime;
  for(uint32_t i=0;i<250;++i) {
    fakeTime=start+i;
    int before=lcdState.operations;
    lcd.update(fakeTime,value,0,true);
    check(lcdState.operations-before<=1,"Only one LCD command/character per update");
  }
}
int main() {
  const uint8_t candidates[] = {0x27,0x3F,0x26,0x38};
  for(uint8_t address: candidates) {
    reset(address); ECGStatusLCD lcd; lcd.begin(); lcd.report();
    check(lcdState.initializations==1,"Address detected");
    check(Serial.output.find("ADAPTER_FOUND")!=std::string::npos,"Adapter status reported");
    check(Wire.address==address,"Detected address is used");
    render(lcd);
    check(lcdState.screen.substr(0,16)=="ECG 500Hz       ","First row fits 16 columns");
    check(lcdState.screen.substr(16)=="ADC: 512 LO:0   ","Second row fits 16 columns");
  }
  reset(0); { ECGStatusLCD lcd; lcd.begin(); lcd.report(); render(lcd);
    check(lcdState.initializations==0 && lcdState.operations==0,"Absent LCD does not receive writes");
    check(Wire.probes==16,"Probe only PCF8574/PCF8574A address ranges");
    check(Serial.output.find("NOT_FOUND")!=std::string::npos,"Absent display reported"); }
  reset(0x27); Wire.stuck=true;
  { ECGStatusLCD lcd; lcd.begin(); lcd.report(); render(lcd);
    check(lcdState.initializations==0 && Wire.probes==1,"Stuck bus aborts scan immediately");
    check(Serial.output.find("I2C_ERROR")!=std::string::npos,"Stuck bus reported"); }
  reset(0x27); lcdState.failInit=true;
  { ECGStatusLCD lcd; lcd.begin(); lcd.report();
    check(Serial.output.find("I2C_ERROR")!=std::string::npos,"Initialization timeout retained"); }
  reset(0x27);
  { ECGStatusLCD lcd; lcd.begin(); int before=lcdState.operations;
    for(fakeTime=0;fakeTime<3000;++fakeTime) lcd.update(fakeTime,1023,1,false);
    check(lcdState.operations==before,"LCD deferred while acquisition queue is busy");
    render(lcd,1023);
    check(lcdState.screen.substr(16)=="ADC:1023 LO:0   ","Refresh resumes with current ADC");
    Wire.present=0; fakeTime+=1000; render(lcd); lcd.report();
    check(Serial.output.find("I2C_ERROR")!=std::string::npos,"Unplugged LCD reported");
    before=lcdState.operations; render(lcd);
    check(lcdState.operations==before,"No further writes after disconnect"); }
  reset(0x27);
  { ECGStatusLCD lcd; lcd.begin(); lcdState.failWrite=true; render(lcd); lcd.report();
    check(Serial.output.find("I2C_ERROR")!=std::string::npos,"Runtime timeout disables display"); }
  reset(0x27); fakeTime=0xFFFFFFF0UL;
  { ECGStatusLCD lcd; lcd.begin(); render(lcd);
    check(lcdState.screen.substr(0,16)=="ECG 500Hz       ","Refresh survives millis rollover"); }
  std::cout<<"PASS: address detection, absent/stuck/disconnected LCD, timeout, queue backpressure, bounded updates, 16x2 text and timer rollover\n";
}
